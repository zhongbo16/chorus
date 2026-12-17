extends Node3D
## 齐声 CHORUS · 第0章「热账」 — Godot 4.8 main scene.
## World: art/east_quay.glb + layout.json (environment pass from the QuayPlus build: lights, fog, rain,
## wet asphalt, stall steam, moving parts). Gameplay ports the web prototype (AGENTS.md §5):
##   scripts/story.gd (剧情, data in story/ch0.json) · thermal.gd (热读) · robots.gd · hud.gd · sfx.gd
## Debug: `-- --debug` enables 1–5 viewpoints. F3 toggles FPS. A headless run plays the chapter as a test.

const StoryS := preload("res://scripts/story.gd")
const HudS := preload("res://scripts/hud.gd")
const ThermalS := preload("res://scripts/thermal.gd")
const RobotsS := preload("res://scripts/robots.gd")
const SfxS := preload("res://scripts/sfx.gd")

# AGENTS.md §5.2
const WALK := 3.8
const RUN := 7.0
const CROUCH := 1.9
const GRAVITY := 22.0
const JUMP := 7.0
const STAND_H := 1.72
const CROUCH_H := 1.08

var city: Node3D
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var env := Environment.new()
var rain := GPUParticles3D.new()
var data: Dictionary
var S: Dictionary
var best := true
var lamps: Array[OmniLight3D] = []
var steams: Array[GPUParticles3D] = []
var occluders: Array[AABB] = []
var no_climb: Array[AABB] = []
var phase := 0.0
var joints: Array[Node3D] = []
var moved_parts := 0
var roads := 0

var hud
var story
var thermal
var robots
var sfx

var game := {"state": "title", "iface": true, "brain": 0.0, "lockout": false, "ping_t": 12.0, "grace_t": 0.0, "t": 0.0}
var capsule := CapsuleShape3D.new()
var shape := CollisionShape3D.new()
var crouching := false
var sprinting := false
var eye_h := 1.62
var bob := 0.0
var mantle_t := -1.0
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var debug := false
var aim_frame := 0
var show_fps := true
var begun := false


func _ready():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	S = JSON.parse_string(FileAccess.get_file_as_string("res://story/ch0.json"))
	debug = "--debug" in OS.get_cmdline_user_args()
	build_world()
	build_player()
	for c in data.colliders:
		var b := AABB(Vector3(c.min.x, c.min.y, c.min.z), Vector3(c.max.x - c.min.x, c.max.y - c.min.y, c.max.z - c.min.z))
		if c.occluder:
			occluders.append(b)
		if not c.climb:
			no_climb.append(b)
	sfx = SfxS.new()
	add_child(sfx)
	hud = HudS.new()
	add_child(hud)
	robots = RobotsS.new()
	add_child(robots)
	robots.setup(self, S.robots, data.colliders)
	thermal = ThermalS.new()      # after robots, so their meshes get temperatures too
	add_child(thermal)
	thermal.setup(self)
	story = StoryS.new()
	add_child(story)
	story.setup(self, S)
	spawn(S.spawn)
	set_iface(true)
	story.refresh_objectives()
	quality(true)
	if DisplayServer.get_name() == "headless":
		test_story()
	else:
		fit_window()
		quality(true)
		title_card()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shots="):
				shot_tour(a.substr(8))


