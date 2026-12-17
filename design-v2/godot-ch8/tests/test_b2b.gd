extends "res://tests/test_v2.gd"
## 北岸 2.0 step B part 2, lane B (`-- --test --v2=b2b`): 听 (the clamp meter) and 仿 (the beacon, the paper cup) in a
## real game. Robots walk for real; the player is placed. Every check prints PASS / FAIL; the last line is
## `PASS V2 b2b` or `FAILED V2 b2b (n)`.

const FRAME := 1.0 / 60.0


func run(m):
	M = m
	C = M.reef.C
	RT = M.ReefText
	M.runner.speed = 8.0
	mode = "b2b"
	await get_tree().process_frame
	M.start_game()
	await frames(3)
	M.jump.go("turbine")
	await frames(5)
	M.robots.grace = 1e9
	M.systems.clear_tickets()
	await t_turns()
	await t_meter()
	await t_upload()
	await t_dock()
	await t_feeder()
	await t_cup_dark()
	await t_beacon_and_cup_cooling()
	check("b2b_robots_on_their_graphs", M.bots.off_graph == 0, "%d frames, last %s" % [M.bots.off_graph, M.bots.off_note])
	print("PASS V2 %s" % mode if fails == 0 else "FAILED V2 %s (%d)" % [mode, fails])
	M.quit_clean(0 if fails == 0 else 1)


func infer_times(rid: String) -> Array:
	var out := []
	for e in M.listen.cues_log:
		if e.rid == rid and e.state == "infer":
			out.append(float(e.t))
	return out


## The quadruped's full patrol lap: every turn it starts is preceded by an infer cue spike_lead_s earlier (one frame).
func t_turns():
	var dog = M.bots.bots.dog_turbine
	await place_safe()    # out of every lit pool: no camera ticket sends the dog off its round
	M.systems.clear_tickets()
	await wait_s(20.0, func(): return dog.job == null and dog.phase == "" and dog.state in ["patrol", "think"])
	# start on a straight stretch, so the first turn seen is one whose decision comes after the start
	var y0 := [dog.yaw, 0]
	await wait_s(30.0, func():
		y0[1] = y0[1] + 1 if dog.state == "patrol" and absf(dog.yaw - y0[0]) < 1e-5 else 0
		y0[0] = dog.yaw
		return y0[1] >= 10)
	var lead := float(M.Y.listen.spike_lead_s)
	var t0: float = M.systems.now
	var wp0: int = dog.wp
	var prev_yaw: float = dog.yaw
	var turning := false
	var onsets := []
	var laps := 0
	var last_wp: int = dog.wp
	var t := 0.0
	while t < 90.0:
		await get_tree().physics_frame
		t += FRAME
		var dy := absf(wrapf(dog.yaw - prev_yaw, -PI, PI))
		prev_yaw = dog.yaw
		if dy > 1e-3 and not turning:
			onsets.append(float(M.systems.now))
		turning = dy > 1e-3
		if dog.wp != last_wp:
			last_wp = dog.wp
			if dog.wp == wp0:
				laps += 1
				if laps >= 1 and t > 5.0:
					break
	var cues := infer_times("dog_turbine")
	var bad := []
	var leads := []
	for o in onsets:
		var best := -INF
		for c in cues:
			if c <= o + 1e-6 and c > best:
				best = c
		leads.append(snappedf(o - best, 0.001))
		if absf((o - best) - lead) > FRAME + 1e-3:
			bad.append("turn at %.3f, cue %.3f before" % [o - t0, o - best])
	check("b2b_infer_precedes_every_turn", laps >= 1 and onsets.size() >= 4 and bad.is_empty(),
		"lap %d, %d turns, %d cues, off: %s" % [laps, onsets.size(), cues.size(), str(bad)])
	print("  lap %.1f s, %d turns, leads %s" % [M.systems.now - t0, onsets.size(), str(leads)])


