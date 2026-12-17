extends Node
## The reef crossing (Chapter 8 set piece), driving scripts/reef_core.gd. The rules live in the core; this file
## turns them into places and moments: the commit line at each path's midpoint, the half behind her sinking,
## the clock, the tide, the patroller behind its column, the intercept conversation, thermal, 看浪, notebook,
## the reef console, night end and the landing. All words from story.json `reef`, `fail`, `codex`.

const ReefCore := preload("res://scripts/reef_core.gd")
const ReefText := preload("res://scripts/reef_text.gd")

var main
var S: Dictionary            # story.json
var R: Dictionary            # story.reef
var C                        # the core
var sess: Dictionary         # the session (survives nights)
var paths := {}              # "f:side" -> {pts: Array[Vector3], cum: Array[float], len}
var prev_frac := {"L": -1.0, "R": -1.0}
var heat_used := {}          # hub index -> true (this night)
var wave = null              # {fork, side, t}
var wave_hold := 0.0
var surge: Node3D
var busy := false            # intercept / fades / night end in progress
var landed := false
var disp_t := 0.0
var robot_notes: Array = []  # notebook lines from the patroller's counts
var commit_said := false
var o3_first_done := false
var console_said := false
var last_m = null
var walk_side := ""
var walk_frac := 0.0
var started := false
var on_seawall := true
var tide_level := -1
var patroller_log: Array = []   # [fork, side, visible] whenever the patroller is placed (tests)


func setup(m):
	main = m
	S = m.S
	R = S.reef
	C = ReefCore.new()
	check_level()
	for p in m.L.reef.paths:
		var pts: Array = p.pts.map(func(a): return Vector3(a[0], a[1], a[2]))
		var cum := [0.0]
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
		paths["%d:%s" % [int(p.fork), p.side]] = {"pts": pts, "cum": cum, "len": cum[cum.size() - 1]}
	sess = C.new_session()
	build_surge()


## layout.json's fork table must equal the core's LEVEL: the level geometry is generated from it.
func check_level():
	var F: Array = main.L.forks
	assert(F.size() == int(C.P.FORKS))
	for f in F.size():
		for s in ["L", "R"]:
			var a: Dictionary = F[f][s]
			var b: Dictionary = C.LEVEL[f][s]
			if int(a.min) != int(b.min) or bool(a.lit) != bool(b.lit) or bool(a.v7) != bool(b.v7):
				push_error("layout.json fork %d %s differs from reef_core LEVEL" % [f + 1, s])
				assert(false)


func night() -> Dictionary:
	return sess.night


func walking() -> bool:
	return started and sess.night != null and sess.night.status == "walking"


func start_night():
	C.start_night(sess)
	started = true
	landed = false
	busy = false
	heat_used = {}
	wave = null
	on_seawall = true
	disp_t = 0.0
	prev_frac = {"L": -1.0, "R": -1.0}
	tide_level = -1
	main.flags.ch8_nights = sess.nights.size()
	sync_halves(false)
	update_signs()
	place_patroller()
	update_tide(false)
	surge.visible = false
	set_surge_collision(false)


# ------------------------------------------------------------------ geometry queries
## Nearest point on path f:side in XZ: {frac, dist}.
func locate(f: int, side: String, p: Vector3) -> Dictionary:
	var P: Dictionary = paths["%d:%s" % [f, side]]
	var pts: Array = P.pts
	var best := INF
	var bs := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := (ap - ab * t).length()
		if d < best:
			best = d
			bs = P.cum[i] + t * ab.length()
	return {"frac": bs / P.len, "dist": best}


func point_on(f: int, side: String, frac: float) -> Vector3:
	var P: Dictionary = paths["%d:%s" % [f, side]]
	var s := clampf(frac, 0.0, 1.0) * float(P.len)
	var pts: Array = P.pts
	for i in pts.size() - 1:
		if s <= P.cum[i + 1] or i == pts.size() - 2:
			var k: float = (s - P.cum[i]) / maxf(0.001, P.cum[i + 1] - P.cum[i])
			return pts[i].lerp(pts[i + 1], clampf(k, 0.0, 1.0))
	return pts[pts.size() - 1]