# ================= world (environment pass from QuayPlus) =================
func build_world():
	city = preload("res://art/east_quay.glb").instantiate()
	add_child(city)
	prepare_market()
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("182938")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("92aec9")
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.fog_enabled = true
	env.fog_density = 0.003
	env.fog_light_color = Color("49647a")
	env.fog_height = 2.0
	env.fog_height_density = 0.025
	env.volumetric_fog_density = 0.011
	env.volumetric_fog_albedo = Color("bac7d3")
	env.volumetric_fog_length = 57
	env.glow_enabled = true
	env.glow_intensity = 0.66
	env.glow_bloom = 0.055
	env.ssao_radius = 0.84
	env.ssao_intensity = 2.3
	env.ssr_max_steps = 100
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("a0cbff")
	moon.light_energy = 0.52
	moon.rotation_degrees = Vector3(-53, 32, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 72
	add_child(moon)
	for item in data.lights:
		lamp(Vector3(item[0], item[1], item[2]), Color(item[3], item[4], item[5]).linear_to_srgb(), item[6] * 0.067, item[7] * 0.68)
	for z in [-19.8, -16.2, -12.6, -9.0]:
		lamp(Vector3(0.12, 1.97, z), Color("ffac56"), 0.83, 3.2)
		lamp(Vector3(7.92, 1.97, z), Color("76cfff"), 0.55, 3.2)
	lamp(Vector3(-1.9, 2.1, -21.9), Color("ff4526"), 1.5, 5.5)
	for x in range(-48, -9, 6):
		lamp(Vector3(x, 3.73, -1.8), Color("baffea"), 0.92, 6)
	var fixed := StaticBody3D.new()
	add_child(fixed)
	for c in data.colliders:
		var a := Vector3(c.min.x, c.min.y, c.min.z)
		var b := Vector3(c.max.x, c.max.y, c.max.z)
		solid(fixed, (a + b) * 0.5, b - a)
	solid(fixed, Vector3(0, -0.1, 50), Vector3(420, 0.2, 200))
	for x in [-65, 66]:
		solid(fixed, Vector3(x, 3, 15), Vector3(0.2, 10, 140))
	for z in [-50.4, 57]:
		solid(fixed, Vector3(0, 3, z), Vector3(144, 10, 0.2))
	weather()

func solid(parent: Node3D, center: Vector3, size: Vector3):
	var box := BoxShape3D.new()
	box.size = size.max(Vector3.ONE * 0.005)
	var c := CollisionShape3D.new()
	c.shape = box
	c.position = center
	parent.add_child(c)

func lamp(p: Vector3, tint: Color, energy: float, radius: float):
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = tint
	l.light_energy = energy
	l.omni_range = radius
	l.omni_attenuation = 1.35
	l.light_volumetric_fog_energy = 0.45
	lamps.append(l)
	add_child(l)

## Open at ~90% of the screen, 16:9, centred. On Retina screens the project's 1440×810 is only half size.
func fit_window():
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var w := int(usable.size.x * 0.9)
	var h := int(w * 9.0 / 16.0)
	if h > int(usable.size.y * 0.9):
		h = int(usable.size.y * 0.9)
		w = int(h * 16.0 / 9.0)
	DisplayServer.window_set_size(Vector2i(w, h))
	DisplayServer.window_set_position(usable.position + (usable.size - Vector2i(w, h)) / 2)

func quality(high: bool):
	if thermal and thermal.on:
		return
	best = high
	env.ssr_enabled = high
	env.ssao_enabled = high
	env.ssil_enabled = high
	env.volumetric_fog_enabled = high
	for i in lamps.size():
		lamps[i].shadow_enabled = high and i in [1, 2, 9, 10, 13, 16]
	var vw := maxf(1.0, get_viewport().get_visible_rect().size.x)
	var win_w := float(DisplayServer.window_get_size().x) if DisplayServer.get_name() != "headless" else vw
	var base := clampf(1700.0 / maxf(win_w, 1.0), 0.5, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if base < 0.99 or not high else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = base if high else base * 0.75

func weather():
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(15, 0.1, 15)
	pm.gravity = Vector3(1, -3, 0.2)
	pm.direction = Vector3(0.07, -1, 0)
	pm.spread = 1
	pm.initial_velocity_min = 12
	pm.initial_velocity_max = 15
	var drop := BoxMesh.new()
	drop.size = Vector3(0.005, 0.158, 0.005)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rain.gdshader")
	drop.material = m
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.amount = 6800
	rain.lifetime = 0.9
	rain.preprocess = 0.9
	rain.visibility_aabb = AABB(Vector3(-18, -18, -18), Vector3(36, 22, 36))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func set_weather_visible(v: bool):
	rain.visible = v
	for s in steams:
		s.visible = v

func prepare_market():
	var by_name := {}
	for item in city.find_children("*", "MeshInstance3D", true, false):
		by_name[str(item.name)] = item
		var model: Mesh = item.mesh
		for i in model.get_surface_count():
			var mat := model.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name.begins_with("road") and mat.albedo_texture and mat.normal_texture:
				var wet := ShaderMaterial.new()
				wet.shader = preload("res://shaders/asphalt.gdshader")
				wet.set_shader_parameter("stone", mat.albedo_texture)
				wet.set_shader_parameter("relief", mat.normal_texture)
				item.set_surface_override_material(i, wet)
				roads += 1
	for motion in data.motion:
		var j := Node3D.new()
		add_child(j)
		j.position = Vector3(motion.pivot[0], motion.pivot[1], motion.pivot[2])
		for id in motion.names:
			if by_name.has(id):
				by_name[id].reparent(j, true)
				moved_parts += 1
		joints.append(j)
	for p in [Vector3(-0.38, 1.26, -19.98), Vector3(-1.19, 1.43, -21.04)]:
		steam(p)

func steam(p: Vector3):
	var vapor := GPUParticles3D.new()
	vapor.position = p
	vapor.amount = 22
	vapor.lifetime = 1.55
	vapor.preprocess = 1.5
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var control := ParticleProcessMaterial.new()
	control.direction = Vector3.UP
	control.spread = 18
	control.gravity = Vector3(0.075, 0.13, 0.05)
	control.initial_velocity_min = 0.22
	control.initial_velocity_max = 0.43
	control.scale_min = 0.65
	control.scale_max = 1.23
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.115), Color(1, 1, 1, 0)])
	var curve := GradientTexture1D.new()
	curve.gradient = grad
	control.color_ramp = curve
	vapor.process_material = control
	var surface := QuadMesh.new()
	surface.size = Vector2(0.31, 0.42)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(0.5, 1)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color(1, 0.91, 0.73, 1), Color(1, 1, 1, 0)])
	m.albedo_texture = radial
	surface.material = m
	vapor.draw_pass_1 = surface
	steams.append(vapor)
	add_child(vapor)

