extends Node3D
## Robots never hurt you: they notice, they care, they escort you home. The security quadruped in the turbine hall
## runs the author's Chapter 0 state machine (robots.gd: view cone, line of sight, detection bar, engage, escort).
## If she registered as a visitor it treats her as one: never escalates, says its `visitor` line once.
## The reef patroller, the crab R-14, the guide and Cheng Yao are actors placed by other modules.
## Eye lights are cyan / amber / pink only.

const EYE_CYAN := Color("52e3ff")
const EYE_AMBER := Color("ffb347")
const EYE_PINK := Color("ff6fa8")

var main
var list: Array = []
var escort = null
var grace := 0.0
var blockers: Array[AABB] = []
var dog: Robot
var patroller: Node3D
var patroller_eye: StandardMaterial3D
var patroller_light: OmniLight3D
var patroller_module: MeshInstance3D
var crab: Node3D
var crab_lamp: OmniLight3D
var crab_mode := "loop"
var crab_t := 0.0
var crab_path: Array = []
var guide: Node3D
var cheng: Node3D
var care: Node3D


class Robot extends Node3D:
	const EYE := {
		"patrol": Color("52e3ff"), "think": Color("52e3ff"), "suspicious": Color("ffb347"),
		"search": Color("ffb347"), "engage": Color("ff6fa8"), "escort": Color("ff6fa8"),
	}

	static func ang_diff(a: float, b: float) -> float:
		return wrapf(a - b, -PI, PI)

	var sys
	var type: String
	var cfg: Dictionary
	var rname: String
	var path: Array = []
	var head := Node3D.new()
	var eye_mat := StandardMaterial3D.new()
	var eye_light := OmniLight3D.new()
	var hot: Array = []
	var pos := Vector3.ZERO
	var last_known := Vector3.ZERO
	var target := Vector3.ZERO
	var yaw := 0.0
	var wp := 0
	var state := "patrol"
	var wait := 0.0
	var det := 0.0
	var spike := 0.0
	var unseen := 99.0
	var t := 0.0
	var stuck := 0.0
	var detour := 0.0
	var detour_dir := 1.0
	var search_t := 0.0
	var seeing := false
	var see_dist := 0.0
	var line_t := 0.0
	var visitor_said := false
	var seen_once := false
	var floor_y := 0.0
	# 北岸 2.0: the ticket bus drives these (scripts/bots.gd)
	var rid := ""
	var kind := "dog"             # dog / care / cleaner / cart
	var segs: Array = []          # its nav graph's segments (the leash: it never leaves them)
	var job = null                # the ticket it serves
	var route: Array = []         # Vector3 points to walk for the job
	var ri := 0
	var phase := ""               # go / work / blocked / hold / search / home
	var phase_t := 0.0
	var halt := false             # stopped (a locked door across its line, a trolley in its lane)
	var busy_said := false
	var screen: Label3D

	func reset():
		var p0 = path[0]
		pos = Vector3(p0.x, floor_y, p0.z)
		yaw = 0.0
		wp = 1 if path.size() > 1 else 0
		state = "patrol"
		wait = 0.0
		det = 0.0
		spike = 0.0
		unseen = 99.0
		t = 0.0
		stuck = 0.0
		detour = 0.0
		search_t = 0.0
		seeing = false
		line_t = 0.0
		job = null
		phase = ""
		route = []
		halt = false
		apply()

	func can_see(m) -> bool:
		var p: Vector3 = m.player.body.position
		if absf(p.y - floor_y) > 3.0:
			return false
		if m.systems != null and not m.systems.may_see(self):
			return false
		var tx := p.x - pos.x
		var tz := p.z - pos.z
		var dist := Vector2(tx, tz).length()
		if dist > float(cfg.range):
			return false
		var ang := absf(ang_diff(atan2(tx, tz), yaw))
		if ang > deg_to_rad(float(cfg.fov)) * 0.5 and dist > 1.6:
			return false
		var eye := Vector3(pos.x, floor_y + float(cfg.eye), pos.z)
		if m.segment_blocked(eye, m.player.eye_pos()) and m.segment_blocked(eye, m.player.chest_pos()):
			return false
		see_dist = dist
		return true

	func tick(dt: float, m, active: bool):
		t += dt
		line_t = maxf(0.0, line_t - dt)
		seeing = active and can_see(m)
		var visitor: bool = m.flags.get("ch8_registered", false)
		if seeing and not seen_once:
			seen_once = true
			m.on_robot_seen(self)
		var busy_job: bool = job != null and m.systems != null and m.systems.bus.busy(int(job.priority))
		if visitor:
			# a registered visitor: it knows where she is, so it never needs to look harder
			det = 0.0
			if seeing and not visitor_said and kind == "dog":
				visitor_said = true
				m.robot_line(self, "visitor")
			if seeing and m.systems != null:
				m.systems.seen_registered(self)
			if state != "patrol" and state != "think":
				state = "patrol"
		elif seeing and busy_job:
			# busy robots queue her: no engaging, a care visit about her is opened for later
			det = 0.0
			m.systems.busy_seen(self)
		elif seeing:
			unseen = 0.0
			last_known = m.player.body.position
			var rate: float = float(cfg.detect) * (0.3 + 1.5 * (1.0 - see_dist / float(cfg.range)))
			if m.player.crouching:
				rate *= 0.45
			if m.player.sprinting:
				rate *= 1.35
			if state == "engage" or state == "escort":
				rate *= 2.0
			det = minf(1.2, det + rate * dt)
		else:
			unseen += dt
			if unseen > 1.2 and state != "engage" and state != "escort":
				det = maxf(0.0, det - 0.18 * dt)
		if seeing and det > 0.7 and det < 1.0 and state != "engage" and state != "escort":
			spike = maxf(spike, (det - 0.7) / 0.3)
		spike = maxf(0.0, spike - dt * 1.4)
		if (state == "patrol" or state == "think") and det > 0.4:
			state = "suspicious"
		if (job != null or phase == "home") and (state == "patrol" or state == "think"):
			sys.main.bots.job_step(self, dt)
			apply()
			return
		if halt and (state == "patrol" or state == "think"):
			apply()
			return
		match state:
			"patrol":
				var w = path[wp]
				target = Vector3(w.x, floor_y, w.z)
				if move_to(target, float(cfg.speed), dt):
					state = "think"
					wait = float(cfg.pause)
			"think":
				wait -= dt
				var w = path[wp]
				if w.has("look"):
					turn_to(w.look, dt, 1.5)
				if wait < 0.6:
					spike = maxf(spike, 0.85)
				if wait <= 0.0:
					wp = (wp + 1) % path.size()
					state = "patrol"
			"suspicious":
				turn_to(atan2(last_known.x - pos.x, last_known.z - pos.z), dt, 3.5)
				if det >= 1.0:
					on_full(m)
				elif det < 0.15:
					state = "patrol"
				elif not seeing and unseen > 2.5:
					investigate(last_known)
			"search":
				if search_t == 0.0:
					if move_to(target, float(cfg.speed) * 1.6, dt, 1.0):
						search_t = 0.001
				else:
					search_t += dt
					yaw += dt * 1.4 * sin(search_t * 0.9 + 1.0)
					if search_t > 5.0:
						state = "patrol"
				if det >= 1.0:
					on_full(m)
				elif seeing and det > 0.4:
					state = "suspicious"
			"engage":
				var tgt: Vector3 = on_leash(m.player.body.position if seeing else last_known)
				target = Vector3(tgt.x, floor_y, tgt.z)
				move_to(target, float(cfg.engage_speed), dt, 1.2)
				var p: Vector3 = m.player.body.position
				var d := Vector2(p.x - pos.x, p.z - pos.z).length()
				if seeing and d < 1.9:
					sys.start_escort(self)
				elif unseen > 4.0:
					investigate(last_known)
					det = 0.6
				elif seeing and line_t <= 0.0 and fmod(t, 5.0) < dt:
					m.robot_line(self, "chase")
			"escort":
				var p: Vector3 = on_leash(m.player.body.position)
				target = Vector3(p.x, floor_y, p.z)
				move_to(target, float(cfg.engage_speed), dt, 1.4)
		apply()

	## Its weakness (robots.json): it cannot leave its patrol line. Any point it wants to reach is pulled back to
	## within `leash` metres of the line.
	func on_leash(p: Vector3) -> Vector3:
		var leash := float(cfg.get("leash", 1e9))
		var best := Vector3.ZERO
		var bd := INF
		if not segs.is_empty():
			for sg in segs:
				var a: Vector3 = sg[0]
				var ab: Vector3 = sg[1] - a
				var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				var q := a + ab * tt
				var dd := Vector2(p.x - q.x, p.z - q.z).length()
				if dd < bd:
					bd = dd
					best = Vector3(q.x, floor_y, q.z)
			if bd <= leash:
				return Vector3(p.x, floor_y, p.z)
			return best + Vector3(p.x - best.x, 0, p.z - best.z).normalized() * leash
		for i in path.size():
			var a := Vector3(path[i].x, floor_y, path[i].z)
			var b := Vector3(path[(i + 1) % path.size()].x, floor_y, path[(i + 1) % path.size()].z)
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var q := a + ab * t
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < bd:
				bd = d
				best = q
		if bd <= leash:
			return Vector3(p.x, floor_y, p.z)
		var dir := Vector3(p.x - best.x, 0, p.z - best.z).normalized()
		return best + dir * leash

	func investigate(p: Vector3):
		p = on_leash(p)
		target = Vector3(p.x, floor_y, p.z)
		state = "search"
		search_t = 0.0

	func on_full(m):
		if kind == "cleaner" or kind == "cart":
			det = 0.0
			if m.systems != null:
				m.systems.report_seen(self)
			return
		if state != "engage":
			state = "engage"
			spike = 1.0
			m.robot_line(self, "engage")

	func turn_to(want: float, dt: float, rate := 3.0):
		var d := ang_diff(want, yaw)
		yaw += signf(d) * minf(absf(d), rate * dt)

	func move_to(tg: Vector3, speed: float, dt: float, stop := 0.4) -> bool:
		var dx := tg.x - pos.x
		var dz := tg.z - pos.z
		var dist := Vector2(dx, dz).length()
		if dist < stop:
			return true
		var want := atan2(dx, dz)
		if detour > 0.0:
			detour -= dt
			want += detour_dir * 1.1
		turn_to(want, dt, 3.2)
		var diff := absf(ang_diff(want, yaw))
		var k := 1.0 if diff < 0.5 else (0.35 if diff < 1.3 else 0.0)
		var step := minf(dist, speed * k * dt)
		if step > 0.0:
			var moved := slide(sin(yaw) * step, cos(yaw) * step)
			if moved < step * 0.3:
				stuck += dt
				if stuck > 0.5:
					detour = 0.9
					detour_dir = -1.0 if int(t * 7.0) % 2 == 0 else 1.0
					stuck = 0.0
			else:
				stuck = 0.0
		return false

	func slide(dx: float, dz: float) -> float:
		var o := pos
		pos.x += dx
		resolve(0, dx)
		pos.z += dz
		resolve(2, dz)
		return Vector2(pos.x - o.x, pos.z - o.z).length()

	func resolve(axis: int, d: float):
		var r: float = float(cfg.r)
		for c in sys.blockers:
			var mn: Vector3 = c.position
			var mx: Vector3 = c.end
			if mn.x < pos.x + r and mx.x > pos.x - r and mn.z < pos.z + r and mx.z > pos.z - r:
				pos[axis] = (mn[axis] - r - 0.001) if d > 0.0 else (mx[axis] + r + 0.001)

	func apply():
		position = pos
		rotation.y = yaw
		var c: Color = EYE[state]
		if screen != null:
			screen.text = sys.main.bots.screen_text(self)
		eye_mat.albedo_color = c
		eye_mat.emission = c
		eye_mat.emission_energy_multiplier = 1.6 + spike * 2.5
		eye_light.light_color = c
		eye_light.light_energy = 0.3 + spike * 0.6
		if sys.main.thermal != null:
			for h in hot:
				sys.main.thermal.set_temp(h[0], h[1] + spike * 34.0)


