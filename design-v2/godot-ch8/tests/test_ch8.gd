extends Node
## Headless test for Chapter 8 (`-- --test`). Drives the real game: simulated keys where the game reads keys
## (E hold, K hold, T, Q, R, 1-4), teleports along paths instead of walking (walking 200 m at 60 fps is slow
## and adds nothing), direct calls only where noted. One `PASS <name>` per check; any failure prints
## `FAIL <name>: <why>` and the process exits non-zero.

const STAGE := 4

var M
var fails := 0
var C
var RT


func check(name: String, ok: bool, why := ""):
	if ok:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, ": ", why)


func frames(n: int):
	for i in n:
		await get_tree().physics_frame


func until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while not cond.call() and t < seconds:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return cond.call()


func press(k: int, down: bool):
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	if down and k >= KEY_0 and k <= KEY_9:
		ev.unicode = k
	Input.parse_input_event(ev)


func tap(k: int):
	press(k, true)
	await get_tree().physics_frame
	press(k, false)
	await get_tree().physics_frame


func hold(k: int, seconds: float):
	press(k, true)
	await frames(int(seconds * 60.0))
	press(k, false)
	await frames(2)


func stand(p: Vector3, look_at: Vector3):
	M.player.place(p, 0.0)
	M.player.face(look_at)
	await frames(3)
	M.player.face(look_at)
	await frames(1)


func type_number(s: String):
	for ch in s:
		var k := KEY_PERIOD if ch == "." else KEY_0 + int(ch)
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = true
		ev.unicode = ch.unicode_at(0)
		Input.parse_input_event(ev)
		await get_tree().physics_frame
	await tap(KEY_ENTER)


# ---------------------------------------------------------------- reef helpers
func N() -> Dictionary:
	return M.reef.sess.night