func animate_market():
	for i in joints.size():
		var j := joints[i]
		match data.motion[i].type:
			"head":
				j.rotation.y = 0.19 * sin(phase * 0.67 + i * 1.21)
				j.rotation.z = 0.046 * sin(phase * 1.24 + i)
			"ladle":
				j.rotation.y = 0.36 * sin(phase * 1.61)
				j.rotation.z = 0.11 * cos(phase * 1.61)
			"fan":
				j.rotation.y = phase * (2.6 + 0.14 * i)


# ================= 陆遥 =================
func build_player():
	add_child(body)
	capsule.radius = 0.29
	capsule.height = STAND_H
	shape.shape = capsule
	shape.position.y = STAND_H * 0.5
	body.add_child(shape)
	body.floor_snap_length = 0.23
	body.add_child(camera)
	camera.position.y = eye_h
	camera.near = 0.045
	camera.far = 2500
	camera.fov = 64
	camera.current = true

func spawn(s: Dictionary):
	var p = s.pos
	if p is Array:
		p = Vector3(p[0], p[1], p[2])
	body.position = p + Vector3.UP * 0.05
	body.rotation.y = float(s.yaw)
	body.velocity = Vector3.ZERO
	camera.rotation.x = 0.0
	mantle_t = -1.0
	set_crouch(false)
	rain.position = body.position + Vector3.UP * 10

func eye_pos() -> Vector3:
	return body.position + Vector3(0, eye_h, 0)

func chest_pos() -> Vector3:
	return body.position + Vector3(0, eye_h * 0.72, 0)