# ---------------- setup ----------------
func setup(m):
	main = m
	var g := float(m.L.meta.ground_y)
	for c in m.world.colliders:
		if c.end.y >= g + 0.3 and c.position.y <= g + 1.4 and c.position.y > -0.5:
			blockers.append(c)
	var R: Dictionary = m.L.robots
	dog = Robot.new()
	dog.sys = self
	dog.type = "dog"
	dog.cfg = R.dog.cfg
	dog.rname = codex_name("dog")
	dog.floor_y = g
	for p in R.dog.path:
		var w := {"x": float(p[0]), "z": float(p[1])}
		if p.size() > 2:
			w.look = float(p[2])
		dog.path.append(w)
	build_dog(dog)
	add_child(dog)
	list.append(dog)
	dog.reset()
	build_patroller()
	build_crab()
	build_guide()
	build_cheng()
	build_care()


func codex_name(id: String) -> String:
	for e in main.S.codex.entries:
		if e.id == id:
			return e.name
	return id


func mat(c: Color, rough := 0.5, metal := 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func part(parent: Node3D, mesh: PrimitiveMesh, material: Material, p: Vector3, temp: float, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = material
	mi.mesh = mesh
	mi.position = p
	mi.rotation = rot
	mi.set_meta("temp", temp)
	mi.set_meta("dyn", true)
	parent.add_child(mi)
	return mi

func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func cyl(top: float, bottom: float, h: float, seg := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c

func capsule(radius: float, length: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = length + radius * 2.0
	return c

func sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	return s

func eye_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.6
	return m


## Security quadruped, eye height 0.8 m (from the author's model).
func build_dog(r: Robot):
	r.add_child(r.head)
	r.eye_mat.emission_enabled = true
	r.eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.eye_light.omni_range = 2.6
	r.head.add_child(r.eye_light)
	part(r, box(0.42, 0.28, 0.95), mat(Color("2c3138"), 0.45, 0.5), Vector3(0, 0.62, 0), 39)
	part(r, box(0.3, 0.06, 0.6), mat(Color("ffb347"), 0.6, 0.1), Vector3(0, 0.78, -0.05), 34)
	for xz in [[-0.2, 0.35], [0.2, 0.35], [-0.2, -0.35], [0.2, -0.35]]:
		part(r, box(0.08, 0.5, 0.1), mat(Color("3a3f47"), 0.5, 0.5), Vector3(xz[0], 0.25, xz[1]), 35)
	r.head.position = Vector3(0, 0.8, 0.55)
	r.hot.append([part(r.head, box(0.32, 0.18, 0.26), mat(Color("1d2026"), 0.4, 0.5), Vector3.ZERO, 38), 38.0])
	r.hot.append([part(r.head, box(0.26, 0.04, 0.02), r.eye_mat, Vector3(0, 0.02, 0.135), 38), 38.0])
	r.eye_light.position = Vector3(0, 0.02, 0.3)


## The soft humanoid used for the reef patroller and the care robot behind the door (eye height 1.44 m).
func humanoid(eye_on: bool) -> Dictionary:
	var n := Node3D.new()
	part(n, cyl(0.34, 0.4, 0.28), mat(Color("23262d")), Vector3(0, 0.14, 0), 33)
	part(n, capsule(0.26, 0.5), mat(Color("e9edf2"), 0.35, 0.05), Vector3(0, 0.82, 0), 33)
	for s in [-1.0, 1.0]:
		part(n, capsule(0.06, 0.42), mat(Color("d5dae0"), 0.4, 0.05), Vector3(s * 0.34, 0.86, 0.03), 32, Vector3(0, 0, s * 0.12))
	var head := Node3D.new()
	head.position.y = 1.42
	n.add_child(head)
	var module := part(head, sphere(0.21), mat(Color("f4f6f8"), 0.3, 0.05), Vector3.ZERO, 37)
	var em := eye_material(EYE_CYAN)
	var eye := part(head, box(0.28, 0.06, 0.04), em, Vector3(0, 0.02, 0.19), 37)
	var l := OmniLight3D.new()
	l.omni_range = 2.6
	l.light_energy = 0.3
	l.light_color = EYE_CYAN
	l.position = Vector3(0, 0.02, 0.35)
	head.add_child(l)
	if not eye_on:
		em.albedo_color = Color(0.05, 0.06, 0.07)
		em.emission_energy_multiplier = 0.0
		l.visible = false
	return {"node": n, "eye": em, "light": l, "module": module, "eye_mesh": eye}


func build_patroller():
	var h := humanoid(false)
	patroller = h.node
	patroller_eye = h.eye
	patroller_light = h.light
	patroller_module = h.module
	patroller.visible = false
	patroller.name = "patroller"
	add_child(patroller)


## Hide behind the column of fork f, side, eye off; or step out onto the path, eye cyan.
func patroller_at(where, f := -1, side := ""):
	if where == null:
		patroller.visible = false
		patroller.set_meta("fork", -1)
		return
	patroller.visible = true
	patroller.set_meta("fork", f)
	patroller.set_meta("side", side)
	var col = main.world.columns.get("%d:%s" % [f, side])
	var p: Vector3 = col.hide if where == "hide" else col.step_out
	patroller.position = p
	var hub := Vector3(0, p.y, p.z + 6.0)
	var look: Vector3 = main.player.body.position if where == "out" else hub
	patroller.rotation.y = atan2(look.x - p.x, look.z - p.z)
	set_patroller_eye(where == "out")


func set_patroller_eye(on: bool):
	patroller_eye.albedo_color = EYE_CYAN if on else Color(0.05, 0.06, 0.07)
	patroller_eye.emission = EYE_CYAN
	patroller_eye.emission_energy_multiplier = 1.8 if on else 0.0
	patroller_light.visible = on


## R-14: low, carved shell with a small screen and a claw lamp (cyan).
func build_crab():
	crab = Node3D.new()
	crab.name = "crab"
	var shell_m := mat(Color(0.36, 0.37, 0.34), 0.7, 0.2)
	part(crab, sphere(0.42), shell_m, Vector3(0, 0.28, 0), 33)
	crab.get_child(0).scale = Vector3(1.0, 0.45, 1.2)
	for s in [-1.0, 1.0]:
		for k in 3:
			var z := -0.25 + k * 0.25
			part(crab, box(0.36, 0.04, 0.04), mat(Color(0.2, 0.2, 0.19), 0.6, 0.5), Vector3(s * 0.45, 0.16, z), 31, Vector3(0, 0, s * 0.5))
	var scr := part(crab, box(0.22, 0.1, 0.01), eye_material(EYE_CYAN), Vector3(0, 0.36, 0.45), 35, Vector3(-0.4, 0, 0))
	scr.name = "screen"
	var claw := part(crab, box(0.07, 0.07, 0.3), mat(Color(0.28, 0.28, 0.26), 0.6, 0.4), Vector3(0.32, 0.25, 0.5), 32)
	crab_lamp = OmniLight3D.new()
	crab_lamp.light_color = EYE_CYAN
	crab_lamp.light_energy = 1.2
	crab_lamp.omni_range = 4.5
	crab_lamp.position = Vector3(0.32, 0.3, 0.75)
	crab_lamp.visible = false
	crab.add_child(crab_lamp)
	part(crab, sphere(0.03), eye_material(EYE_CYAN), Vector3(0.32, 0.27, 0.66), 34)
	add_child(crab)
	var a: Vector3 = main.anchor("crab_r14")
	var b: Vector3 = main.anchor("crab_boat")
	# its schedule: the path mouth -> along the v7 path -> the spur -> the boat, and back (~60 s round trip)
	var v7: Dictionary = main.path_data(6, "R")
	crab_path = [a]
	var pts: Array = v7.pts
	var n := pts.size()
	for i in range(int(n * 0.1), int(n * 0.56)):
		crab_path.append(main.world.v3(pts[i]))
	for sp in main.L.reef.spur:
		crab_path.append(main.world.v3(sp))
	crab_path.append(b)
	crab.position = a
	crab_mode = "loop"


func crab_follow(on: bool):
	crab_mode = "lead" if on else "loop"
	crab_lamp.visible = on


func tick_crab(dt: float):
	if crab_path.size() < 2:
		return
	var total := 0.0
	var seg := []
	for i in crab_path.size() - 1:
		var d: float = crab_path[i].distance_to(crab_path[i + 1])
		seg.append(d)
		total += d
	var s := 0.0
	if crab_mode == "lead":
		# walks a few metres ahead of her onto the spur, then waits at the boat
		var p: Vector3 = main.player.body.position
		var best := 0.0
		var bd := INF
		var acc := 0.0
		for i in seg.size():
			for k in 6:
				var q: Vector3 = crab_path[i].lerp(crab_path[i + 1], k / 6.0)
				var dd := q.distance_to(p)
				if dd < bd:
					bd = dd
					best = acc + seg[i] * k / 6.0
			acc += seg[i]
		var want := minf(total, best + 4.0) if bd < 6.0 else crab_t
		crab_t = move_toward(crab_t, want, dt * 1.2)
		s = crab_t
	elif crab_mode == "hold":
		s = crab_t
	else:
		crab_t += dt
		var period := 60.0
		var u := fmod(crab_t, period) / period
		var pingpong := u * 2.0 if u < 0.5 else (1.0 - u) * 2.0
		s = pingpong * total
	var acc2 := 0.0
	for i in seg.size():
		if s <= acc2 + seg[i] or i == seg.size() - 1:
			var k := clampf((s - acc2) / maxf(0.001, seg[i]), 0.0, 1.0)
			var a: Vector3 = crab_path[i]
			var b: Vector3 = crab_path[i + 1]
			var q := a.lerp(b, k)
			crab.position = q + Vector3(0, sin(crab_t * 9.0) * 0.01, 0)
			if a.distance_to(b) > 0.01:
				var target_yaw := atan2(b.x - a.x, b.z - a.z)
				crab.rotation.y = lerp_angle(crab.rotation.y, target_yaw, dt * 4.0)
			break
		acc2 += seg[i]


## A low-poly body (no skeleton): head about 1/7.5 of the height on a neck pivot, shoulders, tapered limbs made of
## 6-sided prisms, hands and feet. `pose`: knee (bend of the right knee), arms (outward angle), lean, arm_fwd.
## Facing +Z. The head pivot is stored as meta "head" so the idle code can turn it. Parts carry 热读 temperatures.
func limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, m: Material, temp: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = a.distance_to(b)
	c.radial_segments = 6
	c.rings = 1
	var mi := part(parent, c, m, (a + b) * 0.5, temp)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y)).orthonormalized()
	return mi


func person(cloth: Color, skin: Color, h := 1.72, pose := {}, temps := {"skin": 34.5, "cloth": 31.0}, pants := Color(-1, 0, 0)) -> Node3D:
	var n := Node3D.new()
	var k := h / 1.72
	var cm := mat(cloth, 0.65, 0.0)
	var sm := mat(skin, 0.55, 0.0)
	var pm := mat(cloth.darkened(0.25) if pants.r < 0.0 else pants, 0.7, 0.0)
	var shoe := mat(Color(0.07, 0.07, 0.08), 0.5)
	var lean: float = pose.get("lean", 0.0)
	var knee_b: float = pose.get("knee", 0.0)
	var hip_y := 0.9 * k
	for s in [-1.0, 1.0]:
		var bend: float = knee_b if s > 0 else 0.0
		var hip := Vector3(s * 0.095 * k, hip_y, 0)
		var knee := Vector3(s * 0.1 * k, 0.48 * k, bend * 0.12)
		var ankle := Vector3(s * 0.1 * k, 0.07 * k, 0.0)
		limb(n, hip, knee, 0.085 * k, 0.065 * k, pm, temps.cloth)
		limb(n, knee, ankle, 0.06 * k, 0.045 * k, pm, temps.cloth)
		part(n, box(0.1 * k, 0.07 * k, 0.25 * k), shoe, Vector3(s * 0.1 * k, 0.035 * k, 0.05 * k), 30.0)
	var waist := Vector3(0, hip_y + 0.05 * k, 0)
	var chest := Vector3(0, hip_y + 0.48 * k, lean * 0.3)
	limb(n, waist, chest, 0.15 * k, 0.19 * k, cm, temps.cloth).scale = Vector3(1.0, 1.0, 0.65)
	part(n, box(0.3 * k, 0.12 * k, 0.19 * k), pm, Vector3(0, hip_y, 0), temps.cloth)
	# shoulders
	limb(n, Vector3(-0.2 * k, hip_y + 0.5 * k, lean * 0.3), Vector3(0.2 * k, hip_y + 0.5 * k, lean * 0.3), 0.065 * k, 0.065 * k, cm, temps.cloth)
	part(n, cyl(0.045 * k, 0.055 * k, 0.09 * k, 8), sm, Vector3(0, hip_y + 0.6 * k, lean * 0.32), temps.skin)
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, hip_y + 0.64 * k, lean * 0.33)
	n.add_child(head_pivot)
	var hh := h / 7.5
	var head := part(head_pivot, sphere(hh * 0.5), sm, Vector3(0, hh * 0.52, 0.01), temps.skin)
	head.scale = Vector3(0.82, 1.0, 0.92)
	head.mesh.radial_segments = 12
	head.mesh.rings = 8
	n.set_meta("head", head_pivot)
	n.set_meta("hh", hh)
	var arms: float = pose.get("arms", 0.08)
	var fwd: float = pose.get("arm_fwd", 0.0)
	for s in [-1.0, 1.0]:
		var sh := Vector3(s * 0.21 * k, hip_y + 0.49 * k, lean * 0.3)
		var el := sh + Vector3(s * (0.03 + arms * 0.25) * k, -0.29 * k, fwd * 0.1)
		var wr := el + Vector3(s * arms * 0.12 * k, -0.26 * k, fwd * 0.22 + 0.03)
		limb(n, sh, el, 0.055 * k, 0.045 * k, cm, temps.cloth)
		limb(n, el, wr, 0.043 * k, 0.034 * k, cm, temps.cloth)
		part(n, box(0.06 * k, 0.1 * k, 0.035 * k), sm, wr + Vector3(0, -0.05 * k, 0), temps.skin)
	return n


## The guide's soft green chest light (not an eye light).
func chest_light_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.43, 1.0, 0.62)
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 1.2
	return m


