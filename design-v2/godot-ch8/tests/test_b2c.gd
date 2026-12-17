extends "res://tests/test_v2.gd"
## 6B2 lane C (`-- --test --v2=b2c`): the guide's tour and the new crabs in the intake channel. A real game; the player
## is placed, the guide and the robots walk for real. Every check prints PASS / FAIL; the last line is `PASS V2 b2c` or
## `FAILED V2 b2c (n)`. Expected words are read from story.json (no text in this file).

var V: Dictionary
var crab_out := 0


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	V = M.S.v2
	M.runner.speed = 8.0
	mode = "b2c"
	await get_tree().process_frame
	M.start_game()
	await frames(3)
	M.jump.go("med")
	await frames(5)
	M.robots.grace = 1e9
	await t_offered()
	await t_lap()
	await t_leave()
	await t_crabs()
	check("b2c_crabs_stay_in_channel", M.crabs.outside == 0 and M.crabs.crabs.size() == int(M.Y.crabs.new_count), M.crabs.outside_note)
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


func said_from(n0: int) -> Array:
	return M.runner.said.slice(n0).map(func(e): return str(e[2]))


func npc_text(st: Array) -> String:
	return str(st[2]) if st[0] == "npc" else str(st[1])


func tour_index() -> int:
	for k in M.dialogue.menu_opts.size():
		if M.dialogue.menu_opts[k].id == V.escort.guide_option.id:
			return k
	return -1


## Talk to the guide, pick the tour option; returns [offered, lines said].
func ask_tour() -> Array:
	M.dialogue.abort()
	M.runner.clear()
	var g: Vector3 = M.anchor("guide_robot")
	M.player.place(Vector3(g.x - 0.3, float(M.L.meta.ground_y), g.z + 2.0), 0.0)
	await frames(3)
	var n0: int = M.runner.said.size()
	M.dialogue.start("guide")
	await wait_s(30.0, func(): return M.dialogue.menu_open and M.dialogue.node_id == "hub")
	var k := tour_index()
	if k >= 0:
		M.dialogue.pick(k)
	await wait_s(30.0, func(): return M.dialogue.menu_open or not M.dialogue.busy())
	var lines := said_from(n0)
	if M.dialogue.busy():
		M.dialogue.abort()
	await wait_s(10.0, func(): return not M.runner.busy())
	return [k >= 0, lines]


# ================================================================ refused / offered
func t_offered():
	M.set_flag("ch8_registered", false)
	var t0: int = M.systems.bus.tickets.size()
	var a: Array = await ask_tour()
	var escorts: Array = M.systems.bus.tickets.slice(t0).filter(func(t): return t.action == "escort")
	check("b2c_tour_refused_unregistered", a[0] and a[1].has(npc_text(V.escort.need_register[0])) and escorts.is_empty() and M.escort.phase == "",
		"offered %s said %s escort tickets %d" % [a[0], a[1], escorts.size()])
	M.set_flag("ch8_registered", true)
	var b: Array = await ask_tour()
	var tk = M.escort.ticket
	check("b2c_tour_offered_registered", b[0] and b[1].has(npc_text(V.escort.accept[0])) and tk != null and tk.action == "escort"
		and M.systems.bus.is_open(tk), "offered %s said %s ticket %s" % [b[0], b[1], str(tk)])


# ================================================================ a full lap beside the guide
func behind_guide() -> Vector3:
	var E = M.escort
	var g: Vector3 = M.robots.guide.global_position
	var back: Vector3 = E.line[maxi(0, E.i - 1)]
	var dir := Vector3(back.x - g.x, 0, back.z - g.z)
	var q := g + (dir.normalized() * minf(2.0, dir.length()) if dir.length() > 0.05 else Vector3(0, 0, 1.5))
	return Vector3(q.x, float(M.L.meta.ground_y), q.z)


func player_tickets_since(n0: int) -> Array:
	return M.systems.bus.tickets.slice(n0).filter(func(t): return t.about == "player" and t.action != "escort")