func set_crouch(c: bool):
	if c == crouching:
		return
	if not c and body.test_move(body.global_transform, Vector3.UP * (STAND_H - CROUCH_H)):
		return   # no headroom to stand up
	crouching = c
	capsule.height = CROUCH_H if c else STAND_H
	shape.position.y = capsule.height * 0.5

func jump():
	if mantle_t >= 0.0:
		return
	if try_mantle():
		return
	if body.is_on_floor():
		body.velocity.y = JUMP

## Climb onto ledges 0.5–2.1 m high in front of you (not fences or causeway walls).
func try_mantle() -> bool:
	var fwd := -body.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var probe := fwd * 0.45
	var xf := body.global_transform
	if not body.test_move(xf, probe):
		return false
	for i in range(5, 22):
		var h := i * 0.1
		var up := Vector3.UP * (h + 0.04)
		if body.test_move(xf, up):
			return false
		if not body.test_move(xf.translated(up), probe):
			var spot := body.position + fwd * 0.5 + Vector3.UP * maxf(0.05, h - 0.15)
			for b in no_climb:
				if b.grow(0.06).has_point(spot):
					return false
			mantle_from = body.position
			mantle_to = body.position + up + fwd * 0.55
			mantle_t = 0.0
			return true
	return false

func move_player(dt: float):
	if mantle_t >= 0.0:
		mantle_t += dt / 0.5
		var k := clampf(mantle_t, 0.0, 1.0)
		var up := ease(clampf(k / 0.6, 0.0, 1.0), 0.5)
		var fw := clampf((k - 0.45) / 0.55, 0.0, 1.0)
		body.position = Vector3(lerpf(mantle_from.x, mantle_to.x, fw), lerpf(mantle_from.y, mantle_to.y, up), lerpf(mantle_from.z, mantle_to.z, fw))
		body.velocity = Vector3.ZERO
		if k >= 1.0:
			mantle_t = -1.0
	else:
		var turn := Vector2(int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)), int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)))
		if turn != Vector2.ZERO:
			look(turn * dt * 900.0)
		set_crouch(Input.is_key_pressed(KEY_C))
		var x := int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
		var z := int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
		sprinting = Input.is_key_pressed(KEY_SHIFT) and not crouching and z < 0
		var speed := CROUCH if crouching else (RUN if sprinting else WALK)
		var v := body.basis * Vector3(x, 0, z).normalized() * speed
		var acc := 27.0 if body.is_on_floor() else 8.0
		body.velocity.x = move_toward(body.velocity.x, v.x, dt * acc)
		body.velocity.z = move_toward(body.velocity.z, v.z, dt * acc)
		body.velocity.y -= dt * GRAVITY
		var forward := Vector3(body.velocity.x, 0, body.velocity.z) * dt
		if body.is_on_floor() and forward.length_squared() > 0.000001 and body.test_move(body.global_transform, forward):
			for lift_h: float in [0.16, 0.3, 0.45]:   # step up to 0.45 m without jumping
				var lift := Vector3.UP * lift_h
				if not body.test_move(body.global_transform, lift) and not body.test_move(body.global_transform.translated(lift), forward):
					body.position += lift
					break
		body.move_and_slide()
	eye_h = move_toward(eye_h, (CROUCH_H if crouching else STAND_H) - 0.1, dt * 4.0)
	var hs := Vector2(body.velocity.x, body.velocity.z).length()
	if body.is_on_floor() and hs > 0.5:
		bob += dt * hs * 2.2
	camera.position.y = eye_h + sin(bob) * 0.03 * minf(1.0, hs / 4.0)
	camera.fov = lerpf(camera.fov, 70.0 if sprinting and hs > 4.0 else 64.0, dt * 6.0)
	rain.position = body.position + Vector3.UP * 10

func segment_blocked(a: Vector3, b: Vector3) -> bool:
	for box in occluders:
		if box.intersects_segment(a, b) != null:
			return true
	return false

