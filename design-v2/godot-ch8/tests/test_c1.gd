extends "res://tests/test_v2.gd"
## 北岸 2.0 step C, lane E (`-- --test --v2=c1`): the plant predictor wired. Robots walk for real; the player walks
## the layout's routes with the real walker (test_v2.gd) and is placed only at a route's start. Every check prints
## PASS / FAIL; the last line is `PASS V2 c1` or `FAILED V2 c1 (n)`.

var PR                          # main.predict
var waits_opened: Array = []    # every wait ticket seen (ids) during a stretch


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 8.0
	mode = "c1"
	PR = M.predict
	await get_tree().process_frame
	core_tests()
	M.start_game()
	await frames(3)
	M.jump.go("shore")
	await frames(5)
	for step in [t_landing, t_doors_registered, t_prepared_iface, t_alternating, t_clear_basis, t_exit]:
		await step.call()
		print("  [graph] after %s: off-graph frames %d %s" % [step.get_method(), M.bots.off_graph, M.bots.off_note])
	await t_interlude_and_result()
	check("c1_robots_on_their_graphs", M.bots.off_graph == 0, "%d frames, last %s" % [M.bots.off_graph, M.bots.off_note])
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


# ================================================================ the two pure tests, inside the project
func core_tests():
	for spec in [["plant_parity", "PASS plant_parity", "plant sessions"], ["plant_text_test", "", ""]]:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/%s.gd" % spec[0]], out, true)
		var txt := "".join(out)
		var tail := ""
		for l in txt.split("\n"):
			if (spec[2] != "" and l.begins_with(spec[2])) or l.begins_with("PASS") or l.begins_with("FAIL") or l.find("checks") >= 0:
				tail += l.strip_edges() + " | "
		check("c1_" + spec[0], code == 0 and (spec[1] == "" or txt.find(spec[1]) >= 0), "exit %d: %s" % [code, tail])
		print("  ", spec[0], ": ", tail)


# ================================================================ helpers
func pending(tg: String):
	return PR.PS.pending.get(tg)


func wait_tickets() -> Array:
	return M.systems.bus.tickets.filter(func(t): return t.action == "wait")


var wait_base := 0

func note_waits():
	for t in wait_tickets():
		if int(t.id) >= wait_base and not (int(t.id) in waits_opened):
			waits_opened.append(int(t.id))


func walk_id(id: String) -> String:
	for r in M.L.routes:
		if r.id == id:
			M.robots.grace = 999.0
			var err: String = await walk_route(r)
			await frames(3)
			return err
	return "no route " + id


## Steps without placing (the walker of walk_route).
func run_steps(steps: Array) -> String:
	for st in steps:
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
			return "%s: %s" % [str(st), err]
	release_all()
	return ""


## Close every open ticket the way the system does, so the robots walk home on their graphs.
func close_all():
	for t in M.systems.bus.live():
		M.systems.bus.close(t, "done", M.systems.now)
	await frames(45)


## A fresh session as at landing; neutral = no reef evidence.
func restart(registered: bool, neutral: bool):
	for tg in PR.waits.keys():
		PR.stand_down(tg, false)
	await close_all()
	M.flags["ch8_registered"] = registered
	PR.entered.clear()
	PR.prep_log.clear()
	PR.exit_done = false
	PR.exit_started = false
	M.player.place(Vector3(0.0, 0.65, -189.0), 0.0)
	await frames(4)
	PR.start()
	if neutral:
		PR.PS = PR.core.new_session(null)
		PR.recommit()
	await frames(2)


func slip_of(tg: String) -> Dictionary:
	return PR.slips[PR.latest[tg]]


# ================================================================ landing
func t_landing():
	await frames(5)
	var ok: bool = PR.started and PR.PS != null and PR.PS.pending.size() == 5 and PR.slips.size() >= 5
	var r: Dictionary = PR.reef_summary()
	check("c1_session_at_landing_commits_five", ok, "started %s pending %s slips %d" % [PR.started, str(PR.PS.pending.keys() if PR.PS else []), PR.slips.size()])
	check("c1_reef_summary_from_crossing", int(r.short.n) > 0 and int(r.dark.n) > 0, str(r))
	print("  reef summary %s" % str(r))
	# a slip's lines are built from v2.slips
	var lines: Array = PR.slip_lines(slip_of("plant"))
	check("c1_slip_header_and_row", lines.size() >= 3 and lines[0] == M.S.v2.slips.header and lines[1].find(M.S.v2.slips.target.plant) >= 0, str(lines))


