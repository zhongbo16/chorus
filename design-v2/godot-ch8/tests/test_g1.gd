extends "res://tests/test_c1.gd"
## 北岸 2.0, lane G (`-- --test --v2=g1`): every route the predictor writes can be guarded.
##  reach    each of the twelve wait points (4 targets x door/over/under): a `wait` ticket opened the way the
##           predictor opens it; the robots start at their usual places and walk for real on their graphs; prints who
##           reached it and how long it walked
##  thermal  a waiting robot's module at predict.wait_module_c in mid / wide (its usual temperature in narrow); the
##           thermal_wait line plays the first time she sees one (through the loft's grating), once, and not through
##           a floor
##  lines    each v2.slips.first* line plays once, at its moment; schedule_add.yao_sea when she reads the room screen
##  style 5  a full play by three ways with real input, from landing to the end card (tests/test_g5.gd, its own process)
## Players are placed by the test; robots walk. The last line is `PASS V2 g1` or `FAILED V2 g1 (n)`.

var reach_log: Array = []      # [target, kind, robot, seconds, metres]


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 8.0
	mode = "g1"
	PR = M.predict
	await get_tree().process_frame
	M.start_game()
	await frames(3)
	M.jump.go("shore")
	await frames(5)
	M.robots.grace = 999.0
	await t_reach()
	if not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--g1only=")):
		await t_lines()
	check("g1_robots_on_their_graphs", M.bots.off_graph == 0, "%d frames, last %s" % [M.bots.off_graph, M.bots.off_note])
	if not OS.get_cmdline_user_args().has("--no-g5"):
		style_five()
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


# ================================================================ helpers
func park():
	# on the shore, where no robot sees her and no zone step happens
	M.player.place(Vector3(0.0, 0.65, -189.0), 0.0)
	await frames(2)


func home_all():
	for tg in PR.waits.keys():
		PR.stand_down(tg, false)
	for t in M.systems.bus.live():
		M.systems.bus.close(t, "done", M.systems.now)
	await frames(2)
	for id in M.bots.bots:
		var r = M.bots.bots[id]
		r.job = null
		r.phase = ""
		r.route = []
		r.ri = 0
		r.halt = false
		r.reset()
	await frames(2)


## A wait ticket exactly as predict.sync_waits opens one.
func open_wait(tg: String, kind: String) -> Dictionary:
	var at: Array = M.systems.pos_of(str(PR.route(tg, kind).wait_at))
	var W: Dictionary = PR.P.wait_ticket
	var t: Dictionary = M.systems.open_ticket("auto", "wait_" + tg, str(W.action), "visitor", int(W.priority), at, {"no_merge": true})
	t.wait_target = tg
	t.wait_kind = kind
	PR.waits[tg] = {"t": t, "kind": kind, "conf": 0.9}
	return t


func at_wait(t: Dictionary):
	if t.assignee.is_empty():
		return null
	var r = M.bots.bots.get(str(t.assignee[0]))
	if r == null or r.job != t or r.phase != "work":
		return null
	if Vector2(r.pos.x - float(t.at[0]), r.pos.z - float(t.at[2])).length() > 0.9:
		return null
	return r


# ================================================================ reach
func t_reach():
	var bad := []
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g1only="):
			only = a.substr(9)
	for tg in ["plant", "turbine", "compute", "hall"]:
		for kind in ["door", "over", "under"]:
			if only != "" and only.find(tg + "_" + kind) < 0:
				continue
			await park()
			await home_all()
			var t := open_wait(tg, kind)
			var t0: float = M.systems.now
			var start := {}
			for id in M.bots.bots:
				start[id] = M.bots.bots[id].pos
			var ok := await wait_s(300.0, func(): return at_wait(t) != null)
			var r = at_wait(t)
			var secs: float = M.systems.now - t0
			if not ok:
				var dbg := ""
				for rid in t.assignee:
					var rr = M.bots.bots[rid]
					dbg += " %s pos %s phase %s job %s route %d/%d halt %s" % [rid, str(rr.pos), rr.phase, str(rr.job.id if rr.job else null), rr.ri, rr.route.size(), rr.halt]
				bad.append("%s/%s: state %s%s" % [tg, kind, str(t.state), dbg])
				reach_log.append([tg, kind, "-", -1.0, -1.0])
				print("  reach %-8s %-5s nobody (state %s)" % [tg, kind, str(t.state)])
				continue
			var metres: float = M.bots.length([start[r.rid]] + M.bots.route_segs(M.bots.graph_of(r).segs, start[r.rid], Vector3(float(t.at[0]), r.floor_y, float(t.at[2]))))
			reach_log.append([tg, kind, r.rid, snappedf(secs, 0.1), snappedf(metres, 0.1)])
			print("  reach %-8s %-5s %-12s %6.1f s  %6.1f m from its usual place" % [tg, kind, r.rid, secs, metres])
			if tg == "hall" and kind == "over":
				await t_thermal(t, r)
	check("g1_every_wait_point_reached_by_a_robot", bad.is_empty(), str(bad))
	await home_all()