func sheltered() -> bool:
	var p := body.position
	for r in data.roofs:
		if p.x > r.x0 and p.x < r.x1 and p.z > r.z0 and p.z < r.z1 and p.y < r.y:
			return true
	return false


# ================= states =================
func title_card():
	game.state = "title"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var T: Dictionary = S.title
	var lines := [["%s  %s" % [T.logo, T.logo_en], 52, Color("f1efe6")], [T.sub, 18, Color("ffd9a8")], ["", 6]]
	for b in T.body:
		lines.append([b, 18])
	lines.append(["", 10])
	lines.append([T.start, 22, Color("8fe6ff")])
	lines.append([T.controls, 13, Color(0.7, 0.74, 0.78)])
	hud.card(lines)

var look_skip := 0

func capture():
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		look_skip = 3   # the cursor warp on capture arrives as one huge motion event

func start_game():
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()
	if not begun:
		begun = true
		# let the opening lines play out before 安's first sync and before any robot can notice you
		game.ping_t = float(S.interface.intro_ping)
		game.grace_t = float(S.interface.intro_grace)
		story.begin()

func pause():
	game.state = "paused"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sfx.suspend()
	hud.card([["已暂停", 40], ["单击或按 Esc 继续", 17, Color("8fe6ff")]])

func resume():
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()

func fail(kind: String):
	game.state = "fail"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.prompt("")
	hud.progress(-1.0)
	sfx.hold_tone(-1.0)
	sfx.cue("fail")
	set_thermal(false)
	var F: Dictionary = S.fail[kind]
	var lines := [[F.title, 40], ["", 4]]
	for b in F.body:
		lines.append([b, 19])
	if F.quote != "":
		lines.append(["", 4])
		lines.append([F.quote, 17, Color(0.4, 0.38, 0.35)])
	lines.append(["", 14])
	lines.append([S.fail.retry + "（或单击）", 17, Color(0.25, 0.45, 0.55)])
	hud.card(lines, true)

func retry():
	robots.reset()
	spawn(story.respawn_point())
	game.brain = 0.0
	game.lockout = false
	game.grace_t = 3.0     # robots can't see you for 3 s, so a checkpoint is never a trap
	set_thermal(false)
	set_iface(true)
	game.ping_t = float(S.interface.ping_every)
	hud.clear_subs()
	story.on_retry()
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()

func end_chapter():
	game.state = "end"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.prompt("")
	hud.progress(-1.0)
	sfx.hold_tone(-1.0)
	set_thermal(false)
	var E: Dictionary = S.endcard
	var lines := [[E.sub, 16, Color("ffd9a8")], [E.title, 34], ["", 4]]
	for b in E.body:
		lines.append([b, 18])
	lines.append([E.dim, 15, Color(0.6, 0.64, 0.68)])
	lines.append(["", 10])
	lines.append([E.button + "（或单击）", 18, Color("8fe6ff")])
	hud.card(lines)

func roam():
	hud.hide_card()
	story.roam()
	game.state = "play"
	capture()


# ================= interface, 热读, 脑温 =================
func set_iface(on: bool):
	game.iface = on
	hud.set_online(on)
	if not on:
		set_thermal(false)
	else:
		game.ping_t = float(S.interface.ping_first)
	robots.set_fans(on)

func toggle_iface():
	if story.in_seq():
		return
	var I: Dictionary = S.interface
	if game.iface:
		set_iface(false)
		sfx.cue("off")
		hud.say("", I.took_off, "sys")
	elif game.lockout:
		hud.say("", I.cooling % ("%.2f" % game.brain), "sys", 3.0)
	else:
		set_iface(true)
		sfx.cue("on")
		hud.say("安", I.back_on, "an")

func set_thermal(on: bool):
	if on == thermal.on:
		return
	if on:
		thermal.enable()
	else:
		thermal.disable()
	robots.set_thermal(on)
	story.aim = null
	hud.set_thermal(on)