## Walk one fork by teleporting along the chosen side; answers an intercept with option `answer` (index).
func walk(side: String, answer := 0) -> Dictionary:
	var f := int(N().fork)
	var res := {"fork": f, "side": side, "caught": false, "t0": float(N().t)}
	var log0: int = M.reef.sess.log.size()
	res.lines_from = M.runner.said.size()
	for fr in [0.05, 0.2, 0.35, 0.46, 0.54, 0.66, 0.8, 0.95]:
		if M.reef.busy:
			break
		M.player.place(M.reef.point_on(f, side, fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
	if M.reef.sess.log.size() == log0:
		res.error = "no commit"
		return res
	var m: Dictionary = M.reef.sess.log[log0]
	res.m = m
	res.caught = m.caught
	if m.caught:
		await until(func(): return M.dialogue.menu_open, 30.0)
		res.said = M.runner.said_since(res.lines_from)
		await tap(KEY_1 + answer)
		await until(func(): return not M.reef.busy, 30.0)
		return res
	if N().status == "walking":
		M.player.place(M.reef.hub_pos(f + 2) + Vector3(0, 0.05, 0.5), 0.0)
		await frames(3)
	return res


func obvious(f: int) -> String:
	var o = C.obvious(f)
	return o if o != null else "L"


func wait_fail() -> bool:
	return await until(func(): return M.game.state == "fail", 10.0)


# ================================================================ run
func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 6.0
	await get_tree().process_frame
	print("Meshes ", M.find_children("*", "MeshInstance3D", true, false).size(), "  multimeshes ", M.find_children("*", "MultiMeshInstance3D", true, false).size(), "  lights ", M.world.lights.size(), "  thermal items ", M.thermal.items.size())
	await stage1()
	await stage2()
	await extras()
	await styles()
	await parity()
	if fails == 0:
		print("PASS CH8 STAGE %d" % STAGE)
		print("PASS CH8 STAGE 5")
	await stage6a()
	if fails == 0:
		print("PASS CH8 STAGE 6A")
	await stage6b1()
	await lane_process("b2a", "6B2 lane A")     # 6B2 lane A: terminal and marker (tests/test_b2a.gd)
	await lane_process("b2b", "6B2 lane B")     # 6B2 lane B: clamp meter, beacon, paper cup (tests/test_b2b.gd)
	await lane_process("c2", "6C lane F")       # 6C lane F: Cheng on the roof, the copies, four repairs (tests/test_c2.gd)
	await lane_process("c1", "6C lane E")     # 6C lane E: the plant predictor wired (tests/test_c1.gd)
	await lane_process("b2c", "6B2 lane C")   # 6B2 lane C: the guide's tour, the intake crabs (tests/test_b2c.gd)
	await lane_process("g1", "6C lane G")     # 6C lane G: every wait point guarded, style five (tests/test_g1.gd, test_g5.gd)
	if fails == 0:
		print("PASS CH8 STAGE 6B1")
	else:
		print("FAILED %d check(s)" % fails)
	M.quit_clean(0 if fails == 0 else 1)


func stage1():
	# ---- spawn
	M.start_game()
	await frames(40)
	check("spawn_on_floor", M.player.body.is_on_floor() and M.player.body.position.y > 2.0, "pos %s floor %s" % [M.player.body.position, M.player.body.is_on_floor()])
	check("clock_starts_0240", M.reef.clock_text() == M.S.clock, M.reef.clock_text())
	check("layout_matches_core", M.L.forks.size() == 15)
	# walk down the seawall steps to hub 1 for real (W held)
	M.player.face(M.reef.hub_pos(1))
	M.player.camera.rotation.x = 0.0
	press(KEY_W, true)
	await until(func(): return M.reef.hub_at(M.player.body.position) == 1, 8.0)
	press(KEY_W, false)
	check("walk_seawall_to_hub1", M.reef.hub_at(M.player.body.position) == 1, "pos %s" % M.player.body.position)
	# the clock while walking: the core's time, interpolated by how far along the path she is (fork 1, left, 1 minute)
	var dts := []
	for fr in [0.1, 0.3, 0.45, 0.56, 0.75, 0.9]:
		M.player.place(M.reef.point_on(0, "L", fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
		dts.append(snappedf(M.reef.disp_t, 0.01))
	M.player.place(M.reef.hub_pos(2) + Vector3(0, 0.05, 0.5), 0.0)
	await frames(3)
	var mono := true
	for i in range(1, dts.size()):
		mono = mono and dts[i] >= dts[i - 1]
	check("clock_interpolates_while_walking", mono and absf(dts[1] - 0.3) < 0.08 and absf(dts[4] - 0.75) < 0.08 and M.reef.clock_text() == C.hm(1) and float(N().t) == 1.0, "%s %s" % [dts, M.reef.clock_text()])

	# ---- night 1: the near-side walker. With no history the core first stops her at fork 15 (index 14);
	# from night 2 it stops her at fork 5. (The brief expected fork 5 on night 1; the core does not do that,
	# see DATA_ISSUES.md. Both are checked here.)
	var first = null
	var lit_ok := false
	var sunk_ok := false
	var console_done := false
	while N().status == "walking" and first == null:
		var f := int(N().fork)
		if f == 8 and not console_done:
			console_done = true
			await test_console()
		var side := obvious(f)
		var seen_before := int(N().seen)
		var r := await walk(side, 1)    # option 2: 「你凭什么知道？」
		if r.has("error"):
			check("near_walker_step_%d" % f, false, r.error)
			return
		if r.caught:
			first = r
			break
		if bool(C.LEVEL[f][side].lit):
			lit_ok = int(N().seen) == seen_before + 1
		if not sunk_ok:
			var q: Vector3 = M.reef.point_on(f, side, 0.25)
			var hit: Dictionary = M.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 2, 0), q + Vector3(0, -2, 0)))
			sunk_ok = hit.is_empty() and not M.world.half_up(f, side, "a") and M.world.half_up(f, side, "b")
	check("path_behind_commit_sinks", sunk_ok)
	check("lit_side_counts_seen", lit_ok)
	check("near_walker_night1_first_stop_fork15", first != null and int(first.fork) == 14 and int(N().idx) == 0, "first %s" % [first.fork if first else "none"])
	if first == null:
		return
	await check_intercept(first, "night1")
	check("ask_basis_flag_and_notebook", int(M.flags.ch8_asked_basis) == 1 and M.reef.robot_notes.size() == 1, "flag %s notes %s" % [M.flags.ch8_asked_basis, M.reef.robot_notes])
	await tap(KEY_N)
	var nb: Array = M.hud.notebook_lines()
	check("notebook_shows_robot_count", M.reef.robot_notes.size() > 0 and nb.has(M.reef.robot_notes[0]), str(nb))
	await tap(KEY_N)
	check("caught_returns_to_stretch_start_plus4", float(N().t) == float(first.m.t0) + 4.0 and int(N().fork) == 10 and M.reef.hub_at(M.player.body.position) == 11,
		"t %s t0 %s fork %s hub %s" % [N().t, first.m.t0, N().fork, M.reef.hub_at(M.player.body.position)])
	check("halves_restored_after_return", M.world.half_up(10, "L", "a") and M.world.half_up(13, "R", "a") and not M.world.half_up(9, "R", "a"))
	# keep walking near until the tide ends the night
	var guard := 0
	while N().status == "walking" and guard < 40:
		guard += 1
		await walk(obvious(int(N().fork)), 0)
	var failed := await wait_fail()
	var card: Array = M.hud.card_texts()
	check("night1_ends_by_tide", failed and N().status == "home" and card.size() > 0 and card[0] in [M.S.fail.tide.title, M.S.fail.predicted.title], "status %s card %s" % [N().status, card])
	var sess_before = M.reef.sess
	var moves_before: int = M.reef.sess.moves.size()
	await tap(KEY_R)
	await frames(5)
	check("retry_night2_same_session", M.game.state == "play" and M.reef.sess == sess_before and M.reef.sess.nights.size() == 2 and int(N().idx) == 1
		and M.reef.sess.moves.size() == moves_before and int(M.flags.ch8_nights) == 2 and M.player.body.position.z > 3.0,
		"nights %d moves %d" % [M.reef.sess.nights.size(), M.reef.sess.moves.size()])
	await tap(KEY_N)
	var nb2: Array = M.hud.notebook_lines()
	check("notebook_gains_date", " ".join(nb2).find(M.S.reef.notebook.nights % M.reef.sess.nights[1].date) >= 0, str(nb2))
	await tap(KEY_N)

	# ---- night 2: thermal on hub 1 is seen once; the near walker is stopped at fork 5; the third seen ends the night
	M.player.place(M.reef.hub_pos(1) + Vector3(0, 0.05, 0.5), 0.0)
	await frames(3)
	var said0: int = M.runner.said.size()
	await tap(KEY_T)
	await frames(150)
	await tap(KEY_T)
	check("thermal_on_hub_is_seen_once", int(N().seen) == 1 and M.runner.said_since(said0).has(M.S.reef.heat.not_station), str(M.runner.said_since(said0)))
	var second = null
	while N().status == "walking" and second == null:
		var r := await walk(obvious(int(N().fork)), 0)
		if r.caught:
			second = r
	check("near_walker_intercepted_at_fork5_night2", second != null and int(second.fork) == 4 and int(N().idx) == 1, "second %s" % [second.fork if second else "none"])
	if second != null:
		await check_intercept(second, "night2")
		check("night2_return_plus4", float(N().t) == float(second.m.t0) + 4.0 and int(N().fork) == 0 and M.reef.hub_at(M.player.body.position) == 1)
	guard = 0
	while N().status == "walking" and guard < 40:
		guard += 1
		await walk(obvious(int(N().fork)), 0)
	failed = await wait_fail()
	card = M.hud.card_texts()
	check("third_seen_ends_night_seen_card", failed and N().status == "seen" and card.size() > 0 and card[0] == M.S.fail.seen.title, "status %s card %s" % [N().status, card])
	await tap(KEY_R)
	await frames(5)
	check("retry_night3", M.game.state == "play" and M.reef.sess.nights.size() == 3)

	# ---- 看浪 on hub 1 of night 3
	M.player.place(M.reef.hub_pos(1) + Vector3(0, 0.05, 0.5), 0.0)
	await frames(3)
	await hold(KEY_K, 3.2)
	var wv = M.reef.wave
	check("wave_picks_side", wv != null and wv.side in ["L", "R"] and M.reef.surge.visible)
	if wv != null:
		var other: String = "R" if wv.side == "L" else "L"
		var mouth: Vector3 = M.reef.point_on(0, other, 0.12)
		var blocked: Dictionary = M.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mouth + Vector3(-3, 1.0, 0), mouth + Vector3(3, 1.0, 0)))
		var hit_surge: bool = not blocked.is_empty() and blocked.collider.name == "surge_body"
		var t0 := float(N().t)
		var r := await walk(wv.side, 0)
		check("wave_blocks_other_side", hit_surge)
		check("wave_costs_one_minute", r.has("m") and r.m.how == "wave" and float(N().t) == t0 + 1.0 + float(C.LEVEL[0][wv.side].min), "t %s" % N().t)

	# ---- strategy A: near between stations, at stations the side she walks less (notebook); v7 at fork 7
	var console_checked := true
	var crab_tested := false
	var nights_tried := 0
	while not M.reef.landed and nights_tried < 4:
		while N().status == "walking" or (N().status == "shore" and not M.reef.landed):
			if N().status == "shore":
				M.player.place(M.reef.hub_pos(16) + Vector3(0, 0.05, 0), 0.0)
				await frames(5)
				break
			var f := int(N().fork)
			if f == 8 and not console_checked:
				console_checked = true
				await test_console()
			var side := obvious(f)
			if C.is_station(f):
				var sr: Dictionary = C.station_record(M.reef.sess.moves, f)
				var A = C.obvious(f)
				if A == null:
					var nb3: Dictionary = C.notebook(M.reef.sess.moves, f)
					side = "L" if int(nb3.a) < int(nb3.b) else "R"
				else:
					side = A if int(sr.a) < int(sr.b) else ("R" if A == "L" else "L")
			if f == 6 and not crab_tested:
				crab_tested = true
				await test_crab_and_boat()
				continue
			var r := await walk(side, 2)
			if r.has("error"):
				check("strategy_walk", false, r.error + " fork %d" % f)
				return
		if not M.reef.landed:
			nights_tried += 1
			await wait_fail()
			print("  night %d ended: %s" % [int(N().idx) + 1, N().status])
			await tap(KEY_R)
			await frames(3)
	check("scripted_walker_lands_inside_window", M.reef.landed and N().status == "shore" and float(N().t) <= float(C.P.WINDOW), "landed %s t %s nights %d" % [M.reef.landed, N().t, M.reef.sess.nights.size()])
	await until(func(): return M.phase == "shore", 5.0)
	await frames(30)
	check("landing_sets_phase_shore", M.phase == "shore", M.phase)
	await test_patroller_fairness()