# ================================================================ (a) always by doors, registered
func t_doors_registered():
	await restart(true, false)
	waits_opened.clear()
	var errs := []
	var arranged_ok := false
	var arranged_note := ""
	var printed_ok := true
	for i in 3:
		var id: String = ["plant_door", "turbine_door", "compute_door"][i]
		var m0: int = PR.minute()
		var err: String = await walk_id(id)
		if err != "":
			errs.append(id + ": " + err)
		note_waits()
		# every slip written now was printed no later than the moment she entered
		var lg: Dictionary = PR.PS.log[PR.PS.log.size() - 1] if PR.PS.log.size() > 0 else {}
		for tg in PR.latest:
			if not PR.entered.has(tg) and lg.has("at") and int(slip_of(tg).at) > int(lg.at):
				printed_ok = false
		var _m := m0
	check("c1_a_walked_three_doors", errs.is_empty() and M.flags.get("ch8_entry_plant") == "door" and M.flags.get("ch8_entry_turbine") == "door"
		and M.flags.get("ch8_entry_compute") == "door", str(errs) + " flags %s %s %s" % [M.flags.get("ch8_entry_plant"), M.flags.get("ch8_entry_turbine"), M.flags.get("ch8_entry_compute")])
	# by the third target a wait ticket sits on the door route
	var wt = null
	await wait_s(4.0, func():
		for tg in PR.waits:
			var w: Dictionary = PR.waits[tg]
			if w.kind == "door" and w.t.assignee.size() > 0:
				return true
		return false)
	for tg in PR.waits:
		if PR.waits[tg].kind == "door" and PR.waits[tg].t.assignee.size() > 0:
			wt = PR.waits[tg]
			var s: Dictionary = slip_of(tg)
			var lines: Array = PR.slip_lines(s)
			var who: String = M.bots.who(str(wt.t.assignee[0]))
			arranged_note = "%s %s" % [tg, str(lines)]
			arranged_ok = lines.size() > 2 and lines[2].find(who) >= 0 and lines[2].find(M.systems.tid(wt.t)) >= 0
	check("c1_a_wait_ticket_on_door_route_by_third", wt != null, "waits %s log %s" % [str(PR.waits.keys()), str(PR.PS.log.map(func(x): return [x.target, x.kind, x.pred, x.conf, x.robot]))])
	check("c1_a_slip_arranged_names_robot", arranged_ok, arranged_note)
	check("c1_slip_time_not_after_entry", printed_ok and PR.PS.log.all(func(x): return x.committedAt != null and int(x.committedAt) <= int(x.at)))
	print("  (a) plant log: %s" % str(PR.PS.log.map(func(x): return [x.target, x.kind, x.pred, x.conf, x.robot, x.top])))
	# tear a slip at the compute hall's printer (it prints for the hall), the count goes up, the notebook lists it
	var n0 := int(M.flags.get("ch8_slips_taken", 0))
	var has: bool = PR.printer_slip("printer_compute") != null
	M.plant.use({"kind": "device", "id": "printer_compute"})
	await frames(2)
	var nb: Array = PR.notebook_blocks()
	check("c1_tear_counts_and_notebook", has and int(M.flags.get("ch8_slips_taken", 0)) == n0 + 1 and PR.printer_slip("printer_compute") == null
		and nb.size() >= 2 and str(nb[0][0]) == str(M.S.v2.slips.collected).replace("{n}", str(PR.torn.size())), "has %s count %s nb %s" % [has, str(M.flags.get("ch8_slips_taken")), str(nb)])
	M.hud.screen_hide()
	M.interact.screen_on = ""
	# the v7 printer never prints
	var v7: bool = PR.printer_slip("printer_pump") == null and not PR.paper.has("printer_pump")
	M.plant.use({"kind": "device", "id": "printer_pump"})
	await frames(2)
	check("c1_v7_printer_never_prints", v7 and M.runner.said.any(func(x): return x[2] == M.S.v2.slips.v7_printer.text) or M.runner.queue.any(func(e): return e.has("s") and e.s.size() > 1 and e.s[1] == M.S.v2.slips.v7_printer.text))
	if wt != null:
		await t_preempt(wt)
	M.runner.clear()


