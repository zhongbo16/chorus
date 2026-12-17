extends "res://tests/test_v2.gd"
## 北岸 2.0 step C, lane F (`-- --test --v2=c2`): Cheng Yao on the roof, the copies remember, and four repairs (the
## walked return, the steam white-out, self-lit things on the lighting sections, the bottom bar). A real game; the
## player is placed, robots walk for real. Every check prints PASS / FAIL; the last line is `PASS V2 c2` or
## `FAILED V2 c2 (n)`. Expected words are read from story.json (no text in this file).

const FRAME := 1.0 / 60.0
var V: Dictionary


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	V = M.S.v2
	M.runner.speed = 8.0
	mode = "c2"
	await get_tree().process_frame
	M.start_game()
	await frames(3)
	M.jump.go("med")
	await frames(5)
	M.robots.grace = 1e9
	await t_hud()
	await t_glow()
	await t_roof()
	t_schedule()
	await t_lead()
	await t_lead_blocked()
	await t_hall_extras()
	await t_copies()
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


func said_texts(from: int) -> Array:
	return M.runner.said.slice(from).map(func(e): return str(e[2]))


func filled(st: Array) -> String:
	return M.runner.fill(str(st[2]) if st[0] == "npc" else str(st[1]), M.dialogue_vars("", ""))


func wait_menu(sec := 30.0) -> bool:
	await wait_s(sec, func(): return M.dialogue.menu_open or not M.dialogue.busy())
	return M.dialogue.menu_open


# ================================================================ the bottom bar
func text_rect(l: Label) -> Rect2:
	var font: Font = l.get_theme_font("font")
	var fs: int = l.get_theme_font_size("font_size")
	var w: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := l.get_global_rect()
	var x0 := r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x0 = r.position.x + (r.size.x - w) * 0.5
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x0 = r.end.x - w
	var xf: Transform2D = l.get_viewport().get_final_transform()
	return xf * Rect2(x0, r.position.y, w, r.size.y)


func t_hud():
	var H = M.hud
	H.banner(M.S.ui.free_tag)
	var long_rate: String = M.finale.predict_text()
	H.predict(long_rate + long_rate)       # twice as long as a real readout: still clear of the banner
	var notes := []
	var ok := true
	for sz in [Vector2i(1440, 810), Vector2i(1280, 720)]:
		get_window().size = sz
		await frames(3)
		var a := text_rect(H.banner_l)
		var b := text_rect(H.predict_l)
		var hit := a.intersects(b)
		ok = ok and not hit and a.size.x > 10.0 and b.size.x > 10.0
		notes.append("%s banner %s predict %s" % [sz, a, b])
	check("c2_hud_hints_apart", ok, " | ".join(notes))
	H.banner("")
	H.predict("")
	get_window().size = Vector2i(1440, 810)


# ================================================================ light: white-out and self-lit things
func t_glow():
	var G = M.glow
	var vid := ""
	for id in M.systems.valves:
		vid = id
		break
	var v: Dictionary = M.systems.valves[vid]
	var far: Vector3 = v.center + Vector3(40, 0, 0)
	var zero_before: float = G.whiteout_at(v.center)
	M.systems.set_valve(vid, true)
	await wait_s(float(M.Y.steam.cloud_grow_s) + 0.5)
	var cl: Array = M.systems.clouds()
	var core: Vector3 = cl[0][0]
	var r := float(cl[0][1])
	var w_core: float = G.whiteout_at(core)
	var w_mid: float = G.whiteout_at(core + Vector3(r * 0.6, 0, 0))
	var w_out: float = G.whiteout_at(far)
	var w_edge: float = G.whiteout_at(core + Vector3(r + 0.05, 0, 0))
	# her camera in the cloud: the full-screen white follows the same value
	M.player.place(core + Vector3(r * 0.6, -1.6, 0), 0.0)
	await frames(4)
	var cam_w: float = G.whiteout_at(M.player.camera.global_position)
	var shown: float = G.white.color.a
	check("c2_whiteout_depth", zero_before == 0.0 and w_out == 0.0 and w_edge == 0.0 and absf(w_core - 1.0) < 1e-6 and w_mid > 0.1 and w_mid < 0.9
		and G.white.visible and absf(shown - cam_w) < 0.05 and cam_w > 0.1,
		"before %.2f out %.2f edge %.2f core %.2f mid %.2f cam %.2f shown %.2f" % [zero_before, w_out, w_edge, w_core, w_mid, cam_w, shown])
	M.systems.set_valve(vid, false)
	await place_safe()
	await frames(3)
	check("c2_whiteout_gone_outside", G.white_a == 0.0 and not G.white.visible, "a %.2f" % G.white_a)
	# self-lit things in the turbine section
	var sec := "breaker_light_turbine"
	var before: Array = G.scan(sec)
	M.systems.set_section(sec, false)
	await frames(2)
	var after: Array = G.scan(sec)
	var em_on := 0
	for n in M.systems.sections[sec].emerg:
		if n.visible:
			em_on += 1
	var rack_ok: bool = M.world.hall_lights == null or M.world.hall_lights.visible
	var names := after.slice(0, 6).map(func(g): return "%s@%s" % [g.name, G.zone_of(g)])
	check("c2_selflit_dark_with_section", before.size() > 0 and after.is_empty() and em_on > 0 and rack_ok,
		"lit before %d, still lit %d %s, emergency on %d" % [before.size(), after.size(), names, em_on])
	M.systems.set_section(sec, true)
	await frames(2)
	check("c2_selflit_back_with_section", G.scan(sec).size() == before.size(), "%d of %d" % [G.scan(sec).size(), before.size()])