func check_intercept(r: Dictionary, tag: String):
	var m: Dictionary = r.m
	var b: Dictionary = C.basis(M.reef.sess, m)
	var lines: Array = RT.basis_lines(C, M.reef.sess, m)
	var said: String = " | ".join(r.said)
	# her real counts, counted here from her own moves (not by the core)
	var pre: Array = M.reef.sess.moves.slice(0, int(m.basedOn))
	var my_n := 0
	var my_k := 0
	match String(b.top):
		"short", "ishort":
			for mv in pre:
				var s = C.shorter(int(mv.fork))
				if s != null:
					my_n += 1
					if mv.side == s:
						my_k += 1
		"stn":
			for mv in pre:
				if C.is_station(int(mv.fork)) and (C.obvious(int(mv.fork)) != null) == (C.obvious(int(m.fork)) != null):
					my_n += 1
			my_k = int(b.k)
		_:
			my_n = int(b.n)
			my_k = int(b.k)
	print("  intercept %s fork %d basis top=%s n=%d k=%d (mine %d/%d) said: %s" % [tag, int(m.fork) + 1, b.top, b.n, b.k, my_n, my_k, said])
	var ok: bool = lines.size() >= 1 and said.find(lines[0]) >= 0 and my_n == int(b.n) and my_k == int(b.k)
	if int(b.n) > 0:
		ok = ok and lines.size() >= 2 and said.find(lines[1]) >= 0 and lines[1].find(str(my_n)) >= 0
	check("intercept_basis_has_her_counts_" + tag, ok, "lines %s" % [lines])


