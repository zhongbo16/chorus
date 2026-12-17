extends Node
## `-- --shots=<dir>`: a scripted screenshot tour of every zone, then quit. Software Vulkan renders about
## 2 frames per second, so each shot waits only a few frames. Shots marked "staged" place actors or open
## panels directly instead of playing up to that moment.

var M
var dir := ""
var only := ""


func frames(n: int):
	for i in n:
		await get_tree().process_frame


func save(name: String):
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + name + ".png")
	print("Shot ", name)


func view(key: String):
	var a: Array = M.L.shots[key]
	var p := Vector3(a[0], a[1], a[2])
	M.player.place(p, 0.0)
	M.player.eye_h = M.player.STAND_H - 0.1
	M.player.camera.position.y = M.player.eye_h
	M.player.face(Vector3(a[3], a[4], a[5]))
	M.player.body.velocity = Vector3.ZERO
	M.world.snap_mood(p)
	M.world.rain.position = p + Vector3.UP * 10
	M.world.rain.restart()


func clean():
	M.runner.clear()
	M.hud.clear_subs()
	M.hud.screen_hide()
	M.hud.notebook_hide()
	M.hud.menu_hide()
	M.hud.prompt("")


func want(name: String) -> bool:
	return only == "" or only.split(",").has(name)


func shot(name: String, key: String, wait := 6, setup := Callable()):
	if not want(name):
		return
	clean()
	view(key)
	if setup.is_valid():
		await setup.call()
	await frames(wait)
	await save(name)