## §5.4: at +1.0 °C the patch cuts out; the interface stays off until it cools below +0.45 °C.
func overheat():
	game.lockout = true
	set_iface(false)
	sfx.hold_tone(-1.0)
	sfx.cue("overheat")
	hud.overheat_flash()
	hud.say("", S.interface.overheat, "sys", 6.0)


# ================= robot callbacks =================
func robot_line(r, k: String):
	var L = S.robots.lines.get(r.type)
	if L == null or not L.has(k):
		return
	hud.say(r.rname, L[k], "robot")
	r.line_t = 3.0
	if k == "engage":
		sfx.cue("engage")

func report(r):
	var n: int = robots.report(r, body.position)
	hud.say("", S.robots.report % [r.rname, S.robots.report_more if n > 0 else ""], "sys")

func on_suspicious(_r):
	if game.iface:
		sfx.cue("sus")


# ================= loop =================
## Mouse look: free look once the cursor is locked (click into the window), or drag with any button held
## when it isn't (e.g. after Esc, or if the system refuses the lock). Arrow keys turn too.
func look(d: Vector2):
	body.rotate_y(-d.x * 0.0022)
	camera.rotation.x = clampf(camera.rotation.x - d.y * 0.0022, -1.52, 1.52)

func _input(e):
	if e is InputEventMouseMotion and game.state == "play" and mantle_t < 0.0:
		if (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0) and look_skip <= 0 and e.relative.length() < 250.0:
			look(e.relative)
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		match game.state:
			"title": start_game()
			"paused": resume()
			"play": capture()
			"fail": retry()
			"end": roam()
	if e is InputEventKey and e.pressed and not e.echo:
		key(e.keycode)

func key(k: int):
	match game.state:
		"play":
			match k:
				KEY_ESCAPE: pause()
				KEY_Q: toggle_iface()
				KEY_T:
					if game.iface:
						set_thermal(not thermal.on)
						sfx.cue("thermal")
				KEY_SPACE: jump()
				KEY_G: quality(not best)
				KEY_P: snap()
				KEY_F3: show_fps = not show_fps
				KEY_F11:
					var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			if debug and k >= KEY_1 and k <= KEY_5:
				visit(k - KEY_1)
		"title":
			if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				start_game()
		"paused":
			if k in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
				resume()
		"fail":
			if k == KEY_R:
				retry()
		"end":
			if k in [KEY_ENTER, KEY_KP_ENTER]:
				roam()

var touring := false

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game.state == "play" and DisplayServer.get_name() != "headless" and not touring:
		pause()

func _physics_process(dt: float):
	phase += dt
	animate_market()
	if lamps.size() > 13:
		lamps[13].light_energy = 0.63 + 0.022 * sin(phase * 5.8)
	if look_skip > 0:
		look_skip -= 1
	if game.state != "play":
		return
	var I: Dictionary = S.interface
	var B: Dictionary = S.brain
	game.t += dt
	game.grace_t = maxf(0.0, game.grace_t - dt)
	move_player(dt)
	robots.tick(dt, game.grace_t <= 0.0 and not story.in_seq())
	if thermal.on:
		aim_frame += 1
		if aim_frame % 6 == 0:
			var a = thermal.aim(camera, float(S.stack.assist_deg))
			story.aim = a
			var txt := ""
			if a != null and a.T > -10.0:
				txt = "%.1f °C" % a.T
				if a.dist > 300.0:
					txt += "  ±%d（雨衰减）" % roundi(a.dist / 30.0)
			hud.t_read(txt)
	story.update(dt)
	hud.update(dt)
	if game.state != "play":
		return
	if game.iface and not story.in_seq():
		game.ping_t -= dt
		if game.ping_t <= 0.0:
			game.ping_t = float(I.ping_every)
			var n: int = robots.ping(body.position, float(I.ping_radius))
			hud.flash_ping()
			sfx.cue("ping")
			if n > 0:
				hud.say("安", I.ping, "an")
	# no cooling while the patch is focusing (合理性日志 #9), so each reading adds its full 0.25–0.4
	if not story.heating:
		game.brain = maxf(0.0, game.brain - dt * (float(B.cool_on) if game.iface else float(B.cool_off)))
	if game.iface and game.brain >= float(B.trip):
		overheat()
	if game.lockout and game.brain < float(B.rearm):
		game.lockout = false
		hud.say("", I.rearmed, "sys", 4.0)
	sfx.set_shelter(sheltered())