## Heard within range with the interface off; nothing beyond it; on a roof in the rain the range is halved.
func t_meter():
	var dog = M.bots.bots.dog_turbine
	M.set_iface(false)
	var back := Vector3(-sin(dog.yaw), 0, -cos(dog.yaw))
	var shown := false
	var t := 0.0
	while t < 6.0 and not shown:
		back = Vector3(-sin(dog.yaw), 0, -cos(dog.yaw))
		M.player.place(dog.pos + back * 1.4, 0.0)
		await frames(2)
		t += 2.0 * FRAME
		shown = M.listen.heard_rid == "dog_turbine" and M.listen.ui.visible
	var text_ok: bool = M.listen.label.text.begins_with(M.S.v2.listen.hud.split("{")[0])
	M.player.place(dog.pos + back * 6.0, 0.0)
	await frames(2)
	var gone: bool = M.listen.heard_rid == "" and not M.listen.ui.visible
	M.set_iface(true)
	M.jump.go_zone("turbine_roof")
	await frames(3)
	var roof_r: float = M.listen.range_now()
	var want := float(M.Y.listen.em_range_m) * float(M.Y.listen.rain_roof_range_mult)
	check("b2b_meter_range_iface_off_and_rain", shown and text_ok and gone and absf(roof_r - want) < 1e-6,
		"shown %s text '%s' gone %s roof range %.2f (zone %s)" % [shown, M.listen.label.text, gone, roof_r, M.world.zone])


## A docked cleaner sees her (unregistered) and reports her: the upload cue, heard.
func t_upload():
	M.systems.clear_tickets()
	var r = M.bots.bots.cleaner_compute
	var fwd := Vector3(sin(r.yaw), 0, cos(r.yaw))
	M.player.place(r.pos + fwd * 1.5 + Vector3(0, 0.05, 0), 0.0)
	M.player.face(Vector3(r.pos.x, r.floor_y + 0.4, r.pos.z))
	var n0: int = M.listen.cues_log.size()
	var n1: int = M.systems.bus.tickets.size()
	M.robots.grace = 0.0
	var got := await wait_s(8.0, func(): return M.systems.bus.tickets.slice(n1).any(func(tk): return tk.about == "player" and tk.source == "robot"))
	await frames(2)
	M.robots.grace = 1e9
	var tk = null
	for x in M.systems.bus.tickets.slice(n1):
		if x.about == "player" and x.source == "robot":
			tk = x
			break
	var up := []
	for e in M.listen.cues_log.slice(n0):
		if e.state == "upload":
			up.append(e)
	var ok: bool = got and tk != null and up.size() >= 1 and up[0].rid == "cleaner_compute" and up[0].heard and absf(float(up[0].t) - float(tk.created)) < 0.05
	check("b2b_upload_cue_on_ticket_about_her", ok, "ticket %s cues %s" % [str(tk.object) + "@" + str(tk.created) if tk else "none", str(up)])
	M.systems.clear_tickets()
	await frames(5)


## The dock clamp (bay 1's charger cable, where cleaner_compute sleeps) shows the ticket the bus then assigns to it.
func t_dock():
	M.systems.clear_tickets()
	var r = M.bots.bots.cleaner_compute
	await wait_s(60.0, func(): return r.job == null and r.phase == "")
	var bay := -1
	for k in M.listen.bays:
		if M.listen.bays[k] == "cleaner_compute":
			bay = k
	var a: Vector3 = M.anchor("listen_dock_%d" % bay)
	var t: Dictionary = M.systems.open_ticket("auto", "b2b_wet_dock", "clean", "wet", 3, [-27.0, 0.6, -364.0], {"delay_s": 6.0})
	M.player.place(Vector3(a.x + 1.1, 0.6, a.z + 1.0), 0.0)
	await frames(2)
	M.player.face(a)
	await frames(2)
	var tg = M.interact.pick()
	var picked: bool = tg != null and tg.kind == "clamp" and tg.id == "listen_dock_%d" % bay
	await hold(KEY_E, 1.3)
	var shown: Dictionary = M.listen.last_clamp.duplicate()
	var before: bool = t.assignee.is_empty()
	await wait_s(15.0, func(): return not t.assignee.is_empty())
	var ok: bool = picked and before and int(shown.get("ticket", -2)) == int(t.id) and t.assignee == ["cleaner_compute"] and shown.get("row", "").find(M.systems.tid(t)) >= 0
	check("b2b_dock_clamp_shows_next_ticket", ok, "bay %d picked %s (%s) shown %s ticket %d assignee %s before %s" % [bay, picked, str(tg), str(shown), int(t.id), str(t.assignee), before])
	# an empty bay: nothing to receive
	var a4: Vector3 = M.anchor("listen_dock_4")
	M.player.place(Vector3(a4.x - 1.1, 0.6, a4.z + 1.0), 0.0)
	await frames(2)
	M.player.face(a4)
	await frames(2)
	await hold(KEY_E, 1.3)
	check("b2b_dock_clamp_empty_bay", M.listen.last_clamp.get("id", "") == "listen_dock_4" and int(M.listen.last_clamp.ticket) == -1, str(M.listen.last_clamp))
	M.systems.clear_tickets()


