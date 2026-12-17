extends "res://tests/test_v2.gd"
## 6B2 lane A (`-- --test --v2=b2a`): the ticket terminal and the marker signs, in a real game.
## She is placed by the test; she presses the real keys (E at the terminal and the plates, W/S/E/Q in the screens,
## Q for the interface). Robots walk for real. One direct call: the turbine quadruped is moved to its line C
## (bots.set_line, what a patrol_line ticket does on completion) so that it passes the plate by the turbine door.


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 8.0
	mode = "b2a"
	await get_tree().process_frame
	M.start_game()
	await frames(3)
	M.jump.go("turbine")
	await frames(5)
	M.robots.grace = 1e9
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for sc in ["off", "detour", "terminal", "kept", "crab"]:
		if only != "" and not (sc in only.split(",")):
			continue
		var t0: float = M.systems.now
		await call("b2a_" + sc)
		print("  [%s] %.0f s, open tickets %d" % [sc, M.systems.now - t0, M.systems.bus.live().size()])
		if M.game.state != "play":
			M.game.state = "play"
			M.hud.hide_card()
	check("b2a_robots_on_their_graphs", M.bots.off_graph == 0, "%d frames, last %s" % [M.bots.off_graph, M.bots.off_note])
	print("PASS V2 b2a" if fails == 0 else "FAILED V2 b2a (%d)" % fails)
	M.quit_clean(0 if fails == 0 else 1)


func TM() -> Dictionary:
	return M.S.v2.terminal


## Stand where she can pick a device and press E once. True if the pick was that device.
func press_at(id: String) -> bool:
	await wait_s(1.0)
	var a: Vector3 = M.anchor("dev_" + id)
	var yaw := float(M.plant.devices[id].yaw)
	var front: Vector3 = Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.0)
	for off in [front, front * 1.4, Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, 1.0), Vector3(0, 0, -1.0)]:
		M.player.place(Vector3(a.x + off.x, a.y - 1.2, a.z + off.z), 0.0)
		await frames(20)
		M.player.face(a)
		await frames(2)
		var t = M.interact.pick()
		if t != null and t.kind == "device" and t.id == id:
			await tap(KEY_E)
			await frames(3)
			return true
	print("  could not pick ", id, " from ", M.player.body.position)
	return false


func pick_option(match_fn: Callable) -> bool:
	var opts: Array = M.terminal.options()
	for i in opts.size():
		if match_fn.call(opts[i]):
			for k in i:
				await tap(KEY_S)
			await tap(KEY_E)
			return true
	print("  no such option among ", opts.size())
	return false


## In the composer: object, action, window. Leaves it on the reason step.
func compose_to_reason(obj: String, action: String, window: String) -> bool:
	if M.terminal.step != 0:
		return false
	var ok: bool = await pick_option(func(o): return o.id == obj)
	ok = ok and await pick_option(func(a): return a == action)
	ok = ok and await pick_option(func(w): return w == window)
	return ok and M.terminal.step == 3


func reason_ok(id: String):
	for r in M.terminal.options():
		if r.id == id:
			return r.ok
	return null


## Reason, then submit. Returns the new player ticket or null.
func submit_reason(id: String):
	var n0: int = M.terminal.mine().size()
	if not await pick_option(func(r): return r.id == id):
		return null
	await tap(KEY_E)
	await frames(2)
	var my: Array = M.terminal.mine()
	return my[my.size() - 1] if my.size() > n0 else null


func write_sign(id: String, text: String) -> bool:
	if not await press_at(id):
		return false
	if M.signs.choosing != id:
		print("  chooser did not open on ", id)
		return false
	var texts: Array = M.signs.slots[id].texts
	for k in texts.find(text):
		await tap(KEY_S)
	await tap(KEY_E)
	await frames(2)
	return M.signs.slots[id].text == text


# ================================================================ scenarios
func b2a_off():
	await tap(KEY_Q)
	var off: bool = not M.game.iface
	var picked: bool = await press_at("terminal_turbine")
	var refused: bool = not M.terminal.on and not M.terminal.panel.visible
	await tap(KEY_Q)
	# the marker works with the interface off
	await tap(KEY_Q)
	var wrote: bool = await write_sign("sign_slot_3", "visitor")
	await tap(KEY_Q)
	M.signs.erase("sign_slot_3")
	check("b2a_terminal_refuses_interface_off", off and picked and refused and M.game.iface, "off %s picked %s refused %s" % [off, picked, refused])
	check("b2a_marker_works_interface_off", wrote)