## A priority-2 fault pre-empts the waiting robot; afterwards it returns to its wait.
func t_preempt(w: Dictionary):
	var t: Dictionary = w.t
	var rid: String = str(t.assignee[0])
	var r = M.bots.bots[rid]
	await wait_s(60.0, func(): return r.job == t and r.phase == "work")
	var at_wait: bool = r.job == t and r.phase == "work"
	var near: Vector3 = Vector3(float(t.at[0]), r.floor_y, float(t.at[2]))
	var seg: Array = M.bots.nearest_on(M.bots.graph_of(r).segs, r.pos + Vector3(4.0, 0, 0))
	var q: Vector3 = seg[0]
	var p2: Dictionary = M.systems.open_ticket("auto", "test_p2", "inspect", "reading", 2, [q.x, r.floor_y, q.z], {"reserve": rid, "no_merge": true})
	var pre := await wait_s(3.0, func(): return r.job == p2)
	var back := await wait_s(90.0, func(): return not M.systems.bus.is_open(p2) and r.job == t and r.phase == "work" and Vector2(r.pos.x - near.x, r.pos.z - near.z).length() < 1.0)
	check("c1_p2_preempts_wait_and_robot_returns", at_wait and pre and back, "at_wait %s pre %s back %s job %s phase %s" % [at_wait, pre, back, str(r.job.id if r.job else null), r.phase])


# ================================================================ (d) the interface off: no preparation
func t_prepared_iface():
	PR.prep_log.clear()
	M.set_iface(false)
	M.systems.device_act("valve_tunnel_2")
	M.systems.device_act("valve_tunnel_2")
	var off: Array = PR.prepared_kinds("exit")
	M.set_iface(true)
	M.systems.device_act("valve_tunnel_2")
	M.systems.device_act("valve_tunnel_2")
	var on: Array = PR.prepared_kinds("exit")
	check("c1_d_interface_off_prepares_nothing", off.is_empty() and on == ["under"], "off %s on %s" % [str(off), str(on)])
	PR.prep_log.clear()
	await close_all()


# ================================================================ (b) door, over, under in turn
func t_alternating():
	await restart(false, true)
	waits_opened.clear()
	wait_base = M.systems.bus.next_id
	var errs := []
	var max_conf := 0.0
	for id in ["plant_door", "turbine_over", "compute_under"]:
		var err: String = await walk_id(id)
		if err != "":
			errs.append(id + ": " + err)
		note_waits()
		for tg in PR.PS.pending:
			var f: Dictionary = PR.PS.pending[tg]
			if f.conf != null:
				max_conf = maxf(max_conf, float(f.conf))
	var kinds: Array = PR.PS.log.map(func(x): return x.kind)
	check("c1_b_walked_door_over_under", errs.is_empty() and kinds == ["door", "over", "under"], str(errs) + " " + str(kinds))
	check("c1_b_no_wait_ticket_ever", waits_opened.is_empty() and max_conf < float(PR.core.P.T), "waits %s max conf %.2f" % [str(waits_opened), max_conf])
	print("  (b) plant log: %s" % str(PR.PS.log.map(func(x): return [x.target, x.kind, x.pred, x.conf, x.robot, x.top])))


# ================================================================ (c) a terminal ticket for the door route, then under
func t_clear_basis():
	await restart(false, true)
	# file a ticket at the visitor centre's terminal for an object on the turbine hall's door route (iface on)
	M.terminal.open("terminal_visitor")
	M.terminal.pick = {"object": M.terminal.obj("med"), "action": "inspect", "window": "now", "reason": "routine"}
	var t: Dictionary = M.terminal.submit()
	M.terminal.close()
	await frames(2)
	var filed: bool = not t.is_empty() and M.ticket_log.size() > 0 and str(M.ticket_log[M.ticket_log.size() - 1].object) == "med"
	var err: String = await walk_id("plant_door")
	var f = pending("turbine")
	var ok_pred: bool = f != null and f.pick == "door" and f.top == "clear" and bool(f.robot)
	check("c1_c_filed_and_predicted_by_log", filed and err == "" and ok_pred, "filed %s err '%s' f %s msg '%s'" % [filed, err, str([f.pick, f.conf, f.top, f.robot]) if f else "null", M.terminal.msg])
	var lines: Array = PR.slip_lines(slip_of("turbine"))
	var want: String = str(M.S.v2.slips.basis_prefix) + str(M.S.v2.slips.basis.clear)
	check("c1_c_slip_basis_is_log", lines.size() > 0 and lines[lines.size() - 1] == want, str(lines))
	# the robot goes to the door and waits there while she passes below
	var w = PR.waits.get("turbine")
	var robot_waits := false
	var rid := ""
	if w != null:
		await wait_s(60.0, func(): return w.t.assignee.size() > 0 and M.bots.bots[w.t.assignee[0]].phase == "work")
		if w.t.assignee.size() > 0:
			rid = str(w.t.assignee[0])
	var err2: String = await walk_id("turbine_under")
	if rid != "":
		robot_waits = w.t.closed >= 0.0 and float(w.t.get("closed_dist", 99.0)) < 1.5 and str(w.t.get("closed_phase", "")) == "work"
	var m: Dictionary = PR.PS.log[PR.PS.log.size() - 1]
	check("c1_c_robot_waits_at_door_she_goes_under", err2 == "" and m.target == "turbine" and m.kind == "under" and m.pred == "door" and robot_waits,
		"err '%s' last %s rid %s dist %s phase %s" % [err2, str([m.target, m.kind, m.pred]), rid, str(w.t.get("closed_dist") if w else null), str(w.t.get("closed_phase") if w else null)])
	M.runner.clear()