func hub_pos(i: int) -> Vector3:
	var h: Dictionary = main.L.reef.hubs[i - 1]
	return Vector3(h.pos[0], h.pos[1], h.pos[2])


## Which hub (1..16) she stands on, or 0.
func hub_at(p: Vector3) -> int:
	for i in range(1, 17):
		var c := hub_pos(i)
		if Vector2(p.x - c.x, p.z - c.z).length() < 2.8 and p.y > -0.2 and p.y < 2.0:
			return i
	return 0


# ------------------------------------------------------------------ halves, signs, patroller, tide
func sync_halves(animate := true):
	var N = sess.night
	for g in int(C.P.FORKS):
		for s in ["L", "R"]:
			main.world.set_half(g, s, "a", N == null or g >= int(N.fork), animate)
			main.world.set_half(g, s, "b", true, animate)


func update_signs():
	for f in main.world.station_labels:
		var lab: Label3D = main.world.station_labels[f]
		var t: String = R.sign.station + "\n" + R.sign.stop_cost % int(C.stop_cost(f))
		if sess.revealed:
			t += "\n" + R.sign.threshold % float(C.threshold(f))
		lab.text = t


func place_patroller():
	var N = sess.night
	var robots = main.robots
	if N == null or N.status != "walking" or N.here == null:
		robots.patroller_at(null)
		patroller_log.append([int(N.fork) if N != null else -1, "", false])
		return
	robots.patroller_at("hide", int(N.fork), N.here)
	patroller_log.append([int(N.fork), N.here, true])


func update_tide(animate := true):
	var N = sess.night
	var lvl := int(float(N.t) / 6.0) if N != null else 0
	if lvl != tide_level:
		tide_level = lvl
		main.world.set_tide(mini(lvl, 6), animate)


# ------------------------------------------------------------------ per frame
func update(dt: float):
	if not started:
		return
	var N = sess.night
	var p: Vector3 = main.player.body.position
	if on_seawall and p.z < -3.0:
		on_seawall = false
	if wave != null:
		wave.t -= dt
		if wave.t <= 0.0:
			surge.visible = false
			set_surge_collision(false)
			wave.t = 0.0
	if busy or N == null:
		return
	if N.status == "walking":
		var f := int(N.fork)
		walk_side = ""
		for s in ["L", "R"]:
			var q := locate(f, s, p)
			if q.dist < 1.2 and p.y > -0.3:
				var fr: float = q.frac
				if prev_frac[s] >= 0.0 and prev_frac[s] < 0.5 and fr >= 0.5 and fr - prev_frac[s] < 0.3:
					prev_frac = {"L": -1.0, "R": -1.0}
					commit(s)
					return
				prev_frac[s] = fr
				walk_side = s
				walk_frac = fr
			else:
				prev_frac[s] = -1.0
		# the displayed clock: the core's time, interpolated by how far along the path she is
		if walk_side != "":
			disp_t = float(N.t) + walk_frac * float(C.LEVEL[f][walk_side].min)
		elif last_m != null and int(last_m.fork) == f - 1 and not last_m.caught:
			var q := locate(f - 1, last_m.side, p)
			disp_t = float(last_m.t0) + clampf(q.frac, 0.0, 1.0) * (float(last_m.t1) - float(last_m.t0)) if q.dist < 1.2 else float(N.t)
		else:
			disp_t = float(N.t)
		wave_input(dt)
	elif N.status == "shore" and not landed:
		var q2 := locate(14, last_m.side, p) if last_m != null else {"frac": 1.0, "dist": 99.0}
		disp_t = float(last_m.t0) + clampf(q2.frac, 0.0, 1.0) * (float(last_m.t1) - float(last_m.t0)) if q2.dist < 1.2 else float(N.t)
		if hub_at(p) == 16 or p.z < float(main.L.anchors.landing[2]):
			land()
	# fell into the sea: back onto the hub she is heading for, gently
	if p.y < -0.45 and p.z < 0.0 and p.z > float(main.L.meta.reef_z[1]) and not busy:
		rescue()