func run(m, d: String):
	M = m
	dir = d
	M.touring = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(dir)
	await frames(4)
	if want("00_title"):
		await save("00_title")
	M.start_game()
	M.game.state = "play"
	M.robots.grace = 1e9
	M.player.frozen = true
	await frames(2)
	await shot("01_spawn_north", "spawn_north", 8)
	await shot("02_first_fork_signs", "first_fork")
	await shot("03_station_frame", "station5")
	await shot("04_lit_side", "lit_side")
	await shot("05_v7_and_crab", "v7_side")
	await shot("06_boat", "boat")
	await shot("07_reef_console", "console", 6, func(): M.reef.open_console())
	await shot("08_intercept", "station5", 6, func():
		# staged: the lines are real (a near-side walker played through the core to her stop at fork 5, night 2)
		var C = M.reef.C
		var tmp: Dictionary = C.new_session()
		var caught = null
		for n in 3:
			C.start_night(tmp)
			while tmp.night.status == "walking" and caught == null:
				var o = C.obvious(int(tmp.night.fork))
				var mv = C.move(tmp, o if o != null else "L", "self")
				if mv.caught and int(mv.fork) == 4:
					caught = mv
			if caught != null:
				break
		M.robots.patroller_at("out", 4, caught.side)
		var p: Vector3 = M.reef.point_on(4, caught.side, 0.4)
		M.player.place(p, 0.0)
		M.player.face(M.robots.patroller.global_position + Vector3(0, 1.35, 0))
		for l in M.ReefText.basis_lines(C, tmp, caught):
			M.hud.say(M.S.reef.intercept.who, l, "robot")
		M.hud.menu(M.S.reef.intercept.options.map(func(o): return o.text), 9.0))
	if want("08_intercept"):
		M.robots.patroller_at(null)
	await shot("09_notebook", "station5", 4, func(): M.toggle_notebook())
	if want("10_thermal_station"):
		# a real posting: the near-side walker's second night, arriving at fork 5 where the core has posted it
		var C = M.reef.C
		var real = M.reef.sess
		var tmp: Dictionary = C.new_session()
		var posted := false
		for n in 3:
			C.start_night(tmp)
			while tmp.night.status == "walking":
				if int(tmp.night.fork) == 4 and tmp.night.here != null:
					posted = true
					break
				var o = C.obvious(int(tmp.night.fork))
				C.move(tmp, o if o != null else "L", "self")
			if posted:
				break
		M.reef.sess = tmp
		M.reef.sync_halves(false)
		M.reef.place_patroller()
		var side: String = tmp.night.here
		print("Posted at fork 5 side ", side)
		await shot("10_thermal_station", "station5", 8, func():
			var col = M.world.columns["4:" + side]
			M.player.place(M.reef.point_on(4, side, 0.22) + Vector3(0, 0.05, 0), 0.0)
			M.player.face(col.hide + Vector3(0, 1.2, 0))
			M.set_thermal(true)
			M.thermal.set_span("narrow")
			M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name))
		await shot("10b_station_visible", "station5", 6, func():
			var col = M.world.columns["4:" + side]
			M.set_thermal(false)
			M.player.place(M.reef.point_on(4, side, 0.22) + Vector3(0, 0.05, 0), 0.0)
			M.player.face(col.hide + Vector3(0, 1.2, 0)))
		M.set_thermal(false)
		M.reef.sess = real
		M.reef.sync_halves(false)
		M.robots.patroller_at(null)
	if want("44_map_normal_midcrossing"):
		# a few real steps through the core (near side), then the map as it stands for her
		clean()
		for i in 7:
			var f := int(M.reef.sess.night.fork)
			var o = M.reef.C.obvious(f)
			var side: String = o if o != null else "L"
			M.player.place(M.reef.point_on(f, side, 0.55), 0.0)
			M.reef.commit(side)
			M.dialogue.abort()
			M.reef.busy = false
		M.player.place(M.reef.hub_pos(int(M.reef.sess.night.fork) + 1) + Vector3(0, 0.05, 0.4), 0.0)
		M.player.face(M.reef.hub_pos(int(M.reef.sess.night.fork) + 2))
		M.map.toggle()
		await frames(4)
		await save("44_map_normal_midcrossing")
		M.map.toggle()
	await shot("11_stack_from_reef", "stack_out", 6)
	await shot("12_landing_shore", "landing", 6)
	await shot("13_tongue_thermal", "tongue", 6, func():
		M.set_thermal(true)
		M.thermal.set_span("narrow")
		M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name))
	if want("13_tongue_thermal"):
		M.set_thermal(false)
	M.jump.go("shore")
	M.hud.reef_show(false)
	await shot("14_gallery", "gallery", 6)
	await shot("15_med_yard_guide", "med", 6)
	await shot("16_turbine_hall", "turbine", 6)
	await shot("17_stack_thermal_mid", "stack_thermal", 6, func():
		M.set_thermal(true)
		M.thermal.set_span("mid")
		M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name)
		M.aim = M.thermal.aim(M.player.camera)
		M.hud.t_read(M.thermal.readout(M.aim.T) if M.aim else ""))
	await shot("18_stack_thermal_wide", "stack_thermal", 6, func():
		M.thermal.set_span("wide")
		M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name)
		M.aim = M.thermal.aim(M.player.camera)
		M.hud.t_read(M.thermal.readout(M.aim.T) if M.aim else ""))
	M.set_thermal(false)
	await shot("19_generator_cabinet", "gen", 6)
	await shot("20_compute_hall", "compute", 6)
	await shot("21_cheng_room", "room", 6, func(): M.update_schedule())
	await shot("22_cheng_room_thermal", "room_bed", 6, func():
		M.set_thermal(true)
		M.thermal.set_span("narrow")
		M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name))
	M.set_thermal(false)
	# from the door, with a wider lens so both arms of the U are in frame (the player's own field of view is 66°)
	M.player.fov_base = 84.0
	M.player.camera.fov = 84.0
	await shot("23_rehearsal_hall", "hall", 8)
	M.player.fov_base = 66.0
	M.player.camera.fov = 66.0
	await shot("23b_hall_from_podium", "hall_podium", 8)
	await shot("24_ledger", "compute", 8, func():
		M.interact.done.water = true
		M.hud.instant = true
		M.show_ledger())
	M.hud.ledger_p.visible = false
	M.hud.ledger_on = false
	for k in ["th_gallery_mouth", "th_yard", "th_turbine_door", "th_compute_door", "th_hall_door", "th_room_door"]:
		await shot("40_" + k, k, 6)
	M.player.eye_h = M.player.STAND_H - 0.1
	await shot("41_figure_cheng", "fig_cheng", 6)
	await shot("42_figure_guide", "fig_guide", 6)
	await stage3()
	await stage6a()
	await stage6b1()
	M.quit_clean(0)