# ================================================================ exit: loft, pit, left, right
func forge_exit(kind: String, robot: bool, conf: float):
	var f: Dictionary = PR.core.commit(PR.PS, PR.ctx_for("exit"))
	f.pick = kind
	f.robot = robot
	f.conf = conf
	f.top = "same"
	f.basedOn = PR.PS.steps.size()


func reset_exit(kind: String, robot: bool, conf: float, door_side: String, door_robot: bool):
	M.runner.clear()
	M.runner.blocked = false
	M.finale.resolved = null
	M.finale.resolved_side = ""
	M.player.frozen = false
	M.game.state = "play"
	PR.exit_done = false
	PR.exit_started = false
	PR.entered.erase("exit")
	forge_exit(kind, robot, conf)
	var ex: Dictionary = C.commit_exit(M.reef.sess, PR.minute(), 0.0)
	ex.side = door_side
	ex.robot = door_robot
	ex.pred = door_side
	await frames(3)


func fork15() -> int:
	return M.reef.sess.log.filter(func(x): return int(x.fork) >= 15).size()


func queued_steps() -> Array:
	var out := []
	for e in M.runner.queue:
		if e.has("s"):
			out.append(e.s)
	return out


func t_exit():
	M.jump.go("exit")
	await frames(5)
	M.robots.grace = 999.0
	check("c1_exit_ways_open_in_exit_phase", M.phase == "exit" and not M.plant.openers.hatch_podium.locked and not M.plant.openers.door_loft.locked)
	var EM: Dictionary = M.S.v2.exit_more
	var then: Array = M.S.exit.then
	# 1. loft, a robot waits there: real walk up the ladder behind the screen and out by the loft door
	await reset_exit("over", true, 0.72, "L", true)
	var f0 := fork15()
	M.runner.blocked = true
	var shown: bool = PR.exit_bot.over.node.visible and not PR.exit_bot.under.node.visible
	M.player.place(Vector3(2.0, 0.65, -444.0), 0.0)
	await frames(4)
	var err: String = await run_steps([["go", 2.0, -448.0], ["ladder", "screen", "up"], ["go", 27.5, -449.1], ["go", 27.5, -381.6], ["open", "door_loft"],
		["go", 27.5, -378.4], ["go", 27.5, -372.0], ["go", 27.5, -364.0], ["go", 27.5, -359.4]])
	var lg: Dictionary = PR.leave_log[PR.leave_log.size() - 1] if PR.leave_log.size() > 0 else {}
	var want: Array = EM.caught + then
	check("c1_exit_loft_with_robot_caught", shown and lg.get("kind") == "over" and lg.get("waited") == true and lg.steps == want and fork15() == f0
		and M.flags.get("ch8_exit_kind") == "over", "err '%s' shown %s log %s fork15 %d->%d" % [err, shown, str([lg.get("kind"), lg.get("waited")]), f0, fork15()])
	var say := ""
	for e in M.runner.queue:
		if e.has("v") and e.v.has("plant_basis_say"):
			say = str(e.v.plant_basis_say)
	check("c1_exit_caught_quotes_plant_basis", say != "" and say == PR.text.say_line(M.S.v2.slips, PR.core.basis(PR.PS, PR.PS.log[PR.PS.log.size() - 1])), "say '%s'" % say)
	# 2. pit, written there below the threshold, no robot; a robot stood behind a door: real walk down the podium hatch
	await reset_exit("under", false, 0.41, "R", true)
	M.runner.blocked = true
	M.player.place(Vector3(13.6, 0.65, -410.0), 0.0)
	await frames(4)
	err = await run_steps([["go", 13.6, -415.6], ["ladder", "podium", "down"], ["go", 14.0, -416.2], ["go", 20.0, -420.25], ["go", 36.5, -420.25], ["go", 42.6, -420.25]])
	lg = PR.leave_log[PR.leave_log.size() - 1]
	want = EM.written_but_empty + EM.escaped_frame + then
	check("c1_exit_pit_no_robot_written_but_empty", lg.get("kind") == "under" and lg.get("waited") == false and lg.steps == want and fork15() == f0,
		"err '%s' log %s steps %d want %d" % [err, str([lg.get("kind"), lg.get("waited")]), lg.steps.size(), want.size()])
	# 3. loft, nothing written there, no robot anywhere (scripted step)
	await reset_exit("door", false, 0.3, "L", false)
	PR.on_zone("compute_roof", "hall_loft")
	lg = PR.leave_log[PR.leave_log.size() - 1]
	check("c1_exit_loft_unguarded", lg.steps == EM.escaped_frame_unguarded + then, str(lg.steps.size()))
	# 4. pit with a robot (scripted step)
	await reset_exit("under", true, 0.8, "L", false)
	PR.on_zone("tunnel", "hall_pit")
	lg = PR.leave_log[PR.leave_log.size() - 1]
	check("c1_exit_pit_with_robot_caught", lg.waited and lg.steps == EM.caught + then)
	# 5. left door, the care worker behind it (scripted: finale.resolve, the doors' own step)
	await reset_exit("door", true, 0.7, "L", true)
	var f1 := fork15()
	M.finale.resolve("L")
	var q := queued_steps()
	check("c1_exit_left_door_caught_existing_flow", q.size() > 0 and q[q.size() - 1] == then[then.size() - 1] and fork15() == f1 + 1
		and not q.has(EM.other_waiting[0]) and M.flags.get("ch8_exit_kind") == "door", "steps %d fork15 %d->%d" % [q.size(), f1, fork15()])
	# 6. right door, nobody behind it, but a second care worker waited outside the loft
	await reset_exit("over", true, 0.75, "L", true)
	var f2 := fork15()
	M.finale.resolve("R")
	q = queued_steps()
	var esc: Array = M.S.exit.escaped
	check("c1_exit_right_door_other_waiting", q.has(EM.other_waiting[0]) and q.has(esc[1]) and fork15() == f2 + 1, "steps %s" % str(q.map(func(s): return s[0])))
	M.runner.clear()
	M.runner.blocked = false