func clock_text() -> String:
	if on_seawall and sess.night != null and int(sess.night.idx) == 0 and sess.moves.size() == 0:
		return S.clock
	return C.hm(int(floor(disp_t + 0.0001)))


func hud():
	var N = sess.night
	if N == null:
		return
	var W := float(C.P.WINDOW)
	main.hud.reef_status(clock_text(), N.date, R.hud.window, disp_t / W, int(W / 6.0), R.hud.seen % int(N.seen), int(N.seen), int(C.P.SEEN))


# ------------------------------------------------------------------ the step
func commit(side: String):
	var N = sess.night
	var f := int(N.fork)
	var how := "self"
	if wave != null and int(wave.fork) == f and wave.side == side:
		how = "wave"
	var m = C.move(sess, side, how)
	if m == null:
		return
	last_m = m
	wave = null
	surge.visible = false
	set_surge_collision(false)
	main.sfx.cue("commit")
	if m.caught:
		intercept(m)
		return
	for s in ["L", "R"]:
		main.world.set_half(f, s, "a", false, true)
	if not commit_said:
		commit_said = true
		main.runner.now([["sys", R.commit.sink, 4]])
	update_tide()
	place_patroller()
	if sess.revealed:
		update_signs()
	if m.get("seenNow", false):
		main.sfx.cue("sus")
	after_step()


func after_step():
	var N = sess.night
	match String(N.status):
		"seen":
			end_night("seen")
		"home":
			end_night("predicted" if last_m != null and last_m.caught else "tide")
		"shore":
			main.world.set_tide(int(float(N.t) / 6.0))


func end_night(kind: String):
	busy = true
	main.player.frozen = true
	main.robots.patroller_at(null)
	# the tide comes back over the treads
	main.world.set_tide(7, true)
	await get_tree().create_timer(1.6 if not main.testing else 0.05).timeout
	main.player.frozen = false
	main.fail(kind)


## R on the fail card: another night, same session (the predictor remembers).
func retry():
	start_night()
	var sp: Vector3 = main.anchor("spawn_seawall")
	main.player.place(sp, 0.0)
	main.world.snap_mood(sp)
	main.runner.now([["sys", R.notebook.nights % sess.night.date, 4]])


# ------------------------------------------------------------------ intercept
func intercept(m: Dictionary):
	busy = true
	main.player.frozen = true
	main.codex_event("intercept")
	var f := int(m.fork)
	main.robots.patroller_at("out", f, m.side)
	main.sfx.cue("engage")
	var who: String = R.intercept.who
	var steps := []
	for l in ReefText.basis_lines(C, sess, m):
		steps.append(["npc", who, l])
	if not o3_first_done:
		o3_first_done = true
		steps.append_array(R.intercept.o3_first)
	main.runner.now(steps, {}, func(): main.dialogue.ask(R.intercept.options, float(R.intercept.timeout), R.intercept.on_timeout, func(o, _to): intercept_reply(m, o)))


func intercept_reply(m: Dictionary, o: Dictionary):
	var vars := {
		"basis_count": ReefText.basis_count(C, sess, m),
		"commit_time": commit_time(m),
		"conf": "%.2f" % float(m.conf),
		"threshold": "%.2f" % float(m.th) if m.th != null else "",
	}
	main.dialogue.apply_sets(o.get("sets", {}))
	main.dialogue.choices.append(["intercept", "", o.id, R.intercept.options.find(o)])
	if o.get("notebook", false):
		robot_notes.append(robot_count_line(m))
	var reply: Array = o.reply
	if sess.revealed and o.has("reply_revealed"):
		reply = o.reply_revealed
	main.runner.now(reply, vars, func(): send_back(m))