## Guide: slim and spotless, a pennant on a mast held in its hand, a soft green light in its chest, eye strip cyan.
func build_guide():
	var white := Color(0.93, 0.95, 0.96)
	guide = person(white, Color(0.86, 0.89, 0.92), 1.8, {"arms": 0.06, "arm_fwd": 0.0}, {"skin": 33.0, "cloth": 33.0}, Color(0.8, 0.83, 0.86))
	guide.scale = Vector3(0.86, 1.0, 0.86)
	guide.name = "guide"
	var head: Node3D = guide.get_meta("head")
	part(head, box(0.15, 0.03, 0.02), eye_material(EYE_CYAN), Vector3(0, 0.15, 0.1), 37)
	var chest := part(guide, sphere(0.045), chest_light_material(), Vector3(0, 1.27, 0.13), 35)
	chest.scale = Vector3(1, 1, 0.4)
	var cl := OmniLight3D.new()
	cl.light_color = Color("6dff9e")
	cl.light_energy = 0.35
	cl.omni_range = 1.8
	cl.position = Vector3(0, 1.27, 0.35)
	guide.add_child(cl)
	part(guide, cyl(0.012, 0.012, 1.9, 6), mat(Color(0.6, 0.6, 0.62), 0.35, 0.8), Vector3(0.3, 1.05, 0.08), 30)
	var pen := part(guide, box(0.012, 0.24, 0.36), mat(Color("3fd27a"), 0.6), Vector3(0.3, 1.88, 0.27), 30)
	pen.rotation.x = 0.08
	var l := OmniLight3D.new()
	l.light_color = EYE_CYAN
	l.light_energy = 0.4
	l.omni_range = 3.0
	l.position = Vector3(0, 1.7, 0.4)
	guide.add_child(l)
	var p: Vector3 = main.anchor("guide_robot")
	guide.position = p
	guide.rotation.y = float(main.L.robots.guide.yaw) - PI
	add_child(guide)


