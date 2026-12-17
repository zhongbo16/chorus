extends Node3D
## Robots are 齐声's eyes. They never hurt you: they notice, they care, they escort you home (AGENTS.md §5.5).
## Perception = view cone + line of sight to head or chest. Before every decision the compute module
## spikes (+34 °C, visible in 热读) — a 0.6 s tell. Port of src/robots.js; numbers come from story/ch0.json.

var main
var types: Dictionary
var list: Array = []
var escort = null          # {r, t, far, line_t}
var blockers: Array[AABB] = []
var thermal_on := false


class Robot extends Node3D:
	const EYE := {
		"patrol": Color("52e3ff"), "think": Color("52e3ff"), "suspicious": Color("ffb347"),
		"search": Color("ffb347"), "engage": Color("ff6fa8"), "escort": Color("ff6fa8"),
	}
	const FAN_A := {"patrol": 0.07, "think": 0.07, "suspicious": 0.13, "search": 0.11, "engage": 0.16, "escort": 0.16}

	static func ang_diff(a: float, b: float) -> float:
		return wrapf(a - b, -PI, PI)

	var sys
	var type: String
	var cfg: Dictionary
	var rname: String
	var path: Array = []
	var sentry := false
	var scan_amp := 0.0
	var base_yaw := 0.0
	var head := Node3D.new()
	var eye_mat := StandardMaterial3D.new()
	var eye_light := OmniLight3D.new()
	var hot: Array = []          # [MeshInstance3D, base °C]
	var fan := MeshInstance3D.new()
	var fan_mat := StandardMaterial3D.new()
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
	var head_off := 0.0
	var t := 0.0
	var cool := 0.0
	var stuck := 0.0
	var detour := 0.0
	var detour_dir := 1.0
	var search_t := 0.0
	var seeing := false
	var see_dist := 0.0
	var line_t := 0.0

	func look_yaw() -> float:
		return yaw + head_off

	func reset():
		var p0 = path[0]
		pos = Vector3(p0.x, 0, p0.z)
		yaw = base_yaw
		wp = 1 if path.size() > 1 else 0
		state = "patrol"
		wait = 0.0
		det = 0.0
		spike = 0.0
		unseen = 99.0
		head_off = 0.0
		t = randf() * 10.0
		cool = 0.0
		stuck = 0.0
		detour = 0.0
		search_t = 0.0
		seeing = false
		line_t = 0.0
		apply()

	func can_see(m) -> bool:
		var p: Vector3 = m.body.position
		var tx := p.x - pos.x
		var tz := p.z - pos.z
		var dist := Vector2(tx, tz).length()
		if dist > cfg.range:
			return false
		var ang := absf(ang_diff(atan2(tx, tz), look_yaw()))
		if ang > deg_to_rad(cfg.fov) * 0.5 and dist > 1.6:
			return false
		var eye := Vector3(pos.x, cfg.eye, pos.z)
		if m.segment_blocked(eye, m.eye_pos()) and m.segment_blocked(eye, m.chest_pos()):
			return false
		see_dist = dist
		return true

	func tick(dt: float, m, active: bool):
		t += dt
		cool = maxf(0.0, cool - dt)
		line_t = maxf(0.0, line_t - dt)
		if sentry and (state == "patrol" or state == "think"):
			head_off = sin(t * 0.5) * scan_amp
		else:
			head_off *= maxf(0.0, 1.0 - dt * 3.0)

		seeing = active and can_see(m)
		if seeing:
			unseen = 0.0
			last_known = m.body.position
			var rate: float = cfg.detect * (0.3 + 1.5 * (1.0 - see_dist / cfg.range))
			if m.crouching:
				rate *= 0.45
			if m.sprinting:
				rate *= 1.35
			if state == "engage" or state == "escort":
				rate *= 2.0
			det = minf(1.2, det + rate * dt)
		else:
			unseen += dt
			if unseen > 1.2 and state != "engage" and state != "escort":
				det = maxf(0.0, det - 0.18 * dt)
		# the compute spike that precedes a decision
		if seeing and det > 0.7 and det < 1.0 and state != "engage" and state != "escort":
			spike = maxf(spike, (det - 0.7) / 0.3)
		spike = maxf(0.0, spike - dt * 1.4)

		if (state == "patrol" or state == "think") and det > 0.4:
			state = "suspicious"
			m.on_suspicious(self)

		match state:
			"patrol":
				if sentry:
					turn_to(base_yaw, dt)
				else:
					var w = path[wp]
					target = Vector3(w.x, 0, w.z)
					if move_to(target, cfg.speed, dt):
						state = "think"
						wait = cfg.pause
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
				elif not seeing and unseen > 2.5 and cfg.escort != "":
					investigate(last_known)
			"search":
				if search_t == 0.0:
					if move_to(target, cfg.speed * 1.6, dt, 1.0):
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
				var tgt: Vector3 = m.body.position if seeing else last_known
				target = Vector3(tgt.x, 0, tgt.z)
				move_to(target, cfg.engage_speed, dt, 1.2)
				var p: Vector3 = m.body.position
				var d := Vector2(p.x - pos.x, p.z - pos.z).length()
				if seeing and d < 1.9 and p.y < 1.6:
					sys.start_escort(self)
				elif unseen > 4.0:
					investigate(last_known)
					det = 0.6
				elif seeing and line_t <= 0.0 and randf() < dt * 0.4:
					m.robot_line(self, "chase")
			"escort":
				var p: Vector3 = m.body.position
				target = Vector3(p.x, 0, p.z)
				move_to(target, cfg.engage_speed, dt, 1.4)
		apply()

	func investigate(p: Vector3):
		target = Vector3(p.x, 0, p.z)
		state = "search"
		search_t = 0.0

	func on_full(m):
		if cfg.escort != "":
			if state != "engage":
				state = "engage"
				spike = 1.0
				m.robot_line(self, "engage")
		elif cool <= 0.0:
			m.report(self)
			cool = 12.0
			det = 0.3
			state = "patrol"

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
					detour_dir = -1.0 if randf() < 0.5 else 1.0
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
		var r: float = cfg.r
		for c in sys.blockers:
			var mn: Vector3 = c.position
			var mx: Vector3 = c.end
			if mn.x < pos.x + r and mx.x > pos.x - r and mn.z < pos.z + r and mx.z > pos.z - r:
				pos[axis] = (mn[axis] - r - 0.001) if d > 0.0 else (mx[axis] + r + 0.001)

	func apply():
		var moving := state == "patrol" or state == "engage" or state == "escort" or (state == "search" and search_t == 0.0)
		position = Vector3(pos.x, (sin(t * 6.0) * 0.01) if (type == "care" and moving) else 0.0, pos.z)
		rotation.y = yaw
		head.rotation.y = head_off
		fan.rotation.y = head_off
		var c: Color = EYE[state]
		eye_mat.albedo_color = c
		eye_mat.emission = c
		eye_mat.emission_energy_multiplier = 1.4 + spike * 2.5
		eye_light.light_color = c
		eye_light.light_energy = 0.25 + spike * 0.6
		fan_mat.albedo_color = Color(c.r, c.g, c.b, FAN_A[state])
		if sys.thermal_on:
			for h in hot:
				var T: float = h[1] + spike * 34.0
				h[0].set_meta("temp_now", T)
				h[0].set_instance_shader_parameter("temp", T)