func robot_count_line(m: Dictionary) -> String:
	var b: Dictionary = C.basis(sess, m)
	if b.has("labels") and int(b.n) > 0:
		return R.notebook.robot_count % [b.labels[0], int(b.k), b.labels[1], int(b.n) - int(b.k)]
	return ReefText.basis_count(C, sess, m)


func send_back(m: Dictionary):
	var tw = main.hud.fade_to(1.0, 0.8 if not main.testing else 0.01)
	await tw.finished
	main.robots.patroller_at(null)
	var N = sess.night
	var start_hub := int(N.fork) + 1
	sync_halves(false)
	var hp := hub_pos(start_hub)
	main.player.place(hp + Vector3(0, 0.05, 0.8), 0.0)
	prev_frac = {"L": -1.0, "R": -1.0}
	disp_t = float(N.t)
	update_tide(false)
	place_patroller()
	await get_tree().create_timer(0.5 if not main.testing else 0.01).timeout
	main.hud.fade_to(0.0, 0.8 if not main.testing else 0.01)
	main.player.frozen = false
	busy = false
	after_step()


func commit_time(m: Dictionary) -> String:
	var U: Dictionary = S.ui
	match String(m.get("commitHow", m.get("how", ""))):
		"pre":
			return U.commit_pre
		"back":
			return U.commit_back % C.hm(int(m.get("committedAt", m.get("at", 0))))
	return U.commit_at % C.hm(int(m.get("committedAt", m.get("at", 0))))


# ------------------------------------------------------------------ thermal on a hub
func on_thermal(on: bool):
	if not on or not walking() or busy:
		return
	var N = sess.night
	var h := hub_at(main.player.body.position)
	if h != int(N.fork) + 1 or heat_used.has(h):
		return
	heat_used[h] = true
	var r = C.heat(sess)
	if r == null:
		return
	var steps := [["sys", R.heat.seen, 4]]
	if r.ended:
		main.runner.now(steps)
		end_night("seen")
		return
	if r.station:
		if r.robot != null:
			steps.append(["sys", R.heat.robot, 5])
			main.codex_event("reef_station_heat")
		else:
			steps.append(["sys", R.heat.station_empty, 5])
	else:
		steps.append(["sys", R.heat.not_station, 5])
	main.runner.now(steps)


# ------------------------------------------------------------------ 看浪
func can_wave() -> bool:
	if not walking() or busy or wave != null:
		return false
	return hub_at(main.player.body.position) == int(sess.night.fork) + 1


func wave_input(dt: float):
	if not can_wave():
		wave_hold = 0.0
		return
	if Input.is_key_pressed(KEY_K) and not main.player.frozen:
		if wave_hold == 0.0:
			main.runner.now([["sys", R.wave.watching, 3]])
		wave_hold += dt
		main.hud.progress(wave_hold / 3.0, Color("b4e6f0"))
		if wave_hold >= 3.0:
			wave_hold = 0.0
			main.hud.progress(-1.0)
			do_wave(random_side())
	elif wave_hold > 0.0:
		wave_hold = 0.0
		main.hud.progress(-1.0)


## The system's cryptographic random source: one bit.
func random_side() -> String:
	var b := Crypto.new().generate_random_bytes(1)
	return "L" if (b[0] & 1) == 0 else "R"


func do_wave(side: String):
	var f := int(sess.night.fork)
	wave = {"fork": f, "side": side, "t": 20.0}
	var other := "R" if side == "L" else "L"
	var mouth := point_on(f, other, 0.12)
	surge.position = mouth
	var nxt := point_on(f, other, 0.2)
	surge.rotation.y = atan2(nxt.x - mouth.x, nxt.z - mouth.z)
	surge.visible = true
	set_surge_collision(true)
	main.sfx.cue("wave")
	main.runner.now([["sys", R.wave.left if side == "L" else R.wave.right, 4], ["yao", R.wave.yao]])