func stage3():
	var names := ["43_map_free", "45_flight_reef", "46_flight_plant", "47_worklight_reef", "48_worklight_plant", "49_worklight_hall", "25_cheng_pre_answer", "26_console_gate", "27_copies_amber", "27b_copies_amber_door", "28_door_left", "29_door_right",
		"30_door_thermal", "31_interlude_mid", "32_interlude_complete", "33_end_card", "34_codex", "35_pause_jump_menu"]
	if not names.any(func(n): return want(n)):
		return
	M.runner.speed = 25.0
	M.jump.go("hall")
	M.hud.ledger_p.visible = false
	M.hud.ledger_on = false
	M.player.frozen = false
	if want("25_cheng_pre_answer"):
		clean()
		view("cheng")
		M.dialogue.start("cheng")
		var t := 0
		while not (M.dialogue.menu_open and M.dialogue.pre_spoken) and t < 4000:
			await get_tree().physics_frame
			t += 1
		await frames(4)
		await save("25_cheng_pre_answer")
	# play the conversation through (first option each time) to reach the console phase
	var guard := 0
	while M.dialogue.busy() and guard < 6000:
		if M.dialogue.menu_open and M.dialogue.pre_spoken:
			M.dialogue.pick(0)
		await get_tree().physics_frame
		guard += 1
	if M.phase != "console":
		M.set_phase("console")
	if want("26_console_gate"):
		clean()
		view("console_view")
		M.dialogue.done_once.erase("console")
		M.dialogue.start("console")
		var t2 := 0
		while M.interact.input_ctx == null and t2 < 2000:
			await get_tree().physics_frame
			t2 += 1
		M.interact.typed = "5000"
		M.interact.refresh_input(-1, M.S.ui.input_hint)
		await frames(4)
		await save("26_console_gate")
		M.interact.input_ctx = null
		M.hud.input_hide()
		M.dialogue.abort()
	M.player.frozen = false
	M.finale.lights(["copies_amber", 2112])
	M.finale.amber_t = 1.99
	M.finale.update(0.1)
	await shot("27_copies_amber", "hall_podium", 8)
	await shot("27b_copies_amber_door", "hall", 6)
	M.set_phase("exit")
	var ex: Dictionary = M.reef.sess.exit
	print("Exit written: ", ex.side, " conf ", ex.conf, " robot ", ex.robot)
	await shot("28_door_left", "door_left", 6)
	await shot("29_door_right", "door_right", 6)
	var guarded: String = ex.side if ex.robot else "L"
	await shot("30_door_thermal", "door_left" if guarded == "L" else "door_right", 6, func():
		M.set_thermal(true)
		M.thermal.set_span("narrow")
		M.hud.set_thermal(true, M.S.ui.thermal_tag % M.thermal.span().name))
	M.set_thermal(false)
	# through the door it wrote: caught, then the interlude
	clean()
	M.finale.resolve(guarded)
	var t3 := 0
	while M.finale.score == null and t3 < 6000:
		await get_tree().physics_frame
		t3 += 1
	var sc = M.finale.score
	if sc:
		sc.step_t = 0.04
		var half: int = sc.data.entries.size() / 2
		var t4 := 0
		while sc.shown < half and t4 < 3000:
			await get_tree().physics_frame
			t4 += 1
		await save("31_interlude_mid")
		var t5 := 0
		while sc.phase != "wait" and t5 < 3000:
			await get_tree().physics_frame
			t5 += 1
		await frames(40)
		await save("32_interlude_complete")
		sc.finish()
	var t6 := 0
	while M.game.state != "end" and t6 < 3000:
		await get_tree().physics_frame
		t6 += 1
	await frames(4)
	await save("33_end_card")
	M.roam()
	for c in ["reef", "patrol", "boat", "cheng", "copies", "hall", "turbine"]:
		M.codex_unlock(c)
	M.codex_ui.sel = "cheng"
	M.codex_ui.show()
	await frames(4)
	await save("34_codex")
	M.codex_ui.close()
	M.pause()
	await frames(4)
	await save("35_pause_jump_menu")
	M.resume()
	# sightseeing: the whole map, and two views from the air
	M.start_free()
	M.player.set_flying(true)
	M.player.place(Vector3(-4, 1.0, -80), 0.0)
	if want("43_map_free"):
		M.map.toggle()
		await frames(4)
		await save("43_map_free")
		M.map.toggle()
	for v in [["45_flight_reef", Vector3(-30, 55, 25), Vector3(0, 0, -120), false], ["46_flight_plant", Vector3(-60, 80, -200), Vector3(10, 0, -340), false],
			["47_worklight_reef", Vector3(-34, 48, 20), Vector3(4, 0, -110), true], ["48_worklight_plant", Vector3(-62, 70, -215), Vector3(10, 0, -345), true],
			["49_worklight_hall", Vector3(10, 9, -388), Vector3(10, 6, -440), true]]:
		if not want(v[0]):
			continue
		clean()
		M.world.set_work_light(v[3])
		M.player.body.position = v[1]
		M.player.face(v[2])
		M.world.snap_mood(Vector3(0, 0, -100) if v[0] != "49_worklight_hall" else v[1])
		await frames(8)
		await save(v[0])