## Cheng Yao beside the podium: white technical wear with a collar line, weight on one leg, hands at his sides;
## two small pale scars behind the ears; two symmetric 39 °C spots at the temples in thermal.
func build_cheng():
	cheng = person(Color(0.9, 0.91, 0.9), Color(0.78, 0.65, 0.55), 1.76, {"knee": 0.14, "arms": 0.1, "lean": -0.02}, {"skin": 34.5, "cloth": 31.0}, Color(0.82, 0.83, 0.82))
	cheng.name = "cheng"
	var head: Node3D = cheng.get_meta("head")
	var hh: float = cheng.get_meta("hh")
	var hair := part(head, sphere(hh * 0.52), mat(Color(0.05, 0.05, 0.05), 0.8), Vector3(0, hh * 0.6, -0.02), 33)
	hair.scale = Vector3(0.84, 0.85, 0.95)
	for s in [-1.0, 1.0]:
		part(head, sphere(0.026), mat(Color(0.78, 0.65, 0.55), 0.6), Vector3(s * 0.095, hh * 0.52, 0.02), 39)
		var scar := part(head, box(0.006, 0.045, 0.012), mat(Color(0.93, 0.86, 0.8), 0.4), Vector3(s * 0.088, hh * 0.45, -0.04), 34)
		scar.rotation.z = s * 0.2
	# collar line and a seam down the jacket
	part(cheng, box(0.26, 0.05, 0.17), mat(Color(0.98, 0.98, 0.97), 0.45), Vector3(0, 1.43, 0.0), 31)
	part(cheng, box(0.012, 0.45, 0.012), mat(Color(0.62, 0.64, 0.66), 0.5), Vector3(0.02, 1.15, 0.115), 31)
	var p: Vector3 = main.anchor("cheng_podium")
	cheng.position = p + Vector3(0, 0.35, 0)
	cheng.rotation.y = atan2(main.anchor("hall_door").x - p.x, main.anchor("hall_door").z - p.z)
	add_child(cheng)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.85, 0.9, 1.0)
	fill.light_energy = 0.7
	fill.omni_range = 4.0
	fill.position = Vector3(0.6, 2.4, 1.2)
	cheng.add_child(fill)