# ================================================================ Cheng on the roof
func roof_spot() -> Vector3:
	var f: Vector3 = M.anchor("cheng_roof_floor")
	var s: Vector3 = M.anchor("cheng_roof_stair")
	return f + (s - f).normalized() * 2.2


func t_roof():
	var R = M.roof
	var ch: Node3D = M.robots.cheng
	var at_roof: bool = ch.global_position.distance_to(M.anchor("cheng_roof_floor")) < 0.2
	M.player.place(roof_spot(), 0.0)
	M.player.face(M.anchor("cheng_roof"))
	await frames(10)
	var t = M.interact.pick()
	var offered: bool = t != null and t.kind == "talk" and t.id == "cheng_roof"
	check("c2_roof_offered_before_hall", at_roof and offered and R.offered("cheng_roof") and M.world.zone == "hall_roof",
		"cheng at roof %s, pick %s, zone %s" % [at_roof, str(t), M.world.zone])
	# talk for real: E
	var n0: int = M.runner.said.size()
	var pre0: int = M.dialogue.pre_n
	await tap(KEY_E)
	var pre_seen := false
	var picks := {"r1": 2, "r2": 2}
	var nodes := []
	while await wait_menu(20.0):
		nodes.append(M.dialogue.node_id)
		await wait_s(1.5)                                  # longer than any pre-answer delay
		pre_seen = pre_seen or M.dialogue.pre_on or M.dialogue.pre_n != pre0
		M.dialogue.pick(int(picks.get(M.dialogue.node_id, 0)))
		await frames(2)
	# he walks to the ladder and goes down; then he is at the podium
	var walked := []
	var p0: Vector3 = ch.global_position
	await wait_s(60.0, func():
		if R.state == "walk":
			walked.append(ch.global_position)
		return R.state == "podium")
	var said: Array = said_texts(n0)
	var D: Dictionary = V.dialogues.cheng_roof
	var leave_ok: bool = said.has(filled(D.nodes.leave.say[0])) and said.has(filled(D.nodes.r2.options[2].reply[0]))
	check("c2_roof_conversation", nodes == ["r1", "r2"] and leave_ok and M.flags.get("ch8_roof_met", false) == true
		and M.flags.get("ch8_cheng_measured", false) == true and M.codex.has("v2_cheng_roof"),
		"menus %s leave %s met %s codex %s" % [nodes, leave_ok, M.flags.get("ch8_roof_met"), M.codex.has("v2_cheng_roof")])
	check("c2_roof_no_pre_answer", not pre_seen and M.dialogue.pre_n == pre0, "pre_n %d -> %d" % [pre0, M.dialogue.pre_n])
	var path_ok: bool = walked.size() > 30 and walked[walked.size() - 1].distance_to(M.anchor("cheng_roof_stair")) < 0.6
	var pod: Vector3 = M.robots.cheng.global_position
	check("c2_roof_walks_to_stair_then_podium", R.state == "podium" and path_ok and pod.distance_to(M.anchor("cheng_podium")) < 1.0 and p0 != pod,
		"state %s walk frames %d at %s" % [R.state, walked.size(), pod])
	M.player.face(M.anchor("cheng_roof"))
	await frames(3)
	var t2 = M.interact.pick()
	check("c2_roof_not_again", not (t2 != null and t2.kind == "talk" and t2.id == "cheng_roof"), str(t2))
	# a second night, as it were: he is up there again, but she has been in the hall first -> not offered, he is below
	M.dialogue.done_once.erase("cheng_roof")
	R.state = "roof"
	M.robots.cheng.global_position = M.anchor("cheng_roof_floor")
	M.jump.go("hall")
	await frames(10)
	var in_hall: bool = M.plant.entered.has("hall")
	M.player.place(roof_spot(), 0.0)
	M.player.face(M.anchor("cheng_roof"))
	await frames(10)
	var t3 = M.interact.pick()
	check("c2_roof_not_offered_after_hall", in_hall and not R.offered("cheng_roof") and R.state == "podium"
		and not (t3 != null and t3.kind == "talk" and t3.id == "cheng_roof"), "in hall %s state %s pick %s" % [in_hall, R.state, str(t3)])
	M.dialogue.done_once["cheng_roof"] = true