# ================================================================ thermal
func t_thermal(t: Dictionary, r):
	var th = M.thermal
	var SLt: String = str(M.S.v2.slips.thermal_wait)
	var hot_c := float(PR.P.wait_module_c)
	var mod: GeometryInstance3D = r.hot[0][0]
	var said := func(): return M.runner.said.filter(func(e): return e[2] == SLt).size()
	M.runner.clear()
	# 1. from the pit right below, looking up at it through the hall floor: not seen
	await stand(Vector3(2.0, -3.55, -440.0), mod.global_position)
	th.set_span("wide")
	th.enable()
	await frames(30)
	var through_floor: bool = PR.watch.sees(mod.global_position)
	check("g1_thermal_not_through_floor", not through_floor and said.call() == 0 and not PR.said.has("wait_seen_thermal"), "sees %s said %d" % [through_floor, said.call()])
	# 2. from the loft, narrow span: its usual temperature, no line
	th.set_span("narrow")
	await stand(Vector3(-6.0, float(M.L.v2.levels.loft) + 0.05, -449.1), mod.global_position)
	await frames(30)
	var narrow_t := float(mod.get_meta("temp_now", -1.0))
	check("g1_thermal_narrow_usual_temperature", absf(narrow_t - 37.0) < 0.5 and said.call() == 0, "module %.1f said %d" % [narrow_t, said.call()])
	# 3. mid span: 71 °C, seen through the loft's grating, the line plays once
	th.set_span("mid")
	await frames(10)
	var mid_t := float(mod.get_meta("temp_now", -1.0))
	var seen: bool = PR.watch.sees(mod.global_position)
	await wait_s(8.0, func(): return said.call() > 0)
	check("g1_thermal_mid_module_hot", absf(mid_t - hot_c) < 0.5, "module %.1f want %.1f" % [mid_t, hot_c])
	check("g1_thermal_seen_through_grating_line_plays", seen and said.call() == 1 and PR.watch.seen_log.size() == 1, "seen %s said %d log %s" % [seen, said.call(), str(PR.watch.seen_log)])
	# 4. wide span, look again: still hot, the line does not play again
	th.set_span("wide")
	M.player.face(mod.global_position + Vector3(0, 0, 3.0))
	await frames(10)
	M.player.face(mod.global_position)
	await frames(60)
	await wait_s(3.0)
	check("g1_thermal_wide_hot_line_once", absf(float(mod.get_meta("temp_now", -1.0)) - hot_c) < 0.5 and said.call() == 1, "module %.1f said %d" % [float(mod.get_meta("temp_now", -1.0)), said.call()])
	th.disable()
	# 5. stood down: back to its usual temperature
	PR.stand_down("hall", false)
	await frames(60)
	check("g1_thermal_back_to_usual_after_wait", absf(float(r.hot[0][1]) - 37.0) < 0.5, "base %.1f" % float(r.hot[0][1]))
	th.set_span("mid")
	await park()


# ================================================================ the first lines and the sea row
func first_text(key: String) -> String:
	var steps: Array = M.S.v2.slips[key]
	return str(steps[0][1])


func said_n(txt: String) -> int:
	return M.runner.said.filter(func(e): return e[2] == txt).size()


## Forge the pending forecast of target tg and print it on its printer.
func forge(tg: String, pick, robot: bool, conf: float, top: String) -> Dictionary:
	var f: Dictionary = PR.core.commit(PR.PS, PR.ctx_for(tg))
	f.pick = pick
	f.robot = robot
	f.conf = conf
	f.top = top
	PR.print_slip(tg, f)
	return f


func tear(printer: String) -> bool:
	var had: bool = PR.printer_slip(printer) != null
	M.plant.use({"kind": "device", "id": printer})
	await frames(2)
	M.hud.screen_hide()
	M.interact.screen_on = ""
	return had


## Steps queued: play them out (runner speed 8) and return the said count of a text.
func settle():
	await wait_s(12.0, func(): return not M.runner.busy())