## Idle life for the people: a slow sway, and the head turns toward her when she is near.
func idle(fig: Node3D, t: float, dt: float, base_yaw: float):
	if fig == null:
		return
	fig.rotation.z = sin(t * 0.7 + base_yaw) * 0.012
	var head: Node3D = fig.get_meta("head", null)
	if head == null:
		return
	var p: Vector3 = main.player.body.position
	var want := 0.0
	if fig.global_position.distance_to(p) < 7.0:
		var local := fig.to_local(p)
		want = clampf(atan2(local.x, local.z), -0.7, 0.7)
	head.rotation.y = lerp_angle(head.rotation.y, want, dt * 2.0)


## The care robot behind the committed exit door: eye off, waiting; 37 °C module.
var care_eye: StandardMaterial3D
var care_light: OmniLight3D
func build_care():
	var h := humanoid(false)
	care = h.node
	care_eye = h.eye
	care_light = h.light
	care.name = "care"
	care.visible = false
	add_child(care)


func care_at(side, awake := false):
	if side == null:
		care.visible = false
		return
	var p: Vector3 = main.anchor("care_left" if side == "L" else "care_right")
	var door: Vector3 = main.anchor("exit_left" if side == "L" else "exit_right")
	care.visible = true
	care.position = p
	care.rotation.y = atan2(door.x - p.x, door.z - p.z)
	care_eye.albedo_color = EYE_CYAN if awake else Color(0.05, 0.06, 0.07)
	care_eye.emission = EYE_CYAN
	care_eye.emission_energy_multiplier = 1.8 if awake else 0.0
	care_light.visible = awake