func test_console():
	M.player.place(M.reef.hub_pos(9) + Vector3(0.0, 0.05, 1.8), 0.0)
	await frames(2)
	M.player.face(M.anchor("reef_console"))
	await frames(3)
	await tap(KEY_E)
	await frames(3)
	var lines: Array = M.hud.screen_lines()
	var rate: Dictionary = C.match_rate(M.reef.sess.log)
	var summary: String = lines[lines.size() - 1] if lines.size() > 0 else ""
	var pct := summary.find("%") >= 0
	check("reef_console_opens", lines.size() >= 3 and lines[0] == M.S.reef.console.name, str(lines))
	check("reef_console_percent_only_from_8", pct == bool(rate.show), "n %d show %s summary %s" % [rate.n, rate.show, summary])
	# a session with fewer than 8 compared steps shows counts only
	var real = M.reef.sess
	var tmp: Dictionary = C.new_session()
	C.start_night(tmp)
	for i in 5:
		C.move(tmp, "L", "self")
	M.reef.sess = tmp
	var s2: String = M.reef.console_summary()
	var rows2: Array = M.reef.console_rows()
	M.reef.sess = real
	check("reef_console_counts_only_below_8", s2.find("%") < 0 and C.match_rate(tmp.log).n < 8 and " ".join(rows2).find("0.") < 0, s2 + " / " + " ".join(rows2))
	await tap(KEY_E)


