extends Node
## Reviewer jumps (`-- --goto=<zone>`, and the debug list in the pause menu): shore, med, turbine, compute, hall, exit.
## A jump plays a canned crossing through the real core until it reaches the shore (so every line that depends on
## the night has real data), then sets the phase and the reads the zone needs, and places her there.

const ZONES := ["shore", "med", "turbine", "compute", "hall", "exit"]

var main


func setup(m):
	main = m


## Near side between stations; at a station the side she has walked less there (the notebook way).
func canned_session() -> Dictionary:
	var C = main.reef.C
	var s: Dictionary = C.new_session()
	for n in 4:
		C.start_night(s)
		while s.night.status == "walking":
			var f := int(s.night.fork)
			var A = C.obvious(f)
			var side: String = A if A != null else "L"
			if C.is_station(f):
				var sr: Dictionary = C.station_record(s.moves, f)
				if A == null:
					var nb: Dictionary = C.notebook(s.moves, f)
					side = "L" if int(nb.a) < int(nb.b) else "R"
				else:
					side = A if int(sr.a) < int(sr.b) else ("R" if A == "L" else "L")
			C.move(s, side, "self")
		if s.night.status == "shore":
			break
	return s


func go(zone: String):
	if not zone in ZONES:
		push_warning("goto: unknown zone " + zone)
		return
	main.hud.clear_subs()
	main.runner.clear()
	main.dialogue.abort()
	main.hud.reef_show(false)
	if main.free_mode:
		var where: String = {"shore": "landing", "med": "plant_entry", "turbine": "turbine_door", "compute": "compute_door", "hall": "hall_door", "exit": "hall_exit_mid"}[zone]
		var q: Vector3 = main.anchor(where)
		main.player.set_flying(false)
		main.player.place(Vector3(q.x, float(main.L.meta.ground_y), q.z + (1.5 if zone in ["compute", "hall"] else 0.0)), 0.0)
		main.player.face(q + Vector3(0, 0, -8))
		main.world.snap_mood(main.player.body.position)
		return
	var R = main.reef
	if not R.landed:
		R.sess = canned_session()
		R.started = true
		R.landed = true
		R.on_seawall = false
		R.disp_t = float(R.sess.night.t)
		R.sync_halves(false)
		main.robots.patroller_at(null)
		main.flags.ch8_nights = R.sess.nights.size()
		main.land_t = float(R.sess.night.t)
		main.plant_s = 0.0
	var I = main.interact
	for b in ["b_first_fork", "b_station_5", "b_v7", "b_shore"]:
		I.barked[b] = true
	var phase := "shore"
	var reads := []
	var where := "landing"
	match zone:
		"shore":
			where = "landing"
		"med":
			phase = "plant"
			where = "plant_entry"
		"turbine":
			phase = "plant"
			where = "turbine_door"
		"compute":
			phase = "plant"
			reads = ["stack", "gen", "balance"]
			where = "compute_door"
		"hall":
			phase = "rehearsal"
			reads = ["stack", "gen", "balance", "headcount"]
			where = "hall_door"
		"exit":
			phase = "exit"
			reads = ["stack", "gen", "balance", "headcount"]
			where = "hall_exit_mid"
	if zone != "shore":
		I.barked["b_gallery"] = true
	if zone in ["hall", "exit"]:
		I.barked["b_turbine"] = true
		I.barked["b_compute"] = true
		I.barked["b_hall"] = zone == "exit"
		if main.reef.sess.get("exit") == null:
			main.on_bark("b_compute")
	for r in reads:
		I.done[r] = true
		I.logged[r] = true
		I.last_read = r
	if reads.size() >= 4:
		I.all_fired = true
		main.show_ledger()
	if zone == "exit":
		main.dialogue.done_once["cheng"] = true
		main.dialogue.done_once["console"] = true
	main.set_phase(phase)
	var p: Vector3 = main.anchor(where)
	var ground := float(main.L.meta.ground_y)
	main.player.place(Vector3(p.x, ground if zone != "shore" else ground, p.z + (1.5 if zone in ["compute", "hall"] else 0.0)), 0.0)
	main.player.face(p + Vector3(0, 0, -8))
	main.world.snap_mood(main.player.body.position)
	main.refresh_objectives()
	print("Jumped to ", zone, " (phase ", phase, ", nights ", main.reef.sess.nights.size(), ")")


## 创造模式: put her at any zone's spawn point (layout graph), on foot.
func go_zone(zone: String):
	for n in main.L.graph.nodes:
		if n.id == zone:
			main.player.set_flying(false)
			main.player.place(Vector3(float(n.spawn[0]), float(n.spawn[1]) + 0.05, float(n.spawn[2])), float(n.yaw))
			main.world.snap_mood(main.player.body.position)
			return
	push_warning("go_zone: unknown zone " + zone)