func b2a_detour():
	var dog = M.bots.bots.dog_turbine
	await wait_s(150.0, func(): return dog.job == null)
	var ok: bool = await write_sign("sign_slot_3", "detour")
	M.player.place(M.anchor("pump_safe"), 0.0)
	M.bots.set_line(dog, "turbine_c")
	var s: Dictionary = M.signs.slots.sign_slot_3
	var max_x := -INF
	var t0: float = M.systems.now
	var vt = null
	while M.systems.now - t0 < 240.0 and vt == null:
		await get_tree().physics_frame
		if dog.job == null and dog.pos.z > -290.5:
			max_x = maxf(max_x, dog.pos.x)
		vt = ticket_for("sign_slot_3", "verify_sign")
	var obeys: Array = M.signs.log_obey.filter(func(e): return e.rid == "dog_turbine" and e.slot == "sign_slot_3")
	check("b2a_detour_turns_quadruped", ok and obeys.size() >= 2 and max_x < s.pos.x + 0.5,
		"wrote %s obeys %d max x on the stretch %.2f (sign at %.1f)" % [ok, obeys.size(), max_x, s.pos.x])
	check("b2a_second_obedience_opens_verify", vt != null and obeys.size() >= int(M.Y.signs.verify_after_detours), "verify %s" % str(vt))
	var arrived := false
	await wait_s(200.0, func(): return vt != null and not M.systems.bus.is_open(vt))
	if vt != null:
		arrived = vt.arrived.has("guide")
	var v: Array = M.signs.verdicts.filter(func(e): return e.slot == "sign_slot_3")
	check("b2a_guide_walks_and_wipes_unmatched", vt != null and arrived and v.size() > 0 and not v[v.size() - 1].kept and s.text == "",
		"arrived %s verdicts %s text '%s'" % [arrived, str(v), s.text])
	times["detour_to_wipe"] = snappedf(M.systems.now - t0, 0.1)


func b2a_terminal():
	# the leak reason is unavailable until a valve really leaks there
	var o1: bool = await press_at("terminal_turbine")
	var opened: bool = M.terminal.on
	var c1: bool = await compose_to_reason("valve_turbine_1", "inspect", "now")
	var before = reason_ok("leak")
	var shown: bool = M.terminal.lines().any(func(l): return l.find(M.S.v2.tickets.reason.leak.need) >= 0 and l.find(TM().greyed.strip_edges()) >= 0)
	await tap(KEY_Q)
	var opened_valve: bool = await operate("valve_turbine_1")
	await wait_s(1.0)
	var o2: bool = await press_at("terminal_turbine")
	var c2: bool = await compose_to_reason("valve_turbine_1", "inspect", "now")
	var after = reason_ok("leak")
	check("b2a_reason_needs_its_fact", o1 and opened and c1 and c2 and o2 and opened_valve and before == false and shown and after == true,
		"open %s/%s compose %s/%s valve %s leak before %s shown %s after %s" % [o1, opened, c1, c2, opened_valve, before, shown, after])
	# the preview names the robot that then takes it
	var pv: Dictionary = M.terminal.preview(M.terminal.pick.object, "inspect", "now", "leak")
	var pv_head: String = TM().preview.split("{who}")[0] + M.S.v2.tickets.who.get(pv.who, "?")
	var pv_line: bool = M.terminal.lines().any(func(l): return l.begins_with(pv_head))
	var t = await submit_reason("leak")
	var stamped: bool = t != null and M.terminal.msg == TM().submitted.replace("{id}", M.systems.tid(t))
	await wait_s(3.0, func(): return t != null and t.assignee.size() > 0)
	var who: String = str(t.assignee[0]) if t != null and t.assignee.size() > 0 else ""
	check("b2a_preview_names_the_taker", t != null and pv.who != "" and pv_line and who == pv.who and stamped,
		"preview %s line %s taker '%s' stamped %s" % [str(pv), pv_line, who, stamped])
	var lg: Array = M.ticket_log
	check("b2a_submission_logged", lg.size() > 0 and lg[lg.size() - 1].object == "valve_turbine_1" and lg[lg.size() - 1].action == "inspect" and lg[lg.size() - 1].reason == "leak",
		str(lg))
	# fill to three open ones (routine, six minutes out), then the fourth is refused
	var targets := [["med", "inspect"], ["turbine_b", "patrol_line"], ["visitor", "inspect"]]
	var k := 0
	while M.terminal.my_open() < int(M.Y.tickets.player_open_max) and k < targets.size():
		await compose_to_reason(targets[k][0], targets[k][1], "in6")
		await submit_reason("routine")
		k += 1
	var n_open: int = M.terminal.my_open()
	var n_all: int = M.systems.bus.tickets.size()
	await compose_to_reason("turbine_a", "patrol_line", "in6")
	var fourth = await submit_reason("routine")
	check("b2a_fourth_open_ticket_refused", n_open == int(M.Y.tickets.player_open_max) and fourth == null and M.terminal.msg == TM().full and M.systems.bus.tickets.size() == n_all,
		"open %d fourth %s msg '%s'" % [n_open, str(fourth), M.terminal.msg])
	# the tabs
	await tap(KEY_D)
	var mine_rows: Array = M.terminal.lines().filter(func(l): return l.find(M.S.v2.tickets.stamp) >= 0)
	await tap(KEY_A)
	await tap(KEY_A)
	var q_rows: int = M.terminal.lines().size()
	await tap(KEY_Q)
	check("b2a_terminal_tabs", mine_rows.size() >= int(M.Y.tickets.player_open_max) and q_rows > 3 and not M.terminal.on and not M.player.frozen,
		"mine %d queue lines %d" % [mine_rows.size(), q_rows])
	await operate("valve_turbine_1")