func build_surge():
	surge = Node3D.new()
	surge.visible = false
	main.add_child(surge)
	var foam := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(2.4, 1.2, 1.6)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.85, 0.88, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(0.3, 0.6, 0.65)
	m.emission_energy_multiplier = 0.4
	b.material = m
	foam.mesh = b
	foam.position.y = 0.4
	foam.set_meta("temp", 30.2)
	surge.add_child(foam)
	var body := StaticBody3D.new()
	body.name = "surge_body"
	surge.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.6, 3.0, 1.0)
	cs.shape = bs
	cs.position.y = 1.0
	body.add_child(cs)


func set_surge_collision(on: bool):
	var body: StaticBody3D = surge.get_node("surge_body")
	body.collision_layer = 1 if on else 0
	(body.get_child(0) as CollisionShape3D).disabled = not on


# ------------------------------------------------------------------ notebook & console
func notebook_blocks() -> Array:
	var NB: Dictionary = R.notebook
	var out := []
	var N = sess.night
	if walking() and not landed:
		var f := int(N.fork)
		var nb: Dictionary = C.notebook(sess.moves, f)
		if int(nb.total) == 0:
			out.append([NB.none])
		else:
			out.append([NB.count % [nb.desc, nb.labels[0], int(nb.a), nb.labels[1], int(nb.b)]])
		if C.is_station(f):
			var sr: Dictionary = C.station_record(sess.moves, f)
			if int(sr.total) == 0:
				out.append([NB.station_none, Color(0.45, 0.3, 0.1)])
			else:
				out.append([NB.station % [sr.labels[0], int(sr.a), sr.labels[1], int(sr.b)], Color(0.45, 0.3, 0.1)])
	for l in robot_notes:
		out.append([l, Color(0.2, 0.28, 0.4)])
	for n in sess.nights:
		out.append([NB.nights % n.date, Color(0.3, 0.3, 0.3)])
	if sess.nights.size() > 1:
		out.append([NB.unknown_hand, Color(0.4, 0.25, 0.2)])
	return out


func console_rows() -> Array:
	var CS: Dictionary = R.console
	var rows := []
	var N = sess.night
	var rate: Dictionary = C.match_rate(sess.log)
	for m in sess.log:
		if int(m.night) != int(N.idx) or int(m.fork) >= int(C.P.FORKS):
			continue
		var t := commit_time(m)
		if m.pred == null:
			rows.append(CS.row_none % [t, int(m.fork) + 1, ReefText.side_name(m.side)])
		else:
			var conf: String = ("%.2f" % float(m.conf)) if rate.show else S.ui.conf_hidden
			rows.append(CS.row % [t, int(m.fork) + 1, ReefText.side_name(m.pred), conf, ReefText.side_name(m.side)])
	return rows


func console_summary() -> String:
	return R.console.sum % ReefText.rate_text(C, sess.log)


func open_console():
	main.hud.screen(R.console.name, console_rows(), console_summary())
	main.codex_event("reef_console")
	if not console_said:
		console_said = true
		var steps := []
		for l in R.console.yao:
			steps.append(["yao", l])
		for l in R.console.o3:
			steps.append(["o3", l])
		main.runner.now(steps)


# ------------------------------------------------------------------ landing / rescue
func land():
	landed = true
	main.hud.reef_show(false)
	main.robots.patroller_at(null)
	main.runner.now(R.landing, {"t_end": C.hm(int(sess.night.t))})
	main.on_landed()


func rescue():
	busy = true
	var tw = main.hud.fade_to(1.0, 0.4 if not main.testing else 0.01)
	await tw.finished
	var N = sess.night
	var h := clampi(int(N.fork) + 1, 1, 16) if N != null and N.status == "walking" else 16
	main.player.place(hub_pos(h) + Vector3(0, 0.05, 0.6), 0.0)
	prev_frac = {"L": -1.0, "R": -1.0}
	main.hud.fade_to(0.0, 0.5 if not main.testing else 0.01)
	busy = false