# ================================================================ interlude and result
func t_interlude_and_result():
	M.runner.clear()
	M.finale.interlude()
	await frames(3)
	var score = M.finale.score
	var st = score.get_meta("plant_staff") if score != null and score.has_meta("plant_staff") else null
	var ok := await wait_s(20.0, func(): return st != null and st.shown == st.entries.size() and str(score.phase) == "wait" and st.lines_added)
	var texts: Array = score.texts() if score != null else []
	var resolved: int = PR.PS.log.size()
	check("c1_interlude_plant_staff_one_pair_per_target", ok and st.entries.size() == resolved and resolved >= 3, "ok %s entries %d log %d" % [ok, st.entries.size() if st else -1, resolved])
	var want_lines: Array = PR.interlude_lines()
	check("c1_interlude_plant_lines", texts.has(want_lines[0]) and texts.has(want_lines[1]), str(texts))
	if score != null:
		score.finish()
	await frames(2)
	M.finale.write_result()
	var R = JSON.parse_string(FileAccess.get_file_as_string(M.finale.result_path))
	var ok2: bool = R is Dictionary and R.has("plant_log") and R.plant_log.size() == resolved and R.has("ch8_exit_kind") and R.has("ch8_roof_met") and R.has("counts")
	check("c1_result_has_plant_log", ok2, str(R.keys() if R is Dictionary else R))
	if ok2:
		print("  result plant_log[0] %s counts %s" % [str(R.plant_log[0]), str(R.counts)])