func _process(_dt: float):
	var I: Dictionary = S.interface
	var playing: bool = game.state == "play"
	hud.markers(story.markers() if playing and game.iface else [], camera, body.position)
	var esc := ""
	if robots.escort != null:
		esc = S.robots.escort_bar[robots.escort.r.cfg.escort] % ceili(robots.escort.t)
	var txt: String = I.online if game.iface else (I.lockout if game.lockout else I.offline)
	var col := Color("8fe6ff") if game.iface else (Color("ff6a5a") if game.lockout else Color(0.72, 0.74, 0.78))
	var mins := 10 + int(game.t / 60.0)
	hud.status(txt, col, game.brain, game.lockout, robots.max_det(), game.iface and playing, esc,
		"%s · 南埠东堤 · 02:%02d · 雨" % [S.chapter, mins % 60], Engine.get_frames_per_second() if show_fps else 0)


# ================= debug =================
func visit(i: int):
	var a: Array = data.shots[i]
	body.position = Vector3(a[1], a[2] + 0.035, a[3])
	body.velocity = Vector3.ZERO
	var aim := Vector3(a[4], a[5], a[6]) - camera.global_position
	body.rotation.y = atan2(-aim.x, -aim.z)
	camera.rotation.x = asin(aim.normalized().y)
	rain.position = body.position + Vector3.UP * 10
	rain.restart()

func snap():
	var file := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("CHORUS_%s.png" % Time.get_ticks_msec())
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(file)
	print("Capture ", file, " status ", err)


# ================= headless playthrough test =================
func frames(n: int):
	for i in n:
		await get_tree().physics_frame

func until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while not cond.call() and t < seconds:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return cond.call()

func press(k: int, down: bool):
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)

func tap(k: int):
	press(k, true)
	await get_tree().physics_frame
	press(k, false)
	await get_tree().physics_frame

func stand_and_face(p: Vector3, t: Vector3):
	body.position = p
	body.velocity = Vector3.ZERO
	body.rotation.y = atan2(-(t.x - p.x), -(t.z - p.z))
	await frames(20)
	camera.rotation.x = asin((t - camera.global_position).normalized().y)
	await frames(2)

func save_shot(path: String):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("Shot ", path)