func t_lap():
	var E = M.escort
	M.robots.grace = 0.0
	var ok_start := await wait_s(20.0, func(): return E.phase == "walk")
	var g0: Vector3 = M.robots.guide.global_position
	var r0: int = M.systems.returns
	var n0: int = M.systems.bus.tickets.size()
	var w := {"far": 0.0, "engage": "", "read": false, "read_cov": false, "vt": null, "vt_wait": true, "vt_seen_open": false, "place_t": 0.0}
	M.interact.counted["water"] = true
	M.interact.done.water = false
	var done := await wait_s(600.0, func():
		w.place_t -= 1.0 / 60.0
		if w.place_t <= 0.0 and not w.read:
			w.place_t = 0.25
			M.player.place(behind_guide(), M.player.body.rotation.y)
		if E.touring():
			w.far = maxf(w.far, E.hd(M.player.body.position, M.robots.guide.global_position))
		for id in M.bots.bots:
			var r = M.bots.bots[id]
			if r.state in ["engage", "escort", "suspicious"]:
				w.engage = "%s %s" % [id, r.state]
		if w.vt != null and E.touring():
			w.vt_wait = w.vt_wait and w.vt.assignee.is_empty() and M.signs.g_job == null
			w.vt_seen_open = w.vt_seen_open or M.systems.bus.is_open(w.vt)
		# the verify ticket is opened at the apron stop (late enough that its window has not closed when the tour ends)
		if w.vt == null and E.stops_said.has("tour_apron"):
			var s: Dictionary = M.signs.slots.sign_slot_3
			M.signs.write("sign_slot_3", "closed")
			var VT: Dictionary = M.Y.signs.verify_ticket
			w.vt = M.systems.open_ticket("auto", "sign_slot_3", VT.action, "sign", int(VT.priority), [s.pos.x, s.pos.y, s.pos.z], {"device": "sign_slot_3", "zone": s.zone})
		return E.laps >= 1 and E.phase == "")
	# the reading at the yard stop is taken in its own pass below (an await cannot run inside the lap's condition)
	var stops_ok: bool = E.stops_said == ["tour_yard", "tour_window", "tour_apron", "tour_end"]
	var back: Vector3 = M.robots.guide.global_position
	var post: Vector3 = M.anchor("guide_robot")
	check("b2c_tour_full_lap", ok_start and done and stops_ok and E.walked > 200.0 and E.hd(back, post) < 0.2 and not M.systems.bus.is_open(E.ticket),
		"start %s done %s stops %s walked %.0f m back %.2f m from post" % [ok_start, done, E.stops_said, E.walked, E.hd(back, post)])
	var pt: Array = player_tickets_since(n0)
	check("b2c_tour_no_engage_report_return", M.systems.returns == r0 and w.engage == "" and pt.is_empty() and w.far <= float(M.Y.escort.near_m) and E.offenses == 0
		and M.game.state == "play", "returns %d engage '%s' tickets about her %s farthest %.1f m offenses %d" % [M.systems.returns - r0, w.engage,
		pt.map(func(t): return "%s/%s" % [t.object, t.action]), w.far, E.offenses])
	# verify: queued all through the tour, taken by the guide once it ended
	var vt = w.vt
	var took := await wait_s(30.0, func(): return vt != null and (M.signs.g_job == vt or not vt.assignee.is_empty()))
	var verdict := await wait_s(150.0, func(): return vt != null and not M.systems.bus.is_open(vt))
	check("b2c_verify_waits_for_tour", vt != null and w.vt_wait and w.vt_seen_open and took and verdict and vt.state == "done"
		and M.signs.slots.sign_slot_3.text == "", "ticket %s waited %s taken after %s closed %s state %s sign '%s'" % [vt != null, w.vt_wait, took, verdict,
		vt.state if vt != null else "", M.signs.slots.sign_slot_3.text])
	await wait_s(120.0, func(): return M.signs.g_phase == "" and M.signs.g_job == null)
	await t_read_on_tour()
	M.robots.grace = 1e9


## A second tour: at the yard stop she reads the product-water meter with the guide beside her.
func t_read_on_tour():
	var E = M.escort
	E.request()
	await wait_s(20.0, func(): return E.phase == "walk")
	var ok_stop := await wait_s(120.0, func():
		M.player.place(behind_guide(), 0.0)
		return E.phase == "talk" and E.stops_said.back() == "tour_yard")
	M.interact.counted["water"] = true
	M.interact.done.water = false
	if not M.game.iface:
		await tap(KEY_Q)
	await stand_at_read("water", 1.2)
	var near_ok: bool = E.covered()
	var d0: float = E.hd(M.player.body.position, M.robots.guide.global_position)
	await hold(KEY_E, float(M.S.reads.water.hold) + 0.4)
	var near_after: bool = E.covered()
	await until(func(): return not M.runner.busy(), 30.0)
	check("b2c_water_reads_on_tour", ok_stop and near_ok and near_after and M.interact.done.water and M.interact.logged.has("water") and not M.systems.disturbed(),
		"stop %s with guide %s (%.1f m) after %s done %s" % [ok_stop, near_ok, d0, near_after, M.interact.done.water])
	M.game.brain = 0.0
	E.end_tour()
	await wait_s(200.0, func(): return E.phase == "")