func t_lines():
	await restart(false, true)
	M.runner.clear()
	PR.said.clear()
	var keys := ["first", "first_low", "first_arranged", "first_clear", "first_miss", "first_walked_in"]
	var n0 := {}
	for k in keys:
		n0[k] = said_n(first_text(k))
	var moments := {}
	# 1. a slip with a route and no robot, torn: first, then first_low
	forge("turbine", "door", false, 0.45, "freq")
	var had := await tear("printer_yard")
	await settle()
	moments["first"] = had and said_n(first_text("first")) == n0.first + 1
	moments["first_low"] = said_n(first_text("first_low")) == n0.first_low + 1 and said_n(first_text("first_arranged")) == n0.first_arranged
	# 2. a slip with a waiting robot (a real ticket, a real robot on it), torn: first_arranged
	var t := open_wait("plant", "over")
	await wait_s(20.0, func(): return t.assignee.size() > 0)
	forge("plant", "over", true, 0.8, "same")
	had = await tear("printer_visitor")
	await settle()
	moments["first_arranged"] = had and t.assignee.size() > 0 and said_n(first_text("first_arranged")) == n0.first_arranged + 1
	# 3. a slip written from the log, torn: first_clear
	forge("compute", "door", false, 0.5, "clear")
	had = await tear("printer_turbine")
	await settle()
	moments["first_clear"] = had and said_n(first_text("first_clear")) == n0.first_clear + 1
	# 4. a resolve where a robot was written on another route: first_miss
	var nm0 := said_n(first_text("first_miss"))
	forge("compute", "over", true, 0.8, "same")
	PR.resolve("compute", "door")
	await settle()
	moments["first_miss"] = said_n(first_text("first_miss")) == nm0 + 1
	# 5. a resolve where a robot waited on her route: first_walked_in
	forge("hall", "door", true, 0.8, "same")
	PR.resolve("hall", "door")
	await settle()
	moments["first_walked_in"] = said_n(first_text("first_walked_in")) == n0.first_walked_in + 1
	# again, every moment once more: nothing is said twice
	forge("turbine", "under", false, 0.4, "freq")
	await tear("printer_yard")
	forge("plant", "over", true, 0.8, "same")
	await tear("printer_visitor")
	PR.entered.erase("compute")
	PR.entered.erase("hall")
	forge("compute", "over", true, 0.8, "same")
	PR.resolve("compute", "door")
	forge("hall", "door", true, 0.8, "same")
	PR.resolve("hall", "door")
	await settle()
	var counts := {}
	for k in keys:
		counts[k] = said_n(first_text(k)) - int(n0[k])
	for k in keys:
		check("g1_line_%s_once_at_its_moment" % k, moments.get(k, false) and int(counts[k]) == 1, "moment %s count %d" % [str(moments.get(k)), int(counts[k])])
	PR.stand_down("plant", false)
	# the room screen with the sea row on it: yao_sea after the screen's lines, once
	var ys: String = str(M.S.v2.schedule_add.yao_sea)
	var y0 := said_n(ys)
	await stand(M.anchor("look_schedule") + Vector3(0, -1.0, 1.2), M.anchor("look_schedule"))
	var row_on: bool = str(M.world.schedule_label.text).find(str(M.S.v2.schedule_add.sea)) >= 0
	M.interact.do_look("room_screen")
	await settle()
	var after_first := said_n(ys)
	var yi := -1
	var si := -1
	for i in M.runner.said.size():
		if M.runner.said[i][2] == ys:
			yi = i
	for i in M.runner.said.size():
		if M.runner.said[i][2] == str(M.S.looks.filter(func(x): return x.id == "room_screen")[0].yao2):
			si = i
	M.hud.screen_hide()
	M.interact.screen_on = ""
	await frames(300)
	M.interact.do_look("room_screen")
	await settle()
	M.hud.screen_hide()
	M.interact.screen_on = ""
	check("g1_yao_sea_on_reading_room_screen_once", row_on and after_first == y0 + 1 and said_n(ys) == y0 + 1 and yi > si and si >= 0,
		"row %s first %d->%d now %d order %d>%d" % [row_on, y0, after_first, said_n(ys), yi, si])
	await home_all()


# ================================================================ style five, in its own process
func style_five():
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--", "--test", "--v2=g5"], out, true)
	var text := "".join(out)
	for l in text.split("\n"):
		if l.begins_with("PASS ") or l.begins_with("FAIL ") or l.begins_with("  "):
			print("  [g5] %s" % l)
	check("g1_style_five_three_ways", code == 0 and text.find("PASS V2 g5") >= 0, "exit %d" % code)