## `-- --shots=<dir>`: a scripted tour that saves screenshots of each story beat, then quits.
func shot_tour(dir: String):
	touring = true
	DirAccess.make_dir_recursive_absolute(dir)
	await frames(30)
	await save_shot(dir + "/0_title.png")
	start_game()
	game.grace_t = 1e9
	await frames(150)
	await save_shot(dir + "/1_spawn.png")
	await stand_and_face(Vector3(1.6, 0.1, -19.4), StoryS.v3(S.reads.terminal.pos))
	press(KEY_E, true)
	await frames(70)
	await save_shot(dir + "/2_terminal_hold.png")
	await frames(80)
	press(KEY_E, false)
	await frames(200)
	await save_shot(dir + "/3_terminal_result.png")
	story.complete("cabinet")
	story.complete("buoy")
	await until(func(): return story.phase == "stack", 40.0)
	await frames(60)
	var lv: Control = hud.ledger_p.get_child(0)
	print("Ledger panel ", hud.ledger_p.position, " ", hud.ledger_p.size, "  rows ", lv.get_children().map(func(c): return [c.get_class(), c.size, c.get_combined_minimum_size()]))
	await save_shot(dir + "/4_ledger.png")
	await stand_and_face(Vector3(-29, 0.1, -48), thermal.stacks[0] + Vector3(0, 10, 0))
	camera.rotation.x += 0.06
	set_thermal(true)
	await frames(30)
	await save_shot(dir + "/5_thermal_north.png")
	await stand_and_face(Vector3(3.5, 0.1, -12.0), Vector3(-1.1, 1.2, -19.8))
	await frames(20)
	await save_shot(dir + "/6_thermal_hawker.png")
	set_thermal(false)
	robots.reset()
	await stand_and_face(Vector3(-11.5, 0.1, 6.5), Vector3(-14, 1.0, 4))
	await save_shot(dir + "/7_robot_care.png")
	game.grace_t = 0.0
	await stand_and_face(Vector3(36.2, 0.1, -55.5), Vector3(37, 0.7, -60))
	await frames(70)
	await save_shot(dir + "/7_robot_dog.png")
	set_thermal(true)
	await frames(8)
	await save_shot(dir + "/7_robot_dog_thermal.png")
	set_thermal(false)
	fail("taxi")
	await frames(10)
	await save_shot(dir + "/8_fail.png")
	get_tree().quit()

func test_story():
	await get_tree().process_frame
	print("Meshes ", find_children("*", "MeshInstance3D", true, false).size(), "  lights ", lamps.size(), "  robots ", robots.list.size(), "  moving parts ", moved_parts, "  roads ", roads)
	assert(thermal.stacks.size() >= 2)
	start_game()
	game.grace_t = 1e9
	await frames(30)
	print("Spawn ", body.position, " floor ", body.is_on_floor())
	assert(body.is_on_floor())
	var spots := {"terminal": Vector3(1.2, 0.1, -19.9), "cabinet": Vector3(50.5, 0.1, -47.7), "buoy": Vector3(-28, 0.1, -48.3)}
	for id in ["cabinet", "terminal", "buoy"]:
		await stand_and_face(spots[id], StoryS.v3(S.reads[id].pos))
		game.brain = 0.0
		press(KEY_E, true)
		await frames(int((float(S.reads[id].hold) + 0.4) * 60.0))
		press(KEY_E, false)
		print("Read ", id, " done ", story.done[id], "  brain +", snappedf(game.brain, 0.01), "  at ", body.position)
		assert(story.done[id])
	await until(func(): return story.phase == "stack", 60.0)
	print("Ledger ", hud.ledger_on, "  phase ", story.phase)
	assert(hud.ledger_on and story.phase == "stack")
	await stand_and_face(Vector3(-29, 0.1, -48), thermal.stacks[0])
	await tap(KEY_T)
	assert(thermal.on)
	await until(func(): return story.phase != "stack", 6.0)
	print("Stack aim ", story.aim, "  phase ", story.phase)
	assert(story.phase == "seq")
	await until(func(): return game.state == "end", 60.0)
	assert(game.state == "end")
	await tap(KEY_ENTER)
	assert(story.phase == "roam" and game.state == "play")
	print("Chapter end card + roam OK")
	game.brain = 1.01
	await frames(2)
	assert(game.lockout and not game.iface)
	game.brain = 0.3
	await frames(2)
	await tap(KEY_Q)
	assert(game.iface and not game.lockout)
	print("Overheat + re-arm OK")
	game.grace_t = 0.0
	robots.reset()
	await stand_and_face(Vector3(37, 0.1, -53), Vector3(37, 1.0, -60))
	await until(func(): return robots.escort != null, 20.0)
	print("Escort by ", robots.escort.r.rname if robots.escort != null else "nobody")
	assert(robots.escort != null)
	await until(func(): return game.state == "fail", 20.0)
	assert(game.state == "fail")
	await tap(KEY_R)
	assert(game.state == "play")
	print("Fail + retry OK, back at ", body.position)
	print("PASS CHORUS CH0")
	get_tree().quit()