# ================================================================ leaving the line twice
func t_leave():
	var E = M.escort
	var L = M.lead
	M.systems.return_cool = 0.0
	M.robots.grace = 0.0
	M.player.place(behind_guide(), 0.0)
	E.request()
	await wait_s(20.0, func(): return E.phase == "walk")
	var n0: int = M.runner.said.size()
	# beside her own visitor sign, off the line: still on the tour
	M.signs.write("sign_slot_3", "visitor")
	var s3: Vector3 = M.signs.slots.sign_slot_3.pos
	var off1 := Vector3(s3.x + 4.0, float(M.L.meta.ground_y), s3.z + 2.3)
	M.player.place(off1, 0.0)
	await wait_s(float(M.Y.escort.off_grace_s) + 1.5)
	var sign_ok: bool = E.offenses == 0 and M.signs.visitor_ok(M.player.body.position) and E.line_dist(M.player.body.position) > float(M.Y.escort.line_m)
	M.signs.erase("sign_slot_3")
	M.player.place(off1, 0.0)
	await wait_s(float(M.Y.escort.off_grace_s) + 1.5)
	var first_ok: bool = E.offenses == 1 and E.touring() and said_from(n0).has(npc_text(V.escort.off_line_1[0]))
	check("b2c_visitor_sign_extends_line", sign_ok and first_ok, "sign kept her on %s, then off once %s (offenses %d)" % [sign_ok, first_ok, E.offenses])
	# back beside the guide, then off again: the walked return
	M.player.place(behind_guide(), 0.0)
	await wait_s(1.5)
	var r0: int = M.systems.returns
	var w0: int = L.done_walks
	var c0: float = M.clock_minutes()
	var off2 := Vector3(15.25, float(M.L.meta.ground_y), -252.0)
	M.player.place(off2, 0.0)
	await wait_s(float(M.Y.escort.off_grace_s) + 1.5)
	var second: bool = E.offenses == 2 and not E.touring() and said_from(n0).has(npc_text(V.escort.off_line_2[0]))
	var walked_back: bool = L.active()
	await wait_s(150.0, func(): return L.done_walks > w0 and not L.active())
	var zz: String = M.world_zone(M.player.body.position, true)
	check("b2c_leave_twice_walked_return", second and walked_back and L.done_walks == w0 + 1 and M.systems.returns == r0 + 1 and zz == "visitor"
		and M.clock_minutes() - c0 >= 4.0 and not M.systems.bus.is_open(E.ticket),
		"second %s walked %s walks %d returns %d at %s clock +%.2f" % [second, walked_back, L.done_walks - w0, M.systems.returns - r0, zz, M.clock_minutes() - c0])
	await wait_s(200.0, func(): return E.phase == "")
	M.set_flag("ch8_registered", false)
	M.robots.grace = 1e9


# ================================================================ the crabs
func t_crabs():
	var K = M.crabs
	M.robots.grace = 0.0
	M.systems.clear_tickets()
	var c0: Dictionary = K.crabs[0]
	await wait_s(3.0)
	var n0: int = M.runner.said.size()
	var rep0: int = K.reports
	# she wades in the channel beside the first crab
	var cp: Vector3 = c0.node.position
	M.player.place(Vector3(-13.4, float(M.L.v2.crabs.channel.floor), cp.z), 0.0)
	await frames(3)
	await wait_s(10.0, func(): return K.reports > rep0)
	var t = K.report
	var R: Dictionary = M.Y.crabs.report
	await wait_s(30.0, func(): return said_from(n0).has(str(V.crabs.new_report[0][1])))
	var said := said_from(n0)
	check("b2c_crab_reports_in_water", K.reports == rep0 + 1 and t != null and t.action == R.action and int(t.priority) == int(R.priority)
		and said.has(str(V.crabs.new_first[0][1])) and said.has(str(V.crabs.new_report[0][1])),
		"reports %d ticket %s said %s" % [K.reports - rep0, str(t), said])
	M.player.place(M.anchor("pump_safe"), 0.0)
	var top: Vector3 = M.anchor(R.at)
	var arrived := await wait_s(120.0, func(): return t != null and not t.arrived.is_empty())
	var who: String = t.arrived[0] if arrived else ""
	var cw = M.bots.bots.get(who)
	var d: float = M.bots.hd(cw.pos, top) if cw != null else INF
	check("b2c_crab_care_at_ladder_top", arrived and cw != null and cw.kind == "care" and d < 3.0, "arrived %s by %s %.1f m from the ladder top" % [arrived, who, d])
	# the gate closed: the water goes, the crabs go down into the sump and see nothing
	M.systems.set_gate("intake", true)
	var low := await wait_s(60.0, func(): return K.level() < float(M.Y.crabs.retreat_below_level_m))
	var hidden := await wait_s(60.0, func(): return K.crabs.all(func(c): return c.state == "sump"))
	var rep1: int = K.reports
	var s1: int = K.sightings
	for c in K.crabs:
		M.player.place(Vector3(-13.4, float(M.L.v2.crabs.channel.floor), c.node.position.z + 0.8), 0.0)
		await wait_s(3.0)
	check("b2c_crabs_blind_when_drained", low and hidden and K.reports == rep1 and K.sightings == s1, "low %s in sump %s reports %d sightings %d" % [low, hidden,
		K.reports - rep1, K.sightings - s1])
	M.player.place(M.anchor("pump_safe"), 0.0)
	M.systems.set_gate("intake", false)
	var back := await wait_s(120.0, func(): return K.crabs.all(func(c): return c.state == "patrol"))
	check("b2c_crabs_back_on_walls", back, str(K.crabs.map(func(c): return c.state)))
	M.systems.clear_tickets()