var sight_patrollers: Array = []

func sightseeing():
	for f in main.L.stations:
		var h := humanoid(true)
		var col = main.world.columns["%d:L" % int(f)]
		h.node.position = col.hide
		var hub: Vector3 = main.reef.hub_pos(int(f) + 1)
		h.node.rotation.y = atan2(hub.x - col.hide.x, hub.z - col.hide.z)
		add_child(h.node)
		sight_patrollers.append(h.node)
	care_at("L", false)
	main.thermal.rescan()


# ---------------- system ----------------
func reset():
	escort = null
	for r in list:
		r.reset()
		r.seen_once = false


func max_det() -> float:
	var m := 0.0
	for r in list:
		m = maxf(m, minf(1.0, r.det))
	return m


var idle_t := 0.0

func tick(dt: float, active: bool):
	idle_t += dt
	idle(cheng, idle_t, dt, 0.0)
	idle(guide, idle_t, dt, 1.3)
	tick_crab(dt)
	for r in list:
		r.tick(dt, main, active)
	if escort == null:
		return
	var r: Robot = escort.r
	var p: Vector3 = main.player.body.position
	var d := Vector2(r.pos.x - p.x, r.pos.z - p.z).length()
	escort.t -= dt
	escort.line_t -= dt
	if d > 8.0 and not r.seeing:
		escort.far += dt
	else:
		escort.far = maxf(0.0, escort.far - dt * 0.5)
	if d > 16.0 or escort.far > 2.0:
		escort = null
		r.investigate(p)
		r.det = 0.7
		main.robot_line(r, "lost")
	elif escort.t <= 0.0:
		escort = null
		main.fail(r.cfg.escort)
	elif escort.line_t <= 0.0:
		escort.line_t = 4.5
		main.robot_line(r, "escort_mid")


func release():
	escort = null
	for r in list:
		if r.state == "engage" or r.state == "escort":
			r.investigate(r.last_known)
			r.det = 0.5


func start_escort(r: Robot):
	if escort != null:
		return
	r.state = "escort"
	escort = {"r": r, "t": float(r.cfg.escort_time), "far": 0.0, "line_t": 4.0}
	main.robot_line(r, "escort")