## 北岸 2.0 step A: one overview per layer from above in work light (cutaways: what is above the layer is hidden),
## then every new zone at eye level, at night and in work light.
func stage6a():
	var keys := []
	for k in M.L.shots:
		if str(k).begins_with("z_"):
			keys.append(k)
	var names := ["50_overview_upper", "51_overview_ground", "52_overview_basement"]
	for k in keys:
		names.append("6A_" + str(k).substr(2))
		names.append("6A_" + str(k).substr(2) + "_wl")
	if not names.any(func(n): return want(n)):
		return
	if not M.free_mode:
		M.start_free()
	M.robots.grace = 1e9
	for v in [["50_overview_upper", "ov_upper", 1e9], ["51_overview_ground", "ov_ground", 9.0], ["52_overview_basement", "ov_basement", 0.15]]:
		if not want(v[0]):
			continue
		clean()
		M.world.set_work_light(true)
		M.player.set_flying(true)
		M.plant.show_all = true
		var a: Array = M.L.shots[v[1]]
		M.player.body.position = Vector3(a[0], a[1], a[2])
		M.player.face(Vector3(a[3], a[4], a[5]))
		M.world.snap_mood(Vector3(0, 0, -100))
		var hidden := cut_above(float(v[2]))
		await frames(8)
		await save(v[0])
		for n in hidden:
			n.visible = true
	M.player.set_flying(false)
	M.plant.show_all = false
	M.player.frozen = true
	for k in keys:
		var nm := "6A_" + str(k).substr(2)
		for wl in [false, true]:
			var name := nm + ("_wl" if wl else "")
			if not want(name):
				continue
			clean()
			M.world.set_work_light(wl)
			view(k)
			M.world.update_zone(M.player.body.position, 1.0)
			M.plant.tick(0.016)
			M.world.snap_mood(M.player.body.position)
			if wl:
				M.world.set_work_light(true)
			await frames(6)
			await save(name)


## Hide every mesh whose bounds sit above y (a cutaway for the layer overviews). Returns what it hid.
func cut_above(y: float) -> Array:
	var out := []
	if y > 1e8:
		return out
	for gi in M.world.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		if bb.get_center().y > y:
			g.visible = false
			out.append(g)
	return out