# ================================================================ the room screen
func t_schedule():
	M.update_schedule()
	var txt: String = M.world.schedule_label.text if M.world.schedule_label else ""
	var rows: Array = txt.split("\n")
	var sea: String = V.schedule_add.sea
	var row_0410 := ""
	for x in M.S.looks:
		if x.id == "room_screen":
			row_0410 = M.runner.fill(x.lines[1], {})
	check("c2_schedule_sea_before_0410", rows.has(sea) and rows.find(sea) == rows.find(row_0410) - 1 and rows.count(sea) == 1,
		"rows %s" % [rows])


# ================================================================ the walked return
func care_node(id: String) -> Vector3:
	var G: Dictionary = M.bots.graphs.care
	return G.nodes[G.ids.find(id)]


## A spot in the LNG yard (outside the visitor zones, in the road care worker's area) a step off its graph.
func lng_spot() -> Vector3:
	var G: Dictionary = M.bots.graphs.care
	for i in G.ids.size():
		for off in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
			var q: Vector3 = G.nodes[i] + off + Vector3(0, 0.05, 0)
			if M.world_zone(q, true) == "lng" and M.world_zone(G.nodes[i], true) == "lng":
				return q
	return G.nodes[0]


func t_lead():
	M.set_flag("ch8_registered", true)
	M.robots.grace = 0.0
	var L = M.lead
	var care = M.bots.bots.care_road
	var spot: Vector3 = lng_spot()
	M.player.place(spot, 0.0)
	await frames(5)
	var z: String = M.world_zone(M.player.body.position, true)
	var c0: float = M.clock_minutes()
	var r0: int = M.systems.returns
	var w0: int = L.done_walks
	M.systems.seen_registered(care)        # as if it had seen her (the sighting path is the old test's)
	var took: bool = L.active()
	var w := {"frozen": true, "moved": 0.0, "last": M.player.body.position, "near": true, "far": 0.0}
	var off_txt: String = V.robots.care.offzone
	var n0: int = M.runner.said.size()     # the offzone line is said when it reaches her
	await wait_s(150.0, func():
		if L.active():
			w.frozen = w.frozen and M.player.frozen
			w.moved += Vector2(M.player.body.position.x - w.last.x, M.player.body.position.z - w.last.z).length()
			w.last = M.player.body.position
			if L.phase == "lead" and L.care != null:
				var d := Vector2(M.player.body.position.x - L.care.pos.x, M.player.body.position.z - L.care.pos.z).length()
				w.far = maxf(w.far, d)
				w.near = w.near and d < float(M.Y.perception.registered.walk_back.follow_m) + 3.0
		return L.done_walks > w0 and not L.active())
	var said_off: bool = said_texts(maxi(0, n0)).has(off_txt)
	var frozen_ok: bool = w.frozen
	var moved_her: float = w.moved
	var near_robot: bool = w.near
	var dt: float = M.clock_minutes() - c0
	var cost := float(M.Y.tickets.actions.return_visitor.clock_cost_s) / 60.0
	var zz: String = M.world_zone(M.player.body.position, true)
	check("c2_walked_return", z == "lng" and took and L.done_walks == w0 + 1 and M.systems.returns == r0 + 1 and zz == "visitor"
		and dt >= cost and moved_her > 20.0 and frozen_ok and near_robot and said_off and not M.player.frozen and M.bots.bots.has("care_road"),
		"from %s took %s walks %d returns %d at %s clock +%.2f walked %.1f m frozen %s near %s said %s" % [z, took, L.done_walks - w0,
		M.systems.returns - r0, zz, dt, moved_her, frozen_ok, "%s (max %.1f m)" % [near_robot, w.far], said_off])
	check("c2_walked_return_on_graph", M.bots.off_graph == 0, M.bots.off_note)
	M.robots.grace = 1e9