## A terminal's feeder shows the queue's top row.
func t_feeder():
	M.systems.clear_tickets()
	M.systems.open_ticket("auto", "b2b_q1", "inspect", "routine", 3, [-27.0, 0.6, -364.0], {"delay_s": 30.0})
	var top: Dictionary = M.systems.open_ticket("auto", "b2b_q2", "inspect", "routine", 2, [-27.0, 0.6, -364.0], {"delay_s": 30.0})
	var a: Vector3 = M.anchor("listen_feeder_terminal_dock")
	var d: Dictionary = {}
	for x in M.L.devices:
		if x.id == "terminal_dock":
			d = x
	var front := Vector3(-sin(float(d.yaw)), 0, -cos(float(d.yaw)))
	M.player.place(Vector3(a.x, 0.6, a.z) + front * 1.0, 0.0)
	await frames(2)
	M.player.face(a)
	await frames(2)
	await hold(KEY_E, 1.3)
	var lc: Dictionary = M.listen.last_clamp
	check("b2b_feeder_shows_queue_top", lc.get("id", "") == "listen_feeder_terminal_dock" and int(lc.get("ticket", -1)) == int(top.id) and lc.get("row", "") == M.systems.row(M.systems.bus.live()[0]),
		"%s top %d target %s" % [str(lc), int(top.id), str(M.interact.target)])
	M.systems.clear_tickets()


func take_cup() -> bool:
	var a: Vector3 = M.anchor("imitate_dispenser")
	M.player.place(Vector3(a.x - 1.0, 0.6, a.z), 0.0)
	await frames(2)
	M.player.face(a)
	await frames(2)
	await tap(KEY_E)
	await frames(2)
	return M.imitate.carrying


## A cup put down in the turbine hall: with the lights on the quadruped passes it and nothing happens; dark, it is sent.
func t_cup_dark():
	M.systems.clear_tickets()
	var took: bool = await take_cup()
	var spot := Vector3(7.0, 0.6, -311.0)
	M.player.place(spot + Vector3(0.45, 0, 0), -PI / 2)    # facing -x: the cup goes down 0.45 m ahead
	await frames(2)
	await tap(KEY_X)
	await frames(2)
	var placed: bool = not M.imitate.carrying and M.imitate.cups.size() == 1
	var cup: Dictionary = M.imitate.cups[0] if placed else {}
	M.player.place(Vector3(-9.5, 0.65, -297.0), 0.0)
	var dog = M.bots.bots.dog_turbine
	# lit: wait until a robot has the cup in range and sight for a second
	var seen_t := 0.0
	var t := 0.0
	while t < 60.0 and seen_t < 1.0:
		await get_tree().physics_frame
		t += FRAME
		if placed and M.imitate.spotter(cup.pos) != null:
			seen_t += FRAME
	var lit_quiet: bool = placed and seen_t >= 1.0 and cup.ticket == null
	# dark
	M.systems.set_section("breaker_light_turbine", false)
	await wait_s(60.0, func(): return cup.ticket != null)
	var tk = cup.ticket
	await wait_s(20.0, func(): return tk != null and not tk.assignee.is_empty())
	var sent: bool = tk != null and tk.action == "inspect" and tk.reason == "heat" and not tk.assignee.is_empty()
	var heat_ok: bool = placed and M.imitate.heat_at(cup.pos) and not M.imitate.heat_at(cup.pos + Vector3(10, 0, 0))
	check("b2b_cup_dark_not_light", took and placed and lit_quiet and sent and heat_ok,
		"took %s placed %s lit: seen %.1fs ticket %s; dark: ticket %s assignee %s; heat %s; dog at %s" % [took, placed, seen_t, str(cup.get("ticket")) if placed else "",
		str(tk.id) if tk else "none", str(tk.assignee) if tk else "", heat_ok, str(dog.pos)])
	M.systems.set_section("breaker_light_turbine", true)
	M.systems.clear_tickets()