func test_crab_and_boat():
	# at the mouth of fork 7's v7 side: R-14 asks for a version
	var crab_p: Vector3 = M.anchor("crab_r14")
	M.player.place(M.reef.point_on(6, "R", 0.03) + Vector3(0, 0.05, 0), 0.0)
	await frames(2)
	var results := {}
	for opt in [0, 1, 2]:
		M.dialogue.done_once.erase("crab")
		M.robots.crab_mode = "hold"
		M.robots.crab_t = 0.0
		M.robots.crab.position = crab_p
		M.player.face(crab_p + Vector3(0, 0.3, 0))
		await frames(3)
		var tgt = M.interact.pick()
		await tap(KEY_E)
		var opened := await until(func(): return M.dialogue.menu_open, 30.0)
		if not opened:
			print("  crab dbg: player %s crab %s busy %s" % [M.player.body.position, M.robots.crab.global_position, M.dialogue.active])
		if opt < 2:
			await tap(KEY_1 + opt)
		else:
			await until(func(): return not M.dialogue.menu_open, 12.0)   # silence: let it time out
		await until(func(): return not M.dialogue.busy(), 30.0)
		results[opt] = M.flags.ch8_crab
		print("  crab option %d (target %s, menu %s): %s" % [opt, tgt.id if tgt else "none", opened, M.flags.ch8_crab])
	check("crab_sets_three_values", results.get(0) == "v7" and results.get(1) == "human" and results.get(2) == "silent", str(results))
	# answer v7 for the rest of the run so it leads the way
	M.dialogue.done_once.erase("crab")
	M.robots.crab.position = crab_p
	M.player.face(crab_p + Vector3(0, 0.3, 0))
	await frames(2)
	await tap(KEY_E)
	await until(func(): return M.dialogue.menu_open, 30.0)
	await tap(KEY_1)
	await until(func(): return not M.dialogue.busy(), 30.0)
	check("crab_v7_leads_with_lamp", M.robots.crab_mode == "lead" and M.robots.crab_lamp.visible)
	# take the v7 side past the commit line, then the spur to the boat
	for fr in [0.05, 0.25, 0.45, 0.58]:
		M.player.place(M.reef.point_on(6, "R", fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
	check("v7_side_committed", M.reef.last_m != null and int(M.reef.last_m.fork) == 6 and M.reef.last_m.side == "R")
	var spur: Array = M.L.reef.spur
	for i in range(0, spur.size(), 2):
		M.player.place(M.world.v3(spur[i]) + Vector3(0, 0.05, 0), 0.0)
		await frames(2)
	await stand(M.world.v3(spur[spur.size() - 1]) + Vector3(0, 0.05, 0), M.anchor("look_boat"))
	await tap(KEY_E)
	await frames(3)
	check("boat_look_sets_found_boat", M.flags.ch8_found_boat == true, "target %s" % [M.interact.target])
	# climb the coral steps onto the deck, into the wheelhouse
	var bc: Vector3 = M.world.v3(M.L.reef.boat.center)
	var deck := float(M.L.reef.boat.deck_y)
	await stand(bc + Vector3(1.0, deck + 0.1, 0.2), M.anchor("boat_drawer"))
	await frames(10)
	var on_deck: bool = M.player.body.is_on_floor() and M.player.body.position.y > deck - 0.2
	check("boat_deck_walkable", on_deck, "pos %s" % M.player.body.position)
	await hold(KEY_E, 1.3)
	check("take_probe_sets_flag", M.flags.ch8_probe == true and M.items.has("probe"), "target %s" % [M.interact.target])
	await stand(bc + Vector3(1.5, deck + 0.1, 0.0), M.anchor("look_boat_wall"))
	await tap(KEY_E)
	await frames(2)
	check("boat_wall_look", M.interact.looked.has("boat_wall"))
	# back to the v7 path and on to hub 8
	for fr in [0.7, 0.85, 0.97]:
		M.player.place(M.reef.point_on(6, "R", fr) + Vector3(0, 0.02, 0), 0.0)
		await frames(2)
	M.player.place(M.reef.hub_pos(8) + Vector3(0, 0.05, 0.5), 0.0)
	await frames(3)


## 300 scripted steps in a fresh session: the patroller only ever appears at forks 5, 8, 15 and never on v7.
func test_patroller_fairness():
	var real = M.reef.sess
	var saved_landed: bool = M.reef.landed
	M.reef.sess = C.new_session()
	M.reef.landed = false
	M.reef.patroller_log.clear()
	var steps := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var bad := []
	var appeared := 0
	M.reef.start_night()
	while steps < 300:
		var Nn: Dictionary = M.reef.sess.night
		if Nn.status != "walking":
			C.start_night(M.reef.sess)
			M.reef.sync_halves(false)
			M.reef.place_patroller()
			continue
		var f := int(Nn.fork)
		var side := "L" if rng.randf() < (0.8 if C.obvious(f) == "L" else 0.2) else "R"
		M.player.place(M.reef.point_on(f, side, 0.55), 0.0)
		M.reef.commit(side)
		steps += 1
		if M.robots.patroller.visible:
			var pf := int(M.robots.patroller.get_meta("fork"))
			var ps: String = M.robots.patroller.get_meta("side")
			appeared += 1
			if not C.is_station(pf) or pf >= 15 or bool(C.LEVEL[pf][ps].v7):
				bad.append([pf, ps])
		if M.dialogue.menu_open or M.reef.busy:
			await until(func(): return M.dialogue.menu_open, 20.0)
			await tap(KEY_1)
			await until(func(): return not M.reef.busy, 20.0)
		if M.game.state == "fail":
			M.hud.hide_card()
			M.game.state = "play"
	for e in M.reef.patroller_log:
		if e[2] and (not C.is_station(int(e[0])) or bool(C.LEVEL[int(e[0])][e[1]].v7)):
			bad.append(e)
	print("  fairness: %d steps, patroller placed %d times, %d nights" % [steps, M.reef.patroller_log.filter(func(e): return e[2]).size(), M.reef.sess.nights.size()])
	check("patroller_only_at_stations_never_v7_300_steps", bad.is_empty() and steps >= 300 and M.reef.patroller_log.filter(func(e): return e[2]).size() > 0, str(bad))
	M.reef.sess = real
	M.reef.landed = saved_landed
	M.robots.patroller_at(null)
	M.game.state = "play"
	M.hud.hide_card()
	M.dialogue.abort()
	M.runner.clear()


# ================================================================ stage 2
func read_at(id: String) -> Vector3:
	return M.anchor(M.S.reads[id].at)


## Stand 1 m in front of a read's anchor (on the floor), facing it.
func stand_at_read(id: String, dist := 1.0):
	var a := read_at(id)
	var p: Vector3 = M.anchor(id + "_stand")
	var dir := Vector3(p.x - a.x, 0, p.z - a.z).normalized()
	var q := Vector3(a.x, float(M.L.meta.ground_y), a.z) + dir * dist
	await stand(q, a)


func do_read_iface(id: String) -> bool:
	if not M.game.iface:
		await tap(KEY_Q)
	await stand_at_read(id, 1.2)
	await hold(KEY_E, float(M.S.reads[id].hold) + 0.4)
	await until(func(): return not M.runner.busy(), 30.0)
	return M.interact.done[id]


func do_read_mental(id: String, answer: String) -> bool:
	if M.game.iface:
		await tap(KEY_Q)
	await stand_at_read(id, 0.9)
	await hold(KEY_E, float(M.S.reads[id].hold) * 1.5 + 0.4)
	if M.interact.input_ctx == null:
		return false
	await type_number(answer)
	await frames(3)
	return M.interact.done[id]


func reset_reads():
	for k in M.interact.done:
		M.interact.done[k] = false
	M.interact.logged.clear()
	M.interact.mental.clear()
	M.interact.needs_met.clear()
	M.interact.counted.clear()
	M.interact.all_fired = false
	M.interact.looked.erase("rack_nameplate")
	M.hud.ledger_on = false
	M.hud.ledger_p.visible = false
	M.flags.ch8_mental_reads = 0
	M.set_phase("plant")
	M.runner.clear()
	M.hud.clear_subs()


func look_nameplate():
	await stand(M.anchor("look_nameplate") + Vector3(0, -0.9, 1.2), M.anchor("look_nameplate"))
	await tap(KEY_E)
	await frames(3)


func stack_by_thermal():
	if not M.game.iface:
		await tap(KEY_Q)
	await stand(Vector3(M.anchor("stack_flue").x + 6.0, 0.6, -312.0), M.anchor("stack_flue"))
	await tap(KEY_T)
	M.thermal.set_span("wide")
	await frames(80)
	await tap(KEY_T)


func stage2():
	M.game.brain = 0.0
	# ---- the shore: the warm tongue only in the narrow span
	var land: Vector3 = M.anchor("landing")
	await stand(Vector3(8.5, 0.6, land.z - 6.0), M.anchor("look_tongue"))
	var t_off = M.interact.pick()
	await tap(KEY_T)
	M.thermal.set_span("mid")
	await frames(2)
	var t_mid = M.interact.pick()
	var tongue_T: float = M.thermal.sea_temp(M.anchor("outfall_mouth").x, M.anchor("outfall_mouth").z + 2.0)
	M.thermal.set_span("narrow")
	await frames(2)
	var t_nar = M.interact.pick()
	await tap(KEY_E)
	await frames(2)
	check("warm_tongue_only_in_narrow", (t_off == null or t_off.id != "warm_tongue") and (t_mid == null or t_mid.id != "warm_tongue") and t_nar != null and t_nar.id == "warm_tongue" and M.interact.looked.has("warm_tongue"),
		"off %s mid %s narrow %s" % [t_off, t_mid, t_nar])
	check("warm_tongue_is_plus8", absf(M.thermal.sea_temp(M.anchor("outfall_mouth").x, M.anchor("outfall_mouth").z) - 38.2) < 0.3 and absf(M.thermal.sea_temp(-60, -150) - 30.2) < 0.05, "mouth %.2f" % tongue_T)
	await tap(KEY_T)
	# into the gallery: phase plant
	await stand(M.anchor("gallery_mid"), M.anchor("gallery_mid") + Vector3(0, 0, -5))
	await frames(40)
	check("gallery_sets_phase_plant", M.phase == "plant", M.phase)
	check("gallery_floor", M.player.body.is_on_floor(), str(M.player.body.position))

	# ---- the guide: registration choice (test "no" first, then "yes")
	await test_guide("no")
	check("guide_unregistered", M.flags.ch8_registered == false)
	await test_dog(false)
	M.robots.grace = 1e9     # keep the quadruped calm while the reads are tested; it is tested again below

	# ---- preconditions
	reset_reads()
	await stand_at_read("balance", 1.2)
	await hold(KEY_E, 3.0)
	check("balance_refuses_before_stack_gen", not M.interact.done.balance)
	await stand_at_read("headcount", 1.2)
	await hold(KEY_E, 3.4)
	check("headcount_refuses_before_nameplate", not M.interact.done.headcount)
	await stand_at_read("stack", 1.2)
	await hold(KEY_E, 3.4)
	check("stack_needs_temperature", not M.interact.done.stack)
	# stack over-range in mid, 312 in wide
	await stand(Vector3(M.anchor("stack_flue").x + 6.0, 0.6, -312.0), M.anchor("stack_flue"))
	await tap(KEY_T)
	M.thermal.set_span("mid")
	await frames(4)
	var r_mid: String = M.hud.tread_l.text
	M.thermal.set_span("wide")
	await frames(70)
	var r_wide: String = M.hud.tread_l.text
	await tap(KEY_T)
	check("stack_over_range_mid_312_wide", r_mid == M.S.thermal.over % 60 and r_wide == "312.0 °C", "mid '%s' wide '%s'" % [r_mid, r_wide])
	check("stack_thermal_lock_meets_need", M.interact.needs_met.get("stack.temperature") == "thermal_wide")

	# ---- all reads with the interface on (water skipped): ledger without the water row
	M.game.brain = 0.0
	var ok_iface := true
	for id in ["stack", "gen", "balance"]:
		var ok: bool = await do_read_iface(id)
		M.game.brain = 0.0
		ok_iface = ok_iface and ok
		check("read_%s_iface" % id, ok and M.interact.logged.has(id))
	await look_nameplate()
	check("nameplate_look_meets_need", M.interact.needs_met.has("headcount.nameplate"))
	var ok_h: bool = await do_read_iface("headcount")
	M.game.brain = 0.0
	check("read_headcount_iface", ok_h and M.interact.logged.has("headcount"))
	await until(func(): return M.phase == "rehearsal", 30.0)
	var rows: Array = M.hud.ledger_rows()
	check("ledger_after_four_reads_no_water_row", M.hud.ledger_on and rows.size() >= 6 and not rows.has(M.S.reads.water.ledger_row[0]), str(rows))
	check("phase_rehearsal_after_all_read", M.phase == "rehearsal", M.phase)

	# ---- all reads in the head (interface off): wrong answer first, then right; probe for the stack
	reset_reads()
	await look_nameplate()
	await stand_at_read("gen", 0.9)
	if M.game.iface:
		await tap(KEY_Q)
	await hold(KEY_E, float(M.S.reads.gen.hold) * 1.5 + 0.4)
	var opened: bool = M.interact.input_ctx != null
	await type_number("12")
	check("mental_wrong_does_not_complete", opened and not M.interact.done.gen and M.interact.input_ctx != null)
	await type_number("30")
	await frames(2)
	check("read_gen_mental", M.interact.done.gen and not M.interact.logged.has("gen") and int(M.flags.ch8_mental_reads) == 1 and M.game.brain < 0.05,
		"done %s brain %.2f" % [M.interact.done.gen, M.game.brain])
	# probe at the sample port with thermal off (interface off)
	await stand(M.anchor("stack_port") + Vector3(1.0, -0.6, 0), M.anchor("stack_port"))
	await hold(KEY_E, 1.8)
	check("probe_gives_stack_temperature", M.interact.needs_met.get("stack.temperature") == "probe" and not M.thermal.on)
	var ok_s: bool = await do_read_mental("stack", "26.7")
	check("read_stack_mental_via_probe", ok_s and not M.interact.logged.has("stack"))
	var ok_b: bool = await do_read_mental("balance", "47")
	check("read_balance_mental", ok_b)
	# water: count gate, both wrong and right
	await stand_at_read("water", 0.9)
	await hold(KEY_E, float(M.S.reads.water.hold) * 1.5 + 0.4)
	var count_open: bool = M.interact.input_ctx != null and M.interact.input_ctx.kind == "count"
	await type_number("9")
	var still: bool = M.interact.input_ctx != null and not M.interact.counted.get("water", false)
	await type_number("10")
	check("tower_count_gate", count_open and still and M.interact.counted.get("water", false), "open %s still %s" % [count_open, still])
	var ok_w: bool = await do_read_mental("water", "47")
	check("read_water_mental", ok_w)
	var ok_hc: bool = await do_read_mental("headcount", "5000")
	check("read_headcount_mental", ok_hc and int(M.flags.ch8_mental_reads) == 5, "mental %s" % M.flags.ch8_mental_reads)
	await until(func(): return M.hud.ledger_on, 20.0)
	await frames(10)
	var rows2: Array = M.hud.ledger_rows()
	check("ledger_includes_water_row_when_done", rows2.has(M.S.reads.water.ledger_row[0]), str(rows2))
	# and water done with the interface on works too
	M.interact.done.water = false
	M.interact.counted.erase("water")
	await stand_at_read("water", 1.2)
	if not M.game.iface:
		await tap(KEY_Q)
	await hold(KEY_E, 0.5)
	if M.interact.input_ctx != null:
		await type_number("10")
	await hold(KEY_E, float(M.S.reads.water.hold) + 0.4)
	check("read_water_iface", M.interact.done.water and M.interact.logged.has("water"))
	M.game.brain = 0.0

	# ---- quadruped: registered visitor
	await test_guide("yes")
	check("guide_registered", M.flags.ch8_registered == true and M.flags.get("_reg_time", "") != "")
	await test_dog(true)

	# ---- compute hall: commit_exit on entering, the schedule screen tells the truth
	await stand(M.anchor("compute_door") + Vector3(0, -1.0, 1.5), M.anchor("compute_door") + Vector3(0, 0, -6))
	await frames(5)
	M.player.place(M.anchor("compute_door") + Vector3(0, -1.0, 0), 0.0)
	await frames(10)
	var ex = M.reef.sess.get("exit")
	check("commit_exit_on_compute_door", ex != null and int(ex.fork) == 15 and absf(float(ex.conf) - float(ex.conf)) == 0.0, str(ex))
	await stand(M.anchor("room_inside") + Vector3(1.0, 0, 2.0), M.anchor("look_schedule"))
	await tap(KEY_E)
	await frames(3)
	var lines: Array = M.hud.screen_lines()
	var key := "none"
	if ex != null and ex.side != null:
		key = "robot" if ex.robot else "no_robot"
	var want: String = M.runner.fill(M.S.looks.filter(func(l): return l.id == "room_screen")[0].exit_line[key], M.runtime_vars())
	check("schedule_screen_matches_exit", lines.has(want) and M.world.schedule_label.text.find(want) >= 0, "want %s got %s" % [want, lines])
	check("room_sets_found_room", M.flags.ch8_found_room == true)
	await tap(KEY_E)
	# ---- the rehearsal hall: walkable, 5,000 lights
	await stand(M.anchor("hall_door") + Vector3(0, -1.0, 0), M.anchor("look_podium"))
	press(KEY_W, true)
	await frames(120)
	press(KEY_W, false)
	check("rehearsal_hall_walkable", M.player.body.is_on_floor() and M.player.body.position.z < M.anchor("hall_door").z - 3.0, str(M.player.body.position))
	check("rehearsal_hall_5000_lights", M.world.hall_light_count == 5000, str(M.world.hall_light_count))


func test_guide(answer: String):
	M.dialogue.done_once.erase("guide")
	M.dialogue.visited.erase("guide/register")
	M.dialogue.answered.clear()
	var g: Vector3 = M.anchor("guide_robot")
	await stand(g + Vector3(-0.3, 0.0, 2.0), g + Vector3(0, 1.4, 0))
	await tap(KEY_E)
	var op := await until(func(): return M.dialogue.menu_open, 30.0)
	if not op:
		print("  guide dbg: active '%s' node %s target %s input %s frozen %s state %s" % [M.dialogue.active, M.dialogue.node_id, M.interact.target, M.interact.input_ctx, M.player.frozen, M.game.state])
	await tap(KEY_1)      # 这里产多少水？
	await until(func(): return M.dialogue.menu_open, 30.0)
	await tap(KEY_6)      # （不问了）
	await until(func(): return M.dialogue.menu_open and M.dialogue.node_id == "reg_menu", 40.0)
	await tap(KEY_1 if answer == "yes" else KEY_2)
	await until(func(): return not M.dialogue.busy(), 30.0)


func test_dog(registered: bool):
	M.systems.clear_tickets()
	M.robots.reset()
	M.robots.grace = 0.0
	if M.game.state != "play":
		M.game.state = "play"
	var said0: int = M.runner.said.size()
	# stand on the quadruped's patrol line ahead of it, in the open
	var d = M.robots.dog
	M.player.place(M.anchor("turbine_door") + Vector3(-6, -1.0, 3.0), 0.0)   # out of sight while it sets off
	await until(func(): return d.state == "patrol" and cos(d.yaw) < -0.95, 20.0)
	var ahead: Vector3 = Vector3(d.pos.x, 0.6, d.pos.z) + Vector3(sin(d.yaw), 0, cos(d.yaw)) * 8.0
	M.player.place(ahead, 0.0)
	M.player.face(Vector3(d.pos.x, 1.0, d.pos.z))
	if registered:
		await frames(60 * 8)
		var lines: Array = M.runner.said_since(said0)
		var visitor: String = M.S.robots.lines.dog.visitor
		# 北岸 2.0: a registered visitor outside the visitor zones may also be queued (the dog is busy) or sent back to the
		# visitor centre; she is never chased and never fails
		var queued: bool = lines.has(M.S.v2.robots.dog.busy_see) or M.systems.returns > 0
		check("dog_registered_visitor_never_escalates", M.game.state == "play" and M.robots.escort == null and d.state in ["patrol", "think"] and (lines.count(visitor) == 1 or queued),
			"state %s lines %s" % [d.state, lines])
	else:
		var last: String = M.interact.last_read
		await until(func(): return M.game.state == "fail", 30.0)
		var card: Array = M.hud.card_texts()
		check("dog_unregistered_escorts_to_taxi_fail", M.game.state == "fail" and card.size() > 0 and card[0] == M.S.fail.taxi.title, "state %s det %.2f" % [d.state, d.det])
		await tap(KEY_R)
		await frames(5)
		var want: Vector3 = M.anchor(last + "_stand") if last != "" else M.anchor("plant_entry")
		var pp: Vector3 = M.player.body.position
		check("fail_retry_returns_to_last_read", M.game.state == "play" and Vector2(pp.x - want.x, pp.z - want.z).length() < 1.0, "pos %s want %s" % [pp, want])


## What Stage 2 left untested: the clock while walking, 03 with the interface off, the room door.
func extras():
	M.hud.hide_card()
	M.game.state = "play"
	M.player.frozen = false
	M.dialogue.abort()
	M.runner.clear()
	# 03 is in her pocket: it speaks with the interface off
	if M.game.iface:
		await tap(KEY_Q)
	var n0: int = M.runner.said.size()
	var line: String = M.S.reef.console.o3[0]
	M.runner.now([["o3", line]])
	await frames(3)
	check("o3_speaks_with_interface_off", not M.game.iface and M.runner.said_since(n0).has(line) and M.hud.sub_texts().has(line))
	await tap(KEY_Q)
	# the room door opens as she comes close and closes behind her
	var door: Node3D = M.world.room_door
	await stand(M.anchor("look_room_door") + Vector3(-3.5, -0.9, 0), M.anchor("look_room_door"))
	await frames(90)
	var closed_far: bool = absf(door.rotation.y) < 0.05
	M.player.place(M.anchor("look_room_door") + Vector3(-1.0, -0.9, 0), 0.0)
	await frames(90)
	# per-zone budget, for the report (counted from the scene)
	for zz in M.L.zones:
		var box := AABB(Vector3(zz.min[0], zz.min[1], zz.min[2]), Vector3(zz.max[0] - zz.min[0], zz.max[1] - zz.min[1], zz.max[2] - zz.min[2]))
		var nl := 0
		var ns := 0
		for l in M.world.lights:
			if box.has_point(l.global_position):
				nl += 1
				if l.shadow_enabled:
					ns += 1
		var ng := 0
		for gi in M.find_children("*", "GeometryInstance3D", true, false):
			if gi is GeometryInstance3D and box.has_point((gi as Node3D).global_position):
				ng += 1
		print("  zone %-8s lights %3d (shadowed %d)  geometry nodes %4d" % [zz.id, nl, ns, ng])
	var shadowed: int = M.world.lights.filter(func(l): return l.shadow_enabled).size()
	check("shadow_lights_capped", shadowed <= 8, str(shadowed))
	M.quality(false)
	var low_ok: bool = not M.env.volumetric_fog_enabled and not M.env.ssr_enabled and M.world.lights.all(func(l): return not l.shadow_enabled)
	M.quality(true)
	check("quality_low_is_cheaper", low_ok)
	check("room_door_opens_when_near", closed_far and door.rotation.y < -1.0, "far %s near %.2f" % [closed_far, door.rotation.y])


## Four full playthroughs, each in its own process (a fresh game): tests/test_styles.gd.
func styles():
	for st in [1, 2, 3, 4, 5]:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--", "--test", "--style=%d" % st], out, true)
		var text := "".join(out)
		var ok := code == 0 and text.find("PASS STYLE %d" % st) >= 0
		for l in text.split("\n"):
			if l.begins_with("PASS ") or l.begins_with("FAIL ") or l.begins_with("  "):
				print("  [%d] %s" % [st, l])
		check("full_chapter_style_%d" % st, ok, "exit %d" % code)


## 北岸 2.0 step A: the real walker and the space checks, in fresh games (tests/test_v2.gd).
func stage6a():
	for md in ["free", "normal"]:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--", "--test", "--v2=%s" % md], out, true)
		var text := "".join(out)
		var ok := code == 0 and text.find("PASS V2 %s" % md) >= 0
		for l in text.split("\n"):
			if l.begins_with("PASS ") or l.begins_with("FAIL ") or l.begins_with("  "):
				print("  [6A %s] %s" % [md, l])
		check("stage6a_%s" % md, ok, "exit %d" % code)


## 北岸 2.0 step B part 1: the bus (unit), the systems and the robots in the real level, creative mode (tests/test_v2.gd).
func stage6b1():
	for md in ["b1", "b1free"]:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--", "--test", "--v2=%s" % md], out, true)
		var text := "".join(out)
		var ok := code == 0 and text.find("PASS V2 %s" % md) >= 0
		for l in text.split("\n"):
			if l.begins_with("PASS ") or l.begins_with("FAIL ") or l.begins_with("  "):
				print("  [6B1 %s] %s" % [md, l])
		check("stage6b1_%s" % md, ok, "exit %d" % code)


## One lane's own test process (6B2): `--v2=<md>` runs tests/test_<md>.gd.
func lane_process(md: String, label: String):
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--", "--test", "--v2=%s" % md], out, true)
	var text := "".join(out)
	var ok := code == 0 and text.find("PASS V2 %s" % md) >= 0
	for l in text.split("\n"):
		if l.begins_with("PASS ") or l.begins_with("FAIL ") or l.begins_with("  "):
			print("  [%s] %s" % [label, l])
	check("stage6b2_%s" % md, ok, "exit %d" % code)


func parity():
	if not FileAccess.file_exists("res://tests/parity.gd"):
		check("core_parity", false, "tests/parity.gd missing")
		return
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/parity.gd"], out, true)
	var text := "".join(out)
	var ok := code == 0 and text.find("PASS REEF CORE PARITY") >= 0
	var tail := ""
	for l in text.split("\n"):
		if l.begins_with("sessions "):
			tail = l
	check("core_parity", ok, "exit %d" % code)
	print("  ", tail)