# ---------------- system ----------------
func setup(m, robots_data: Dictionary, colliders: Array):
	main = m
	types = robots_data.types
	for c in colliders:
		if c.max.y >= 0.3 and c.min.y <= 1.4:
			blockers.append(AABB(Vector3(c.min.x, c.min.y, c.min.z), Vector3(c.max.x - c.min.x, c.max.y - c.min.y, c.max.z - c.min.z)))
	for sp in robots_data.spawns:
		add(sp.type, sp.path, sp)


func add(type: String, path: Array, o: Dictionary) -> Robot:
	var r := Robot.new()
	r.sys = self
	r.type = type
	r.cfg = types[type]
	r.rname = r.cfg.name
	for p in path:
		var w := {"x": float(p[0]), "z": float(p[1])}
		if p.size() > 2:
			w.look = float(p[2])
		r.path.append(w)
	r.sentry = o.get("sentry", false)
	r.scan_amp = o.get("scan", 0.0)
	r.base_yaw = o.get("yaw", 0.0)
	build_model(r)
	r.fan = make_fan(r)
	r.add_child(r.fan)
	add_child(r)
	list.append(r)
	r.reset()
	return r


func mat(c: Color, rough := 0.5, metal := 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func part(parent: Node3D, mesh: PrimitiveMesh, material: Material, p: Vector3, temp: float, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = material   # not material_override: 热读 swaps that and restores it to null
	mi.mesh = mesh
	mi.position = p
	mi.rotation = rot
	mi.set_meta("temp", temp)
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


## Models face +Z (same as the web prototype; rotation.y = yaw).
func build_model(r: Robot):
	r.add_child(r.head)
	r.eye_mat.emission_enabled = true
	r.eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.eye_light.omni_range = 2.6
	r.eye_light.light_energy = 0.25
	r.eye_light.shadow_enabled = false
	r.head.add_child(r.eye_light)
	match r.type:
		"care":
			part(r, cyl(0.34, 0.4, 0.28), mat(Color("23262d")), Vector3(0, 0.14, 0), 40)
			part(r, capsule(0.26, 0.5), mat(Color("e9edf2"), 0.35, 0.05), Vector3(0, 0.82, 0), 33)
			for s in [-1.0, 1.0]:
				part(r, capsule(0.06, 0.42), mat(Color("d5dae0"), 0.4, 0.05), Vector3(s * 0.34, 0.86, 0.03), 32, Vector3(0, 0, s * 0.12))
			r.head.position.y = 1.42
			r.hot.append([part(r.head, sphere(0.21), mat(Color("f4f6f8"), 0.3, 0.05), Vector3.ZERO, 37), 37.0])
			r.hot.append([part(r.head, box(0.28, 0.06, 0.04), r.eye_mat, Vector3(0, 0.02, 0.19), 37), 37.0])
			r.eye_light.position = Vector3(0, 0.02, 0.35)
		"dog":
			part(r, box(0.42, 0.28, 0.95), mat(Color("2c3138"), 0.45, 0.5), Vector3(0, 0.62, 0), 39)
			part(r, box(0.3, 0.06, 0.6), mat(Color("ffb347"), 0.6, 0.1), Vector3(0, 0.78, -0.05), 34)
			for xz in [[-0.2, 0.35], [0.2, 0.35], [-0.2, -0.35], [0.2, -0.35]]:
				part(r, box(0.08, 0.5, 0.1), mat(Color("3a3f47"), 0.5, 0.5), Vector3(xz[0], 0.25, xz[1]), 35)
			r.head.position = Vector3(0, 0.8, 0.55)
			r.hot.append([part(r.head, box(0.32, 0.18, 0.26), mat(Color("1d2026"), 0.4, 0.5), Vector3.ZERO, 38), 38.0])
			r.hot.append([part(r.head, box(0.26, 0.04, 0.02), r.eye_mat, Vector3(0, 0.02, 0.135), 38), 38.0])
			r.eye_light.position = Vector3(0, 0.02, 0.3)
		"delivery":
			part(r, box(0.72, 0.55, 0.95), mat(Color("e6ebef"), 0.45, 0.05), Vector3(0, 0.5, 0), 33)
			part(r, box(0.74, 0.08, 0.97), mat(Color("2fb5a0"), 0.5, 0.05), Vector3(0, 0.8, 0), 33)
			part(r, box(0.6, 0.12, 0.8), mat(Color("1b1e24")), Vector3(0, 0.17, 0), 41)
			for z in [-0.33, 0.0, 0.33]:
				for x in [-0.38, 0.38]:
					part(r, cyl(0.11, 0.11, 0.08, 12), mat(Color("111111"), 0.9), Vector3(x, 0.11, z), 34, Vector3(0, 0, PI * 0.5))
			part(r, cyl(0.01, 0.01, 0.9, 4), mat(Color("999999")), Vector3(-0.28, 1.2, -0.35), 28)
			var flag := StandardMaterial3D.new()
			flag.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flag.albedo_color = Color("ff8a3d")
			part(r, sphere(0.05), flag, Vector3(-0.28, 1.66, -0.35), 30)
			r.head.position = Vector3(0, 0.55, 0.48)
			r.hot.append([part(r.head, box(0.5, 0.26, 0.01), r.eye_mat, Vector3(0, 0, 0.001), 36), 36.0])
			r.eye_light.position = Vector3(0, 0, 0.3)
		_:
			part(r, box(1.0, 0.36, 1.2), mat(Color("e3b337"), 0.5, 0.1), Vector3(0, 0.26, 0), 33)
			part(r, box(0.9, 0.08, 0.3), mat(Color("222222"), 0.9), Vector3(0, 0.06, 0.6), 30)
			r.head.position = Vector3(0, 0.5, 0.45)
			r.hot.append([part(r.head, box(0.6, 0.06, 0.06), r.eye_mat, Vector3.ZERO, 36), 36.0])
			r.eye_light.position = Vector3(0, 0, 0.3)


## The view cone the glasses draw from the model's published field of view (合理性日志 #8).
func make_fan(r: Robot) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fov := deg_to_rad(r.cfg.fov)
	var R: float = r.cfg.range
	var n := 28
	for i in n:
		var a0 := -fov * 0.5 + fov * i / n
		var a1 := -fov * 0.5 + fov * (i + 1) / n
		st.add_vertex(Vector3(0, 0.04, 0))
		st.add_vertex(Vector3(sin(a0) * R, 0.04, cos(a0) * R))
		st.add_vertex(Vector3(sin(a1) * R, 0.04, cos(a1) * R))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	r.fan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.fan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r.fan_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r.fan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	r.fan_mat.no_depth_test = false
	r.fan_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	r.fan_mat.albedo_color = Color(0.32, 0.89, 1.0, 0.07)
	mi.material_override = r.fan_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_thermal")
	return mi


func reset():
	escort = null
	for r in list:
		r.reset()

func set_fans(v: bool):
	for r in list:
		r.fan.visible = v

func set_thermal(on: bool):
	thermal_on = on
	for r in list:
		for h in r.hot:
			h[0].set_meta("temp_now", h[1])

func max_det() -> float:
	var m := 0.0
	for r in list:
		m = maxf(m, minf(1.0, r.det))
	return m

## 安 syncs your position: nearby caretakers on patrol come to check on you.
func ping(p: Vector3, radius: float) -> int:
	var n := 0
	for r in list:
		if r.cfg.escort == "" or not (r.state == "patrol" or r.state == "think"):
			continue
		if Vector2(r.pos.x - p.x, r.pos.z - p.z).length() < radius:
			r.investigate(p)
			r.spike = 1.0
			n += 1
	return n

## A camera-only robot saw you and uploaded it: the nearest two caretakers come looking.
func report(src: Robot, p: Vector3) -> int:
	var near := []
	for r in list:
		if r.cfg.escort != "" and r.state != "engage" and r.state != "escort":
			var d := Vector2(r.pos.x - p.x, r.pos.z - p.z).length()
			if d < 70.0:
				near.append([r, d])
	near.sort_custom(func(a, b): return a[1] < b[1])
	near = near.slice(0, 2)
	for e in near:
		e[0].investigate(p)
		e[0].det = maxf(e[0].det, 0.35)
		e[0].spike = 1.0
	return near.size()

func tick(dt: float, active: bool):
	for r in list:
		r.tick(dt, main, active)
	if escort == null:
		return
	var r: Robot = escort.r
	var p: Vector3 = main.body.position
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

## Drop any escort or chase (a scripted beat starts): they go back to looking around.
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