func t_lead_blocked():
	var L = M.lead
	var care = M.bots.bots.care_road
	await wait_s(10.0)
	M.systems.return_cool = 0.0
	var spot: Vector3 = lng_spot()
	M.player.place(spot, 0.0)
	await frames(5)
	var c0: float = M.clock_minutes()
	var f0: int = L.fallbacks
	var w0: int = L.done_walks
	var r0: int = M.systems.returns
	# her corner is closed to robots: a block around her spot that its graph runs into
	var cage := AABB(spot - Vector3(4.0, 1.0, 4.0), Vector3(8.0, 4.0, 8.0))
	M.robots.blockers.append(cage)
	M.robots.grace = 0.0
	M.systems.seen_registered(care)
	var took: bool = L.active()
	var t0: float = M.systems.now
	await wait_s(float(M.Y.perception.registered.walk_back.fallback_s) + 5.0, func(): return L.fallbacks > f0)
	var took_s: float = M.systems.now - t0
	M.robots.blockers.erase(cage)
	var zz: String = M.world_zone(M.player.body.position, true)
	var dt: float = M.clock_minutes() - c0
	check("c2_walked_return_fallback", took and L.done_walks == w0 and L.fallbacks == f0 + 1 and absf(took_s - float(M.Y.perception.registered.walk_back.fallback_s)) < 1.0
		and zz == "visitor" and M.systems.returns == r0 + 1 and dt >= 4.0 and not L.active() and not M.player.frozen,
		"took %s fallbacks %d after %.1f s at %s clock +%.2f" % [took, L.fallbacks - f0, took_s, zz, dt])
	M.set_flag("ch8_registered", false)
	M.robots.grace = 1e9


# ================================================================ the hall conversation
func extra_line(i: int, k := 0) -> String:
	return filled(V.cheng_add.open_extra[i].steps[k])


func open_extras() -> Array:
	# runs the hall conversation's opening and returns what was said (and the first menu reached)
	M.dialogue.done_once.erase("cheng")
	M.roof.said.clear()
	var n0: int = M.runner.said.size()
	M.dialogue.start("cheng")
	await wait_menu(30.0)
	return said_texts(n0)