## 北岸 2.0 step B part 1: the systems at work (staged: the systems are set directly, robots placed where they would be).
func stage6b1():
	var names := ["60_switchgear_breaker_open", "61_turbine_dark_dog", "62_steam_robot_waits", "63_intake_drained", "64_gallery_flooded",
		"65_rack_gauge_hot", "66_printer_slips", "67_public_board"]
	if not names.any(func(n): return want(n) or want(n + "_wl")):
		return
	if not M.free_mode:
		M.start_free()
	M.player.set_flying(false)
	M.player.frozen = true
	var Sy = M.systems
	for wl in [false, true]:
		var sfx := "_wl" if wl else ""
		Sy.set_section("breaker_light_turbine", false)
		await b_shot("60_switchgear_breaker_open" + sfx, "b_switchgear", wl)
		var dog = M.bots.bots.dog_turbine
		dog.pos = Vector3(34.0, 0.6, -298.5)
		dog.yaw = PI / 2
		dog.apply()
		await b_shot("61_turbine_dark_dog" + sfx, "b_turbine_dark", wl)
		Sy.set_section("breaker_light_turbine", true)
		Sy.set_valve("valve_turbine_1", true)
		var v: Dictionary = Sy.valves.valve_turbine_1
		v.r = float(M.Y.steam.cloud_radius_m)
		(v.node.process_material as ParticleProcessMaterial).emission_sphere_radius = v.r * 0.8
		v.node.preprocess = 4.0
		v.node.restart()
		var cl = M.bots.bots.cleaner_turbine
		cl.pos = Vector3(4.5, 0.6, -296.5)
		cl.yaw = -PI / 2
		cl.apply()
		await b_shot("62_steam_robot_waits" + sfx, "b_steam", wl)
		Sy.set_valve("valve_turbine_1", false)
		v.r = 0.0
		Sy.set_wet("valve_turbine_1", false)
		Sy.gates.intake.level = float(M.Y.water.intake.level_closed_m)
		M.plant.set_water("intake_north", Sy.gates.intake.level)
		await b_shot("63_intake_drained" + sfx, "b_intake_drained", wl)
		Sy.gates.intake.level = float(M.Y.water.intake.level_open_m)
		M.plant.set_water("intake_north", Sy.gates.intake.level)
		Sy.gates.outfall.level = float(M.Y.water.outfall.level_closed_m)
		M.plant.set_water("gallery", Sy.gates.outfall.level)
		await b_shot("64_gallery_flooded" + sfx, "b_gallery_flood", wl)
		Sy.gates.outfall.level = float(M.Y.water.outfall.level_open_m)
		M.plant.set_water("gallery", Sy.gates.outfall.level)
		Sy.rise = 3.0
		Sy.refresh_gauges()
		await b_shot("65_rack_gauge_hot" + sfx, "b_gauge", wl)
		Sy.rise = 0.0
		Sy.refresh_gauges()
	# the printer's paper and the public board (one each)
	for k in 4:
		Sy.now += 30.0
		var t: Dictionary = Sy.open_ticket("auto", "breaker_light_turbine", ["reset", "inspect", "clean", "inspect"][k], ["dark", "visitor", "wet", "reading"][k], 2 + k % 2,
			[12.0 + k, 0.6, -300.0 - 4.0 * k], {"no_merge": true})
		if k < 2:
			t.assignee = ["dog_turbine"] if k == 0 else ["cleaner_turbine"]
			t.state = "enroute"
			t.eta = 20.0 + 10 * k
	if want("66_printer_slips"):
		clean()
		view("b_printer")
		M.world.update_zone(M.player.body.position, 1.0)
		M.world.snap_mood(M.player.body.position)
		M.systems.device_tap("printer_turbine")
		M.hud.instant = true
		await frames(6)
		await save("66_printer_slips")
		M.hud.screen_hide()
	for item in ["light", "steam", "intake", "cooling", "door", "rail"]:
		Sy.board(item)
	M.runner.clear()
	await b_shot("67_public_board", "b_board", false)


func b_shot(name: String, key: String, wl: bool):
	if not want(name):
		return
	clean()
	M.world.set_work_light(wl)
	view(key)
	M.world.update_zone(M.player.body.position, 1.0)
	M.plant.tick(0.016)
	M.world.snap_mood(M.player.body.position)
	if wl:
		M.world.set_work_light(true)
	await frames(8)
	await save(name)