func t_beacon_and_cup_cooling():
	var I = M.imitate
	M.set_flag("ch8_registered", false)
	M.jump.go_zone("visitor")
	await frames(3)
	await tap(KEY_B)
	var refused_unreg: bool = I.refused == "unregistered" and I.rec_pos == null and not I.replaying()
	M.set_flag("ch8_registered", true)
	var took: bool = await take_cup()
	var born: float = I.carry_born
	var spot := Vector3(20.0, 0.65, -230.0)
	M.player.place(spot, 0.0)
	await frames(2)
	await hold(KEY_B, float(M.Y.imitate.beacon.record_s) + 0.5)
	var recorded: bool = I.rec_pos != null and Vector2(I.rec_pos.x - spot.x, I.rec_pos.z - spot.z).length() < 0.2 and I.rec_zone == "visitor"
	# off to the turbine hall, in front of the quadruped, and replay
	var dog = M.bots.bots.dog_turbine
	var f := Vector3(sin(dog.yaw), 0, cos(dog.yaw))
	M.player.place(dog.pos + f * 4.0 + Vector3(0, 0.05, 0), 0.0)
	await frames(2)
	await tap(KEY_B)
	var t_start: float = M.systems.now
	var started: bool = I.replaying()
	var r0: int = M.systems.returns
	M.robots.grace = 0.0
	var fake := [true]
	var t := 0.0
	while t < 4.0:
		f = Vector3(sin(dog.yaw), 0, cos(dog.yaw))
		M.player.place(dog.pos + f * 4.0 + Vector3(0, 0.05, 0), 0.0)
		await frames(30)
		t += 0.5
		fake[0] = fake[0] and M.systems.sys_pos().distance_to(I.rec_pos) < 1e-4 and M.systems.sys_zone() == "visitor"
	var not_returned: bool = M.systems.returns == r0 and M.world_zone(M.player.body.position, true) == "turbine" and dog.seeing
	M.robots.grace = 1e9
	var hidden := Vector3(-9.5, 0.65, -297.0)
	M.player.place(hidden, 0.0)
	var ended := await wait_s(float(M.Y.imitate.beacon.replay_max_s) + 5.0, func():
		if I.replaying() and M.systems.sys_pos().distance_to(I.rec_pos) > 1e-4:
			fake[0] = false
		return not I.replaying())
	var dur: float = M.systems.now - t_start
	var fake_ok: bool = fake[0]
	var et = I.end_ticket
	var E: Dictionary = M.Y.imitate.beacon.end_ticket
	var ticket_ok: bool = et != null and et.action == E.action and int(et.priority) == int(E.priority) and int(et.robots) == int(E.robots) and et.about == "player" \
		and Vector2(float(et.at[0]) - hidden.x, float(et.at[2]) - hidden.z).length() < 0.5
	var true_pos: bool = M.systems.sys_pos().distance_to(M.player.body.position) < 1e-4
	check("b2b_beacon_replay", refused_unreg and took and recorded and started and fake_ok and not_returned and ended and absf(dur - float(M.Y.imitate.beacon.replay_max_s)) <= 0.1 and ticket_ok and true_pos,
		"unreg %s recorded %s (%s) started %s fake %s not_returned %s ended %s after %.2fs ticket %s true %s" % [refused_unreg, recorded, str(I.rec_pos), started, fake_ok, not_returned, ended, dur,
		str(et.at) + " " + et.action if et else "none", true_pos])
	I.refused = ""
	await tap(KEY_B)
	await frames(2)
	check("b2b_beacon_second_use_refused", I.refused == "used" and not I.replaying() and I.uses == 1, "refused '%s' replaying %s uses %d" % [I.refused, I.replaying(), I.uses])
	# the carried cup, 240 s after it was filled
	await wait_s(300.0, func(): return M.systems.now - born >= 240.0)
	var temp: float = I.temp_of(born)
	var hud_ok: bool = I.ui.text.find(M.S.v2.imitate.cup.hud.replace("{t}", str(int(round(temp))))) >= 0
	check("b2b_cup_cools", I.carrying and absf(temp - 45.0) <= 1.0 and hud_ok, "%.2f C after %.1f s, carrying %s, hud '%s'" % [temp, M.systems.now - born, I.carrying, I.ui.text])
	M.set_flag("ch8_registered", false)