func b2a_kept():
	var s: Dictionary = M.signs.slots.sign_slot_3
	var dog = M.bots.bots.dog_turbine
	var has_match: bool = M.terminal.mine().any(func(t): return t.object == "med" and t.action == "inspect" and t.reason == "routine")
	await wait_s(200.0, func(): return dog.job == null and M.signs.g_job == null and M.signs.g_phase == "")
	if dog.get_meta("line") != "turbine_c":
		M.bots.set_line(dog, "turbine_c")
	var ok: bool = await write_sign("sign_slot_3", "closed")
	M.player.place(M.anchor("pump_safe"), 0.0)
	var n0: int = M.signs.verdicts.size()
	await wait_s(420.0, func(): return M.signs.verdicts.size() > n0)
	var v: Array = M.signs.verdicts.slice(n0)
	check("b2a_sign_kept_with_matching_ticket", ok and has_match and v.size() > 0 and v[0].kept and s.text == "closed" and s.kept,
		"wrote %s match %s verdicts %s text '%s'" % [ok, has_match, str(v), s.text])
	# she wipes her own (hold E)
	var picked: bool = await press_at("sign_slot_3")
	await frames(30)
	press(KEY_E, true)
	await wait_s(float(M.Y.signs.erase_hold_s) + 1.0, func(): return s.text == "")
	press(KEY_E, false)
	await frames(2)
	check("b2a_she_wipes_her_own", picked and s.text == "", "picked %s text '%s'" % [picked, s.text])


func b2a_crab():
	var ok: bool = await write_sign("sign_slot_2", "gate_open")
	var G: Dictionary = M.systems.gates.intake
	var closed: bool = await operate("gate_intake")
	var t0: float = M.systems.now
	var n_t: int = M.systems.bus.tickets.size()
	var n_b: int = M.systems.board_rows.size()
	await wait_s(float(M.Y.signs.v7_crab_gate_s) + 20.0, func(): return not G.closed)
	var el: float = M.systems.now - t0
	await frames(40)
	check("b2a_v7_crab_reopens_gate_silently", ok and closed and not G.closed and absf(el - float(M.Y.signs.v7_crab_gate_s)) < 1.5 and M.signs.crab_trips == 1
		and M.systems.bus.tickets.size() == n_t and M.systems.board_rows.size() == n_b,
		"wrote %s closed %s open %s after %.1f s trips %d tickets %d->%d board %d->%d" % [ok, closed, not G.closed, el, M.signs.crab_trips, n_t,
			M.systems.bus.tickets.size(), n_b, M.systems.board_rows.size()])
	times["crab_gate"] = snappedf(el, 0.1)
	print("  times: ", times)