func t_hall_extras():
	M.jump.go("hall")
	await frames(5)
	var E: Array = V.cheng_add.open_extra
	# 1: nothing holds
	M.flags.erase("ch8_entry_hall")
	M.flags.erase("ch8_slips_taken")
	M.flags.erase("ch8_roof_met")
	M.ticket_log.clear()
	var s1: Array = await open_extras()
	var none := true
	for i in E.size():
		none = none and not s1.has(extra_line(i))
	M.dialogue.abort()
	M.runner.clear()
	await frames(2)
	# 2: under, tickets, signs, slips, the roof
	M.flags["ch8_entry_hall"] = "under"
	M.flags["ch8_slips_taken"] = 3
	M.flags["ch8_roof_met"] = true
	M.ticket_log.append({"id": 1})
	M.ticket_log.append({"id": 2})
	var slot: String = M.signs.slots.keys()[0]
	M.signs.write(slot, M.signs.slots[slot].texts[0])
	var s2: Array = await open_extras()
	var want2 := [0, 2, 3, 4, 5]
	var ok2 := true
	var miss2 := []
	for i in E.size():
		var n: int = s2.count(extra_line(i))
		if (i in want2) != (n == 1) or n > 1:
			ok2 = false
			miss2.append(i)
	ok2 = ok2 and s2.has(extra_line(3, 1))
	# the counts are hers: two tickets, one sign, three slips
	ok2 = ok2 and M.roof.vars().tickets_written == "2" and M.roof.vars().signs_written == "1" and M.roof.vars().slips_taken == "3"
	# after the opening lines: the last extra comes after the opening node's own last line
	var ol: Array = M.S.dialogues.cheng.nodes.open.say[M.S.dialogues.cheng.nodes.open.say.size() - 1]
	var open_last: String = M.runner.fill(str(ol[2]), M.dialogue_vars("cheng", "open"))
	var order_ok: bool = s2.find(open_last) >= 0 and s2.find(extra_line(0)) > s2.find(open_last)
	# m2.a: the follow line after his reply
	M.dialogue.pick(0)
	await wait_menu(30.0)
	var n_m2: int = M.runner.said.size()
	var node_m2: String = M.dialogue.node_id
	M.dialogue.pick(0)
	await wait_menu(30.0)
	var s_m2: Array = said_texts(n_m2)
	var F: Dictionary = V.cheng_add.m2a_follow
	var follow_ok: bool = node_m2 == "m2" and s_m2.has(filled(F.steps[0])) and s_m2.has(filled(F.steps[1]))
	M.dialogue.abort()
	M.runner.clear()
	await frames(2)
	# 3: over, nothing else; no roof -> no follow after m2.a
	M.flags["ch8_entry_hall"] = "over"
	M.flags.erase("ch8_slips_taken")
	M.flags.erase("ch8_roof_met")
	M.ticket_log.clear()
	M.signs.erase(slot)
	M.signs.verdicts.clear()
	var s3: Array = await open_extras()
	var ok3: bool = s3.count(extra_line(1)) == 1 and not s3.has(extra_line(0))
	for i in [2, 3, 4, 5]:
		ok3 = ok3 and not s3.has(extra_line(i))
	M.dialogue.pick(0)
	await wait_menu(30.0)
	var n3: int = M.runner.said.size()
	M.dialogue.pick(0)
	await wait_menu(30.0)
	var no_follow: bool = not said_texts(n3).has(filled(F.steps[0]))
	check("c2_hall_extras_each_when_it_holds", none and ok2 and ok3 and order_ok, "none %s full %s (bad %s) order %s over-only %s" % [none, ok2, miss2, order_ok, ok3])
	check("c2_hall_m2a_follow", follow_ok and no_follow, "with roof %s, without roof absent %s" % [follow_ok, no_follow])
	M.dialogue.abort()
	M.runner.clear()
	M.dialogue.done_once["cheng"] = true
	await frames(2)


# ================================================================ the console: the copies remember
func t_copies():
	var pid := ""
	for id in M.systems.pumps:
		pid = id
		break
	M.systems.set_pump(pid, false)
	await wait_s(float(M.Y.cooling.step_every_s) * 2.0 + 1.0)
	M.systems.set_pump(pid, true)
	await frames(2)
	var peak := float(M.systems.heat.copies_heat_peak_c)
	var hot: bool = M.systems.rise > 0.0
	M.set_phase("console")
	M.dialogue.done_once.erase("console")
	var n0: int = M.runner.said.size()
	M.dialogue.active = "console"
	M.dialogue.ran = true
	M.dialogue.go("look")
	await wait_menu(20.0)
	M.dialogue.pick(0)            # look
	await wait_menu(30.0)
	M.dialogue.pick(3)            # keep it for the end
	await wait_s(30.0, func(): return not M.dialogue.busy() and not M.runner.busy())
	var s: Array = said_texts(n0)
	var CA: Dictionary = V.copies_add
	var look_hot: String = M.runner.fill(CA.look_hot, M.roof.vars())
	var orig: String = M.S.dialogues.console.nodes.look.options[0].reply[2][1]
	var heat_lines: Array = CA.heat.steps.map(func(st): return M.runner.fill(st[1], M.roof.vars()))
	var chorus: Array = M.S.dialogues.console.nodes.chorus.say
	var last_copy := ""
	for st in chorus:
		if st[0] == "copy":
			last_copy = st[1]
	var i0: int = s.find(last_copy)
	var seq_ok: bool = i0 >= 0 and s.slice(i0 + 1, i0 + 4) == heat_lines
	var quotes_peak: bool = heat_lines[0].find(M.roof.num(peak)) >= 0 and peak >= 1.0
	check("c2_copies_look_hot", hot and s.has(look_hot) and not s.has(orig) and look_hot.find("%.1f" % (float(M.Y.cooling.base_c) + M.systems.rise)) >= 0,
		"hot %s rise %.1f said %s" % [hot, M.systems.rise, s.has(look_hot)])
	check("c2_copies_heat_lines", seq_ok and quotes_peak and s.count(heat_lines[0]) == 1, "peak %.1f after-copy %s quotes %s" % [peak, s.slice(i0 + 1, i0 + 4), quotes_peak])
