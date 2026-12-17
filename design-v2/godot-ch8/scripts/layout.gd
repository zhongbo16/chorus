extends Node3D
## Builds the world from layout.json: environment moods per zone, the sea, the machine-coral reef (hubs, 30 paths
## as sinkable halves, signs, lamps, stations, columns, the boat), and the generic entities of the north shore and
## the plant. All positions come from layout.json; all visible words from story.json. Art is procedural.

const CORAL := preload("res://shaders/coral.gdshader")
const SURFACE := preload("res://shaders/surface.gdshader")
const SEA := preload("res://shaders/sea.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const RAIN := preload("res://shaders/rain.gdshader")

var main
var L: Dictionary
var S: Dictionary
var env := Environment.new()
var sea: MeshInstance3D
var rain := GPUParticles3D.new()
var lights: Array[Light3D] = []
var shadow_lights: Array[Light3D] = []
var colliders: Array[AABB] = []      # for robots, occlusion and validation
var occluders: Array[AABB] = []
var halves := {}                     # "f:side:a|b" -> {node, body}
var hub_nodes := {}
var path_signs := {}                 # "f:side" -> Label3D
var station_labels := {}             # fork -> Label3D
var gauges := []
var steams: Array[GPUParticles3D] = []
var font: SystemFont
var mats := {}
var schedule_label: Label3D
var big_screen_label: Label3D
var hall_lights: MultiMeshInstance3D
var hall_light_count := 0
var cur_mood := {}
var target_mood := ""
var zone := ""
var relay_led: MeshInstance3D
var lamp_heads: Array = []
var columns := {}                    # "f:side" -> {pos, hide, step_out}
var tread_y := 0.35
var rng := RandomNumberGenerator.new()
var mesh_cache := {}
var streaks: Array = []
var room_door: Node3D
var exit_doors := {}
var pillow_spots: Array = []
var dying_strips: Array = []
var pillow_t := 0.0                 # "L"/"R" -> {node, panel, body, gap, sign, open}

const MOODS := {
	"reef":    {"bg": Color("010205"), "amb": Color("2c4352"), "amb_e": 0.6, "fog": Color("0c1720"), "fog_d": 0.016, "fog_sky": 0.55, "exp": 1.45, "rain": true, "vfog": 0.012, "vfog_c": Color("7c95a6")},
	"shore":   {"bg": Color("030305"), "amb": Color("3a3430"), "amb_e": 0.55, "fog": Color("16110d"), "fog_d": 0.014, "fog_sky": 0.5, "exp": 1.4, "rain": true, "vfog": 0.014, "vfog_c": Color("a38a72")},
	"gallery": {"bg": Color("000000"), "amb": Color("2a1a0e"), "amb_e": 0.25, "fog": Color("1a0f06"), "fog_d": 0.035, "fog_sky": 0.0, "exp": 1.2, "rain": false, "vfog": 0.03, "vfog_c": Color("ffb070")},
	"plant":   {"bg": Color("050302"), "amb": Color("2b1b10"), "amb_e": 0.28, "fog": Color("1c1209"), "fog_d": 0.012, "fog_sky": 0.5, "exp": 1.1, "rain": true, "vfog": 0.02, "vfog_c": Color("ffb878")},
	"turbine": {"bg": Color("000000"), "amb": Color("2a1a0c"), "amb_e": 0.3, "fog": Color("1a1008"), "fog_d": 0.0035, "fog_sky": 0.0, "exp": 1.15, "rain": false, "vfog": 0.005, "vfog_c": Color("ffb06a")},
	"compute": {"bg": Color("000000"), "amb": Color("1e3352"), "amb_e": 0.55, "fog": Color("060d18"), "fog_d": 0.008, "fog_sky": 0.0, "exp": 1.25, "rain": false, "vfog": 0.008, "vfog_c": Color("9cc4ff")},
	"room":    {"bg": Color("000000"), "amb": Color("2a2d33"), "amb_e": 0.5, "fog": Color("0a0b0d"), "fog_d": 0.01, "fog_sky": 0.0, "exp": 1.1, "rain": false, "vfog": 0.0, "vfog_c": Color("ffffff")},
	"hall":    {"bg": Color("000000"), "amb": Color("0a0e18"), "amb_e": 0.25, "fog": Color("03040a"), "fog_d": 0.003, "fog_sky": 0.0, "exp": 1.35, "rain": false, "vfog": 0.018, "vfog_c": Color("aab8ff")},
	# 北岸 2.0: the water layer cold and dark (the outfall side warm), machines sodium, compute cold blue, the hall near black
	"intake":   {"bg": Color("000000"), "amb": Color("0e1a22"), "amb_e": 0.35, "fog": Color("060c10"), "fog_d": 0.03, "fog_sky": 0.0, "exp": 1.2, "rain": false, "vfog": 0.025, "vfog_c": Color("8fb4c8")},
	"pump":     {"bg": Color("000000"), "amb": Color("2a2418"), "amb_e": 0.35, "fog": Color("0e0b07"), "fog_d": 0.02, "fog_sky": 0.0, "exp": 1.15, "rain": false, "vfog": 0.012, "vfog_c": Color("ffd9a0")},
	"tunnel":   {"bg": Color("000000"), "amb": Color("141a22"), "amb_e": 0.3, "fog": Color("080a0d"), "fog_d": 0.03, "fog_sky": 0.0, "exp": 1.2, "rain": false, "vfog": 0.02, "vfog_c": Color("c8d8ff")},
	"pit":      {"bg": Color("000000"), "amb": Color("2a170a"), "amb_e": 0.3, "fog": Color("140a04"), "fog_d": 0.03, "fog_sky": 0.0, "exp": 1.15, "rain": false, "vfog": 0.03, "vfog_c": Color("ffa060")},
	"plenum":   {"bg": Color("000000"), "amb": Color("12203c"), "amb_e": 0.45, "fog": Color("040810"), "fog_d": 0.03, "fog_sky": 0.0, "exp": 1.25, "rain": false, "vfog": 0.02, "vfog_c": Color("80a8ff")},
	"hall_pit": {"bg": Color("000000"), "amb": Color("080b14"), "amb_e": 0.3, "fog": Color("020308"), "fog_d": 0.02, "fog_sky": 0.0, "exp": 1.3, "rain": false, "vfog": 0.015, "vfog_c": Color("8090d0")},
	"apron":    {"bg": Color("040304"), "amb": Color("2e2620"), "amb_e": 0.45, "fog": Color("14100c"), "fog_d": 0.012, "fog_sky": 0.5, "exp": 1.3, "rain": true, "vfog": 0.016, "vfog_c": Color("c0a080")},
	"visitor":  {"bg": Color("000000"), "amb": Color("2c3238"), "amb_e": 0.6, "fog": Color("0a0c0e"), "fog_d": 0.004, "fog_sky": 0.0, "exp": 1.1, "rain": false, "vfog": 0.0, "vfog_c": Color("ffffff")},
	"lng":      {"bg": Color("030405"), "amb": Color("26303a"), "amb_e": 0.45, "fog": Color("0c1014"), "fog_d": 0.012, "fog_sky": 0.5, "exp": 1.2, "rain": true, "vfog": 0.016, "vfog_c": Color("c8dcff")},
	"road":     {"bg": Color("040302"), "amb": Color("2a1d12"), "amb_e": 0.32, "fog": Color("1a1209"), "fog_d": 0.012, "fog_sky": 0.5, "exp": 1.15, "rain": true, "vfog": 0.02, "vfog_c": Color("ffb878")},
	"switchgear": {"bg": Color("000000"), "amb": Color("1e2a26"), "amb_e": 0.45, "fog": Color("070a09"), "fog_d": 0.01, "fog_sky": 0.0, "exp": 1.15, "rain": false, "vfog": 0.0, "vfog_c": Color("ffffff")},
	"dock":     {"bg": Color("000000"), "amb": Color("2a1e10"), "amb_e": 0.35, "fog": Color("100a05"), "fog_d": 0.015, "fog_sky": 0.0, "exp": 1.15, "rain": false, "vfog": 0.012, "vfog_c": Color("ffc070")},
	"roof":     {"bg": Color("020305"), "amb": Color("26303c"), "amb_e": 0.5, "fog": Color("0e141a"), "fog_d": 0.009, "fog_sky": 0.45, "exp": 1.35, "rain": true, "vfog": 0.012, "vfog_c": Color("9fb0c0")},
	"roof_dark": {"bg": Color("010204"), "amb": Color("141a22"), "amb_e": 0.4, "fog": Color("070a0e"), "fog_d": 0.01, "fog_sky": 0.5, "exp": 1.35, "rain": true, "vfog": 0.012, "vfog_c": Color("8090a0")},
}


func setup(m):
	main = m
	L = m.L
	S = m.S
	rng.seed = 8
	tread_y = float(L.meta.tread_y)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC", "Noto Sans CJK JP"])
	make_mats()
	build_env()
	build_sea()
	build_reef()
	for e in L.entities:
		entity(e)
	build_props()
	build_pipes()
	build_silhouette_fx()
	build_rain()
	print("Layout: lights %d (shadowed %d), colliders %d, path halves %d" % [lights.size(), shadow_lights.size(), colliders.size(), halves.size()])


# ======================================================================== materials
func surf(tint: Color, tint2: Color, rough: float, metal := 0.0, wet := 0.0, panel := 0.0, grime := 0.5, glow := Color.BLACK, glow_e := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tint2", tint2)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("wet", wet)
	m.set_shader_parameter("panel", panel)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("glow_energy", glow_e)
	return m

## Horizontal slats: light leaking between louvre blades.
func louvre_tex() -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 0.12)
	g.repeat = GradientTexture2D.REPEAT
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.55, 0.62, 1.0])
	g.gradient.colors = PackedColorArray([Color(1, 1, 1), Color(1, 1, 1), Color(0.05, 0.05, 0.05), Color(0.05, 0.05, 0.05)])
	g.width = 8
	g.height = 64
	return g


func emissive(c: Color, e: float, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func std(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func make_mats():
	var cv9 := ShaderMaterial.new()
	cv9.shader = CORAL
	cv9.set_shader_parameter("base", Color(0.09, 0.12, 0.13))
	cv9.set_shader_parameter("tip", Color(0.16, 0.22, 0.23))
	cv9.set_shader_parameter("seam_glow", 1.1)
	mats.coral = cv9
	var tread := cv9.duplicate()
	tread.set_shader_parameter("seam_glow", 0.0)
	mats.tread = tread
	var cv7 := ShaderMaterial.new()
	cv7.shader = CORAL
	cv7.set_shader_parameter("base", Color(0.30, 0.31, 0.29))
	cv7.set_shader_parameter("tip", Color(0.48, 0.48, 0.45))
	cv7.set_shader_parameter("chalk", 0.85)
	cv7.set_shader_parameter("seam_glow", 0.0)
	cv7.set_shader_parameter("wet", 0.5)
	mats.coral_v7 = cv7
	var bone := ShaderMaterial.new()
	bone.shader = CORAL
	bone.set_shader_parameter("base", Color(0.62, 0.62, 0.58))
	bone.set_shader_parameter("tip", Color(0.8, 0.79, 0.74))
	bone.set_shader_parameter("chalk", 1.0)
	bone.set_shader_parameter("seam_glow", 0.0)
	bone.set_shader_parameter("wet", 0.3)
	mats.bone = bone
	mats.barnacle = std(Color(0.55, 0.55, 0.5), 0.85)
	mats.seawall = surf(Color(0.2, 0.21, 0.22), Color(0.13, 0.14, 0.15), 0.6, 0.0, 0.9, 2.0, 0.7)
	mats.breakwater = surf(Color(0.12, 0.12, 0.12), Color(0.07, 0.07, 0.075), 0.55, 0.0, 0.8, 3.0, 0.9)
	mats.concrete_wet = surf(Color(0.2, 0.2, 0.2), Color(0.12, 0.12, 0.12), 0.5, 0.0, 1.0, 0.0, 0.6)
	mats.concrete_old = surf(Color(0.22, 0.2, 0.18), Color(0.12, 0.1, 0.09), 0.7, 0.0, 0.3, 1.5, 0.9)
	mats.metal_dark = std(Color(0.08, 0.085, 0.09), 0.45, 0.7)
	mats.metal_rust = surf(Color(0.22, 0.12, 0.07), Color(0.1, 0.07, 0.05), 0.7, 0.4)
	mats.pipe = surf(Color(0.35, 0.34, 0.3), Color(0.22, 0.21, 0.19), 0.45, 0.5, 0.0, 0.0, 0.4)
	mats.fence = std(Color(0.1, 0.1, 0.1), 0.5, 0.6)
	mats.tower = surf(Color(0.42, 0.41, 0.38), Color(0.3, 0.29, 0.27), 0.5, 0.3, 0.3, 1.25, 0.7)
	mats.tank_white = surf(Color(0.55, 0.56, 0.56), Color(0.42, 0.43, 0.44), 0.45, 0.2, 0.3, 0.0, 0.6)
	mats.plant_wall = surf(Color(0.34, 0.31, 0.28), Color(0.22, 0.2, 0.18), 0.7, 0.1, 0.0, 2.0, 0.8)
	mats.floor_epoxy = surf(Color(0.17, 0.17, 0.16), Color(0.1, 0.1, 0.1), 0.35, 0.0, 0.5, 4.0, 0.4)
	mats.package = surf(Color(0.33, 0.3, 0.24), Color(0.25, 0.22, 0.17), 0.45, 0.4, 0.0, 1.2, 0.6)
	mats.package_dark = std(Color(0.12, 0.11, 0.1), 0.4, 0.8)
	mats.metal_hot = surf(Color(0.18, 0.13, 0.1), Color(0.1, 0.08, 0.07), 0.5, 0.7, 0.0, 0.0, 0.3, Color(0.6, 0.18, 0.04), 0.25)
	mats.duct = surf(Color(0.28, 0.26, 0.23), Color(0.18, 0.17, 0.15), 0.6, 0.5, 0.0, 1.0, 0.7)
	mats.duct_hot = surf(Color(0.25, 0.2, 0.17), Color(0.15, 0.12, 0.1), 0.6, 0.5, 0.0, 1.0, 0.9)
	mats.stack = surf(Color(0.19, 0.18, 0.17), Color(0.11, 0.105, 0.1), 0.6, 0.1, 0.2, 3.0, 0.9)
	mats.cabinet = surf(Color(0.4, 0.42, 0.4), Color(0.3, 0.32, 0.3), 0.5, 0.3, 0.0, 0.6, 0.4)
	mats.white_wall = surf(Color(0.5, 0.53, 0.56), Color(0.42, 0.45, 0.48), 0.55, 0.0, 0.0, 1.2, 0.25)
	mats.hall_wall = surf(Color(0.05, 0.055, 0.065), Color(0.03, 0.03, 0.035), 0.6, 0.1, 0.0, 2.5, 0.3)
	mats.room_wall = surf(Color(0.6, 0.6, 0.58), Color(0.55, 0.55, 0.53), 0.8, 0.0, 0.0, 0.0, 0.1)
	mats.floor_wood = surf(Color(0.3, 0.22, 0.15), Color(0.24, 0.17, 0.11), 0.5, 0.0, 0.0, 0.0, 0.2)
	mats.door_dark = std(Color(0.03, 0.03, 0.035), 0.4, 0.5)
	mats.door_lit = surf(Color(0.3, 0.32, 0.3), Color(0.25, 0.27, 0.25), 0.4, 0.2, 0.0, 0.0, 0.2, Color(0.4, 0.9, 0.75), 0.6)
	mats.water_warm = surf(Color(0.02, 0.02, 0.02), Color(0.01, 0.01, 0.01), 0.04, 0.0, 0.0, 0.0, 0.0)
	mats.lamp_cyan = emissive(Color("7fe6ff"), 6.0)
	mats.lamp_sodium = emissive(Color("ff9a3c"), 5.0)
	mats.lamp_cold = emissive(Color("cfe4ff"), 3.0)
	mats.louvre_glow = emissive(Color("ff8a30"), 2.2)
	mats.louvre_glow.albedo_texture = louvre_tex()
	mats.green_line = emissive(Color("3fd27a"), 0.7)
	mats.gold = std(Color(0.75, 0.55, 0.2), 0.3, 0.9)
	mats.gold.emission_enabled = true
	mats.gold.emission = Color(0.9, 0.6, 0.2)
	mats.gold.emission_energy_multiplier = 0.35
	mats.stone_sign = surf(Color(0.1, 0.12, 0.12), Color(0.06, 0.07, 0.07), 0.6, 0.0, 0.7, 0.0, 0.3)
	mats.screen_dark = std(Color(0.01, 0.015, 0.02), 0.2, 0.1)
	mats.screen_dim = emissive(Color(0.08, 0.3, 0.35), 0.6)
	mats.hull = surf(Color(0.4, 0.43, 0.42), Color(0.2, 0.24, 0.24), 0.7, 0.0, 0.4, 0.0, 1.0)
	mats.hull_band = surf(Color(0.35, 0.12, 0.08), Color(0.2, 0.08, 0.06), 0.7, 0.0, 0.3)
	mats.wood = surf(Color(0.28, 0.22, 0.16), Color(0.18, 0.14, 0.1), 0.8, 0.0, 0.5)
	mats.rack = surf(Color(0.06, 0.065, 0.07), Color(0.04, 0.045, 0.05), 0.4, 0.6, 0.0, 0.6, 0.1)
	mats.risers = surf(Color(0.05, 0.052, 0.06), Color(0.03, 0.032, 0.036), 0.45, 0.2, 0.0, 1.15, 0.2)
	mats.risers.set_shader_parameter("rim_color", Color(0.09, 0.13, 0.24))
	mats.risers.set_shader_parameter("face_glow", Color(0.018, 0.025, 0.05))
	mats.risers.set_shader_parameter("top_glow", Color(0.03, 0.038, 0.06))
	mats.rack_hall = surf(Color(0.035, 0.038, 0.045), Color(0.025, 0.027, 0.032), 0.35, 0.6, 0.0, 0.5, 0.1)
	mats.rack_hall.set_shader_parameter("rim_color", Color(0.12, 0.18, 0.34))
	mats.rack_hall.set_shader_parameter("top_glow", Color(0.05, 0.07, 0.12))
	mats.package.set_shader_parameter("rim_color", Color(0.12, 0.06, 0.02))
	mats.none = std(Color(0, 0, 0))
	mats.patrol_paint = surf(Color(0.55, 0.42, 0.12), Color(0.22, 0.2, 0.17), 0.8, 0.0, 0.0, 0.0, 0.0)
	mats.patrol_paint.set_shader_parameter("noise_scale", 6.0)
	mats.intake = surf(Color(0.3, 0.29, 0.26), Color(0.2, 0.19, 0.17), 0.7, 0.3, 0.0, 1.0, 0.6)
	mats.grille = std(Color(0.06, 0.06, 0.06), 0.8, 0.4)
	mats.grille.albedo_texture = louvre_tex()
	mats.grille.uv1_scale = Vector3(1, 6, 1)
	mats.wall_glow = emissive(Color(0.55, 0.22, 0.05), 0.35)
	mats.grating = surf(Color(0.16, 0.15, 0.13), Color(0.1, 0.1, 0.09), 0.5, 0.7, 0.0, 0.25, 0.4)
	mats.rail = std(Color(0.55, 0.45, 0.12), 0.5, 0.5)
	mats.gantry = surf(Color(0.5, 0.38, 0.1), Color(0.35, 0.26, 0.08), 0.5, 0.5, 0.0, 0.0, 0.6)
	mats.dial_face = std(Color(0.85, 0.84, 0.78), 0.5)
	mats.needle = std(Color(0.1, 0.1, 0.1), 0.5)
	mats.bed = std(Color(0.78, 0.78, 0.76), 0.9)
	mats.white_tech = std(Color(0.88, 0.9, 0.92), 0.4, 0.05)
	make_mats_v2()


# ======================================================================== env
func build_env():
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_height = 3.0
	env.fog_height_density = 0.02
	env.volumetric_fog_length = 48
	env.volumetric_fog_detail_spread = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.1
	cur_mood = MOODS.reef.duplicate()
	apply_mood(cur_mood)


func apply_mood(m: Dictionary):
	env.background_color = m.bg
	env.ambient_light_color = m.amb
	env.ambient_light_energy = m.amb_e
	env.fog_light_color = m.fog
	env.fog_density = m.fog_d
	env.fog_sky_affect = m.fog_sky
	env.tonemap_exposure = m.exp
	env.volumetric_fog_density = m.vfog
	env.volumetric_fog_albedo = m.vfog_c
	if work_light:
		# creative mode: flat working light so the whole level can be seen, indoors too
		env.ambient_light_color = Color(0.80, 0.85, 0.92)
		env.ambient_light_energy = 0.85
		env.fog_density = 0.0
		env.fog_sky_affect = 0.0
		env.tonemap_exposure = 1.0
		env.volumetric_fog_density = 0.0


## Creative mode only (L): a shadowless overhead light plus bright ambient, no fog, no rain. Off = the night as designed.
var work_light := false
var work_sun: DirectionalLight3D

func set_work_light(on: bool):
	if main.thermal.on:
		return
	work_light = on
	if work_sun == null:
		work_sun = DirectionalLight3D.new()
		work_sun.rotation_degrees = Vector3(-58.0, 32.0, 0.0)
		work_sun.light_color = Color(1.0, 0.98, 0.94)
		work_sun.light_energy = 0.9
		work_sun.shadow_enabled = false
		add_child(work_sun)
	work_sun.visible = on
	calm_surfaces(on)
	env.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	apply_mood(cur_mood)
	if on:
		env.background_color = Color(0.30, 0.37, 0.45)
	rain.visible = (not on) and cur_mood.get("rain", true)


## Called every frame by the host: find the zone, ease the mood toward it.
func update_zone(p: Vector3, dt: float):
	var z := ""
	var mood := "reef"
	for zz in L.zones:
		if p.x >= zz.min[0] and p.x <= zz.max[0] and p.y >= zz.min[1] and p.y <= zz.max[1] and p.z >= zz.min[2] and p.z <= zz.max[2]:
			z = zz.id
			mood = zz.mood
	zone = z
	var want: Dictionary = MOODS[mood]
	var k := clampf(dt * 1.5, 0.0, 1.0)
	target_mood = mood
	for key in ["bg", "amb", "fog", "vfog_c"]:
		cur_mood[key] = (cur_mood[key] as Color).lerp(want[key], k)
	for key in ["amb_e", "fog_d", "fog_sky", "exp", "vfog"]:
		cur_mood[key] = lerpf(cur_mood[key], want[key], k)
	cur_mood.rain = want.rain
	if not main.thermal.on:
		apply_mood(cur_mood)
		if work_light:
			env.background_color = Color(0.30, 0.37, 0.45)
		rain.visible = want.rain and not work_light


func snap_mood(p: Vector3):
	cur_mood = {}
	for zz in L.zones:
		if p.x >= zz.min[0] and p.x <= zz.max[0] and p.y >= zz.min[1] and p.y <= zz.max[1] and p.z >= zz.min[2] and p.z <= zz.max[2]:
			cur_mood = MOODS[zz.mood].duplicate()
			target_mood = zz.mood
	if cur_mood.is_empty():
		cur_mood = MOODS.reef.duplicate()
	if not main.thermal.on:
		apply_mood(cur_mood)
		if work_light:
			env.background_color = Color(0.30, 0.37, 0.45)
		rain.visible = cur_mood.rain and not work_light


## G: high = SSR, SSAO, volumetric fog, shadows on the few chosen lights, full rain.
## low = none of those, half the rain, smaller shadow atlas (the host also drops the 3D resolution to 75%).
func quality(high: bool):
	env.ssr_enabled = high
	env.ssao_enabled = high
	env.ssil_enabled = false
	env.volumetric_fog_enabled = high
	env.glow_bloom = 0.04 if high else 0.0
	for l in shadow_lights:
		l.shadow_enabled = high
	rain.amount = 5000 if high else 2000
	get_viewport().positional_shadow_atlas_size = 2048 if high else 1024


# ======================================================================== helpers
func mesh(parent: Node3D, m: Mesh, material: Material, p: Vector3, temp: float, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = null
	if material:
		mi.set_surface_override_material(0, material)
	mi.position = p
	mi.rotation = rot
	mi.scale = scl
	mi.set_meta("temp", temp)
	parent.add_child(mi)
	return mi

func box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func cyl_mesh(top: float, bottom: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func sphere_mesh(r: float, seg := 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s

func collider(parent: Node, center: Vector3, size: Vector3, yaw := 0.0, climb := true, occluder := false) -> CollisionShape3D:
	var b := BoxShape3D.new()
	b.size = size.max(Vector3.ONE * 0.01)
	var c := CollisionShape3D.new()
	c.shape = b
	c.position = center
	c.rotation.y = yaw
	parent.add_child(c)
	var aabb := AABB(center - size * 0.5, size)
	if absf(yaw) > 0.01:
		aabb = Transform3D(Basis(Vector3.UP, yaw), center) * AABB(-size * 0.5, size)
	colliders.append(aabb)
	if occluder:
		occluders.append(aabb)
	if not climb:
		main.player.no_climb.append(aabb)
	return c

func static_body(parent: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	parent.add_child(b)
	return b

func label(parent: Node3D, text: String, p: Vector3, yaw: float, size := 40, col := Color(0.75, 0.85, 0.86), px := 0.005, shaded := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.shaded = shaded
	l.double_sided = false
	l.position = p
	l.rotation.y = yaw
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_to_group("no_thermal")
	parent.add_child(l)
	return l

func light(p: Vector3, c: Color, energy: float, rng_m: float, shadow := false, spot := false, dir := Vector3.DOWN, angle := 30.0) -> Light3D:
	var l: Light3D
	if spot:
		var s := SpotLight3D.new()
		s.spot_range = rng_m
		s.spot_angle = angle
		s.spot_attenuation = 1.0
		l = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = rng_m
		o.omni_attenuation = 1.3
		l = o
	l.position = p
	l.light_color = c
	l.light_energy = energy
	l.light_volumetric_fog_energy = 0.6
	l.shadow_enabled = shadow
	add_child(l)
	if spot:
		l.look_at_from_position(p, p + dir, Vector3.FORWARD if absf(dir.y) > 0.99 else Vector3.UP)
	lights.append(l)
	if shadow:
		shadow_lights.append(l)
	return l

## A unit tapered cylinder oriented from a to b (for MultiMesh branches).
func seg_xform(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var y := b - a
	var len := y.length()
	if len < 0.001:
		return Transform3D(Basis().scaled(Vector3(r, 0.001, r)), a)
	var yn := y / len
	var ref := Vector3.RIGHT if absf(yn.x) < 0.9 else Vector3.FORWARD
	var x := yn.cross(ref).normalized()
	var z := x.cross(yn).normalized()
	return Transform3D(Basis(x * r, y, z * r), (a + b) * 0.5)

func multimesh(parent: Node3D, m: Mesh, material: Material, xforms: Array, temp: float, colors := []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = null
	if material:
		var key := "%d:%d" % [m.get_instance_id(), material.get_instance_id()]
		if not mesh_cache.has(key):
			var dup: PrimitiveMesh = m.duplicate()
			dup.material = material
			mesh_cache[key] = dup
		mm.mesh = mesh_cache[key]
	mmi.set_meta("temp", temp)
	parent.add_child(mmi)
	return mmi

func v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# ======================================================================== sea
func build_sea():
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 700)
	pm.subdivide_width = 180
	pm.subdivide_depth = 120
	var m := ShaderMaterial.new()
	m.shader = SEA
	sea = MeshInstance3D.new()
	sea.mesh = pm
	sea.set_surface_override_material(0, m)
	sea.position = Vector3(0, float(L.meta.sea_y0), 140.0 - 350.0)
	var cuts: Array = []
	for c in L.get("v2", {}).get("sea_cuts", []):
		cuts.append(Vector4(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	var n := mini(cuts.size(), 16)
	while cuts.size() < 16:
		cuts.append(Vector4(0, 0, 0, 0))
	m.set_shader_parameter("cuts", cuts.slice(0, 16))
	m.set_shader_parameter("n_cuts", n)
	sea.set_meta("sea", true)
	sea.set_meta("temp", float(L.meta.sea_temp))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func set_tide(level: int, animate := true):
	var y := float(L.meta.sea_y0) + float(L.meta.tide_step) * level
	if animate:
		create_tween().tween_property(sea, "position:y", y, 3.0).set_trans(Tween.TRANS_SINE)
	else:
		sea.position.y = y


# ======================================================================== reef
func build_reef():
	var R: Dictionary = L.reef
	var hex := cyl_mesh(1.0, 1.0, 0.22, 6)
	var branch := cyl_mesh(0.62, 1.0, 1.0, 7)
	# hubs
	for h in R.hubs:
		var c := v3(h.pos)
		var node := Node3D.new()
		node.name = "hub_%d" % h.i
		add_child(node)
		hub_nodes[int(h.i)] = node
		var treads := []
		var sp := 0.98
		for qi in range(-4, 5):
			for qj in range(-4, 5):
				var x := (qi + 0.5 * (qj % 2)) * sp
				var z := qj * sp * 0.866
				if Vector2(x, z).length() > float(h.r) - 0.25:
					continue
				var r := rng.randf_range(0.5, 0.6)
				treads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, 1.0 + rng.randf() * 0.4, r)), c + Vector3(x, -0.11 + rng.randf_range(-0.02, 0.015), z)))
		multimesh(node, hex, mats.tread, treads, 30.0)
		var br := []
		grow_tree(br, c, 1.6, 0.42, 5, float(h.r) * 0.75, 1.0)
		multimesh(node, branch, mats.coral, br, 30.0)
		var body := static_body(node)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = float(h.r)
		cyl.height = 0.6
		cs.shape = cyl
		cs.position = c + Vector3(0, -0.3, 0)
		body.add_child(cs)
		colliders.append(AABB(c + Vector3(-h.r, -0.6, -h.r), Vector3(h.r * 2, 0.6, h.r * 2)))
	# paths, as two sinkable halves
	for p in R.paths:
		build_path(p, hex, branch)
	build_spur(R, hex, branch)
	build_stations(R)
	for col in R.columns:
		build_column(col)
	build_boat(R.boat)
	build_bones()
	build_console()
	build_beacons(R.beacons)


## A topology-optimised support: one root in the seabed, splitting twice, ending in the tread underside.
func grow_tree(out: Array, top: Vector3, spread: float, r0: float, tips: int, radius: float, thick: float):
	var root := top + Vector3(rng.randf_range(-0.6, 0.6), -4.2, rng.randf_range(-0.6, 0.6))
	var mid := top + Vector3(rng.randf_range(-0.3, 0.3), -1.25 - rng.randf() * 0.35, rng.randf_range(-0.3, 0.3))
	out.append(seg_xform(root, mid, r0 * thick))
	var n2 := 2 + rng.randi() % 2
	for i in n2:
		var a := TAU * (i + rng.randf() * 0.5) / n2
		var knee := mid + Vector3(cos(a) * spread * 0.45, 0.9 + rng.randf() * 0.3, sin(a) * spread * 0.45)
		out.append(seg_xform(mid, knee, r0 * 0.62 * thick))
		for j in maxi(1, tips / n2):
			var b := a + rng.randf_range(-0.9, 0.9)
			var d := rng.randf_range(0.3, 1.0) * radius
			var tip := Vector3(top.x + cos(b) * d, top.y - 0.2, top.z + sin(b) * d)
			out.append(seg_xform(knee, tip, r0 * 0.36 * thick))


func build_path(p: Dictionary, hex: Mesh, branch: Mesh):
	var pts: Array = p.pts.map(func(a): return v3(a))
	var n := pts.size()
	var mid := n / 2
	var v7: bool = p.v7
	var mat: Material = mats.coral_v7 if v7 else mats.coral
	var w := 1.6
	for half in ["a", "b"]:
		var i0 := 0 if half == "a" else mid
		var i1 := mid if half == "a" else n - 1
		var node := Node3D.new()
		node.name = "path_%d%s_%s" % [int(p.fork) + 1, p.side, half]
		add_child(node)
		var treads := []
		var br := []
		var barn := []
		var body := static_body(node)
		for i in range(i0, i1 + 1):
			var c: Vector3 = pts[i]
			var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side := Vector3(-d.z, 0, d.x)
			var k := 3 if v7 else 2
			for j in k:
				var off := (j - (k - 1) * 0.5) * (0.62 if v7 else 0.78) + rng.randf_range(-0.12, 0.12)
				var r := rng.randf_range(0.62, 0.8) if v7 else rng.randf_range(0.46, 0.6)
				var along := rng.randf_range(-0.25, 0.25)
				var q := c + side * off + d * along + Vector3(0, -0.11 + rng.randf_range(-0.03, 0.02), 0)
				treads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, 1.0 + (0.8 if v7 else 0.2) * rng.randf(), r)), q))
				if v7 and rng.randf() < 0.7:
					for b in 3:
						var bp := q + Vector3(rng.randf_range(-r, r), 0.06 + rng.randf() * 0.04, rng.randf_range(-r, r)) * Vector3(1, 1, 1)
						var bs := rng.randf_range(0.04, 0.09)
						barn.append(Transform3D(Basis().scaled(Vector3(bs, bs * 0.7, bs)), bp))
			if (i - i0) % 2 == 0:
				grow_tree(br, c + Vector3(0, -0.1, 0), 1.2, 0.36 if v7 else 0.22, 4, 0.9, 1.9 if v7 else 1.0)
				if v7:
					for b in 10:
						var t := br[br.size() - 1 - (b % 3)] as Transform3D
						var bp := t.origin + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3))
						var bs := rng.randf_range(0.05, 0.12)
						barn.append(Transform3D(Basis().scaled(Vector3(bs, bs, bs)), bp))
			if i < i1:
				var e: Vector3 = pts[i + 1]
				var mc := (c + e) * 0.5 + Vector3(0, -0.2, 0)
				var len := c.distance_to(e) + 0.35
				var yaw := atan2(e.x - c.x, e.z - c.z)
				collider(body, mc, Vector3(w, 0.4, len), yaw)
		multimesh(node, hex, mats.tread if not v7 else mat, treads, 30.0)
		multimesh(node, branch, mat, br, 30.0)
		if barn.size() > 0:
			multimesh(node, sphere_mesh(1.0, 8), mats.barnacle, barn, 30.0)
		halves["%d:%s:%s" % [int(p.fork), p.side, half]] = {"node": node, "body": body, "base_y": 0.0}
		if half == "a":
			# the mouth: carved sign, version carving, lamps
			var spec := {"min": int(p.min), "lit": p.lit, "v7": v7}
			var RS: Dictionary = S.reef.sign
			var t: String = (RS.left if p.side == "L" else RS.right) + " · " + RS.min % spec.min
			if spec.lit:
				t += "\n" + RS.lit
			if v7:
				t += "\n" + RS.v7
			var sp := v3(p.sign)
			var post := mesh(node, box_mesh(Vector3(0.12, 1.0, 0.12)), mats.stone_sign, sp + Vector3(0, 0.5, 0), 30.0)
			var slab := mesh(node, box_mesh(Vector3(0.95, 0.62, 0.1)), mats.stone_sign, sp + Vector3(0, 1.1, 0), 30.0, Vector3(-0.15, float(p.sign_yaw), 0))
			var lab := label(node, t, sp + Vector3(0, 1.1, 0) + Basis(Vector3.UP, float(p.sign_yaw)) * Vector3(0, 0, 0.056), float(p.sign_yaw), 44, Color(0.62, 0.82, 0.84, 0.95), 0.0036)
			lab.rotation.x = -0.15
			path_signs["%d:%s" % [int(p.fork), p.side]] = lab
			var vk: String = "v7" if v7 else "v9"
			var cv := label(node, S.reef.version[vk] % [int(p.rid), int(p.grown)], v3(p.carve) + Vector3(0, 0.02, 0), float(p.carve_yaw), 30, Color(0.55, 0.65, 0.66, 0.7), 0.004)
			cv.rotation.x = -PI / 2
			for lp in p.lamps:
				build_lamp(node, v3(lp))


func build_lamp(parent: Node3D, p: Vector3):
	mesh(parent, cyl_mesh(0.035, 0.05, 1.3), mats.metal_dark, p + Vector3(0, 0.65, 0), 30.0)
	var head := mesh(parent, sphere_mesh(0.09), mats.lamp_cyan, p + Vector3(0, 1.36, 0), 33.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := light(p + Vector3(0, 1.25, 0), Color("52e3ff"), 2.4, 7.5)
	streak(p, Color(0.3, 0.85, 1.0), 0.45, 0.6, 7.0)
	lamp_heads.append(head)
	l.reparent(parent)


func build_spur(R: Dictionary, hex: Mesh, branch: Mesh):
	var pts: Array = R.spur.map(func(a): return v3(a))
	var node := Node3D.new()
	node.name = "spur"
	add_child(node)
	var treads := []
	var br := []
	var body := static_body(node)
	for i in pts.size():
		var c: Vector3 = pts[i]
		for j in 2:
			var r := rng.randf_range(0.55, 0.75)
			treads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, 1.4, r)), c + Vector3(rng.randf_range(-0.4, 0.4), -0.11, rng.randf_range(-0.4, 0.4))))
		if i % 2 == 0:
			grow_tree(br, c, 1.0, 0.36, 3, 0.8, 1.8)
		if i < pts.size() - 1:
			var e: Vector3 = pts[i + 1]
			collider(body, (c + e) * 0.5 + Vector3(0, -0.2, 0), Vector3(1.5, 0.4, c.distance_to(e) + 0.4), atan2(e.x - c.x, e.z - c.z))
	multimesh(node, hex, mats.coral_v7, treads, 30.0)
	multimesh(node, branch, mats.coral_v7, br, 30.0)


func build_stations(R: Dictionary):
	for st in R.station_props:
		var f := int(st.fork)
		var hub: Node3D = hub_nodes[f + 1]
		var c := v3(st.frame)
		# golden frame: two posts and a lintel, faintly lit from within
		for sx in [-1.25, 1.25]:
			mesh(hub, box_mesh(Vector3(0.12, 2.6, 0.12)), mats.gold, c + Vector3(sx, 1.3, 0), 30.0)
		mesh(hub, box_mesh(Vector3(2.62, 0.12, 0.12)), mats.gold, c + Vector3(0, 2.6, 0), 30.0)
		mesh(hub, box_mesh(Vector3(2.62, 0.04, 0.04)), mats.gold, c + Vector3(0, 0.03, 0), 30.0)
		# the frame's gold lies faintly in the wet treads
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 1.0)
		gt.gradient = Gradient.new()
		gt.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		rm.albedo_texture = gt
		rm.albedo_color = Color(0.5, 0.33, 0.1, 0.5)
		var refl := mesh(hub, box_mesh(Vector3(3.2, 0.002, 1.8)), rm, c + Vector3(0, 0.012, 0.6), 30.0)
		refl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		refl.add_to_group("no_thermal")
		var sp := v3(st.sign)
		mesh(hub, box_mesh(Vector3(0.12, 1.0, 0.12)), mats.stone_sign, sp + Vector3(0, 0.5, 0), 30.0)
		mesh(hub, box_mesh(Vector3(1.1, 0.7, 0.1)), mats.stone_sign, sp + Vector3(0, 1.15, 0), 30.0, Vector3(-0.15, 0, 0))
		var lab := label(hub, "", sp + Vector3(0, 1.15, 0.056), 0.0, 40, Color(0.98, 0.82, 0.5), 0.0042)
		lab.rotation.x = -0.15
		station_labels[f] = lab
		# tide gauge: a white pole with a black tick per tide step, standing in the water
		var g := v3(st.gauge)
		var pole := Node3D.new()
		hub.add_child(pole)
		mesh(pole, box_mesh(Vector3(0.1, 2.6, 0.05)), std(Color(0.8, 0.8, 0.76), 0.6), g + Vector3(0, -0.6, 0), 30.0)
		for k in 7:
			var y := float(L.meta.sea_y0) + float(L.meta.tide_step) * k
			mesh(pole, box_mesh(Vector3(0.16, 0.025, 0.06)), std(Color(0.05, 0.05, 0.05)), Vector3(g.x, y, g.z), 30.0)
		gauges.append(pole)
		var gl := light(c + Vector3(0, 2.3, 0.4), Color("ffc46b"), 0.5, 4.0)
		gl.reparent(hub)


func build_column(col: Dictionary):
	var p := v3(col.pos)
	var node := Node3D.new()
	add_child(node)
	var br := []
	# a squat column of fused branches, taller than the treads so something can stand behind it
	for i in 5:
		var a := TAU * i / 5.0
		var o := Vector3(cos(a) * 0.32, 0, sin(a) * 0.32)
		br.append(seg_xform(p + o * 1.6 + Vector3(0, -3.0, 0), p + o + Vector3(0, 0.75 + rng.randf() * 0.15, 0), 0.24))
	br.append(seg_xform(p + Vector3(0, -3.0, 0), p + Vector3(0, 0.9, 0), 0.42))
	multimesh(node, cyl_mesh(0.7, 1.0, 1.0, 7), mats.coral, br, 30.0)
	columns["%d:%s" % [int(col.fork), col.side]] = {"pos": p, "hide": v3(col.hide), "step_out": v3(col.step_out)}


func build_console():
	var p := v3(L.anchors.reef_console)
	var hub: Node3D = hub_nodes[9]
	var base := Vector3(p.x, tread_y, p.z)
	mesh(hub, box_mesh(Vector3(0.5, 1.4, 0.35)), mats.stone_sign, base + Vector3(0, 0.7, 0), 30.0)
	var scr := mesh(hub, box_mesh(Vector3(0.44, 0.3, 0.02)), mats.screen_dim, base + Vector3(0, 1.25, 0.18), 34.0, Vector3(-0.3, 0, 0))
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := light(base + Vector3(0, 1.3, 0.5), Color("52e3ff"), 0.35, 2.5)
	l.reparent(hub)


func build_bones():
	var p := v3(L.anchors.look_bones)
	var br := []
	for i in 9:
		var root := p + Vector3(rng.randf_range(-1.6, 1.6), -2.5, rng.randf_range(-1.2, 1.2))
		var a := root
		for s in 4:
			var b := a + Vector3(rng.randf_range(-0.5, 0.5), 0.55 + rng.randf() * 0.2, rng.randf_range(-0.5, 0.5))
			b.y = minf(b.y, tread_y - 0.12)
			br.append(seg_xform(a, b, 0.11 - s * 0.018))
			if rng.randf() < 0.6:
				var c := b + Vector3(rng.randf_range(-0.5, 0.5), 0.35, rng.randf_range(-0.5, 0.5))
				c.y = minf(c.y, tread_y - 0.1)
				br.append(seg_xform(b, c, 0.05))
			a = b
	multimesh(self, cyl_mesh(0.7, 1.0, 1.0, 6), mats.bone, br, 30.0)


func build_beacons(list: Array):
	var heads := []
	var i := 0
	for b in list:
		var p := v3(b)
		var br := []
		grow_tree(br, p, 1.6, 0.3, 4, 1.4, 1.2)
		multimesh(self, cyl_mesh(0.62, 1.0, 1.0, 6), mats.coral, br, 30.0)
		heads.append(Transform3D(Basis().scaled(Vector3.ONE * 0.11), p + Vector3(0, 0.25, 0)))
		if i < 16 or i % 3 == 0:
			light(p + Vector3(0, 0.6, 0), Color("52e3ff"), 1.3, 7.0)
		streak(p, Color(0.3, 0.85, 1.0), 0.5, 0.5, 9.0)
		i += 1
	var m := multimesh(self, sphere_mesh(1.0, 8), mats.lamp_cyan, heads, 33.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func build_boat(B: Dictionary):
	var c := v3(B.center)
	var node := Node3D.new()
	node.name = "boat"
	node.position = c
	node.rotation.y = float(B.yaw) * 0.0
	add_child(node)
	var deck := float(B.deck_y)
	# coral lifting the hull: thick v7 growth, dated 2040-2041
	var br := []
	for i in 9:
		var x := rng.randf_range(-3.5, 3.5)
		var z := rng.randf_range(-1.0, 1.0)
		var top := Vector3(x, deck - 1.4, z)
		grow_tree(br, top, 1.4, 0.38, 4, 1.2, 1.8)
	multimesh(node, cyl_mesh(0.62, 1.0, 1.0, 7), mats.coral_v7, br, 30.0)
	# hull: lofted sections, slightly listing
	var hull := Node3D.new()
	hull.rotation = Vector3(0, 0, 0.06)
	node.add_child(hull)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var secs := []
	var n := 12
	for i in n + 1:
		var u := float(i) / n           # 0 = stern (x=-4.8), 1 = bow (x=+5.2)
		var x := lerpf(-4.8, 5.2, u)
		var half := 1.55 * (1.0 - pow(maxf(0.0, u - 0.55) / 0.45, 1.8)) if u > 0.55 else 1.55 * (0.88 + 0.12 * u / 0.55)
		half = maxf(half, 0.04)
		var keel := deck - 1.7 + 0.5 * pow(maxf(0.0, u - 0.7) / 0.3, 2.0)
		var top := deck + 0.35 + 0.35 * pow(u, 3.0)
		secs.append([Vector3(x, top, -half), Vector3(x, deck - 0.6, -half * 0.96), Vector3(x, keel, 0), Vector3(x, deck - 0.6, half * 0.96), Vector3(x, top, half)])
	for i in n:
		for k in 4:
			var a: Vector3 = secs[i][k]
			var b: Vector3 = secs[i][k + 1]
			var c2: Vector3 = secs[i + 1][k + 1]
			var d: Vector3 = secs[i + 1][k]
			st.add_vertex(a); st.add_vertex(c2); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c2)
	st.generate_normals()
	var hm := st.commit()
	var hi := MeshInstance3D.new()
	hi.mesh = hm
	hi.set_surface_override_material(0, mats.hull)
	hi.set_meta("temp", 30.0)
	hull.add_child(hi)
	var hull2 := hi.duplicate()
	hull2.scale = Vector3(1, 1, -1)   # inner face so the hull is solid from both sides
	hull.add_child(hull2)
	# rust band and name: 宁海 07 is part of the look text; the hull only carries the weathered band
	mesh(hull, box_mesh(Vector3(9.0, 0.18, 3.0)), mats.hull_band, Vector3(0.2, deck - 0.05, 0), 30.0)
	# deck (the colliders live in world space: the body is not under the moved node)
	var body := static_body(self)
	mesh(hull, box_mesh(Vector3(9.4, 0.12, 2.9)), mats.wood, Vector3(0.1, deck, 0), 30.0)
	collider(body, c + Vector3(0.1, deck - 0.1, 0), Vector3(9.4, 0.3, 2.9))
	# boarding steps from the spur (west, -x side), grown coral steps
	for k in 4:
		var sx := -4.9 - k * 0.55
		var y := deck - 0.3 * (k + 1)
		mesh(node, cyl_mesh(0.5, 0.55, 0.26, 6), mats.coral_v7, Vector3(sx, y - 0.13, 0.3), 30.0)
		collider(body, c + Vector3(sx, y - 0.2, 0.3), Vector3(0.8, 0.4, 1.2))
	# wheelhouse
	var wh := Vector3(1.5, deck, 0)
	var whm := surf(Color(0.5, 0.52, 0.5), Color(0.34, 0.36, 0.35), 0.7, 0.0, 0.3, 0.0, 1.0)
	for part in [[Vector3(1.5, 1.05, 0), Vector3(3.0, 2.1, 0.08), Vector3(0, 0, -1.2)],
			[Vector3(1.5, 1.05, 0), Vector3(3.0, 2.1, 0.08), Vector3(0, 0, 1.2)],
			[Vector3(0, 1.05, 0), Vector3(0.08, 2.1, 2.48), Vector3(3.0, 0, 0)]]:
		mesh(node, box_mesh(part[1]), whm, wh + part[2] + Vector3(0, part[0].y, 0), 30.0)
		collider(body, c + wh + part[2] + Vector3(0, part[0].y, 0), part[1], 0.0, false, true)
	# west wall with a door gap
	mesh(node, box_mesh(Vector3(0.08, 2.1, 0.7)), whm, wh + Vector3(0, 1.05, -0.9), 30.0)
	mesh(node, box_mesh(Vector3(0.08, 2.1, 0.7)), whm, wh + Vector3(0, 1.05, 0.9), 30.0)
	mesh(node, box_mesh(Vector3(0.08, 0.35, 1.1)), whm, wh + Vector3(0, 1.93, 0), 30.0)
	collider(body, c + wh + Vector3(0, 1.05, -0.9), Vector3(0.08, 2.1, 0.7), 0.0, false, true)
	collider(body, c + wh + Vector3(0, 1.05, 0.9), Vector3(0.08, 2.1, 0.7), 0.0, false, true)
	mesh(node, box_mesh(Vector3(3.2, 0.1, 2.6)), whm, wh + Vector3(1.5, 2.15, 0), 30.0)
	# windows (dark glass strips)
	mesh(node, box_mesh(Vector3(0.02, 0.5, 1.8)), mats.screen_dark, wh + Vector3(3.05, 1.55, 0), 30.0)
	# marker wall (north inner wall): the brown marker text the look describes
	var marks: Array = S.ui.boat_wall_marks
	var wl := label(node, marks[0], wh + Vector3(1.6, 1.55, -1.14), 0.0, 52, Color(0.42, 0.27, 0.16), 0.004, true)
	var wl2 := label(node, marks[1], wh + Vector3(1.6, 1.25, -1.14), 0.0, 40, Color(0.42, 0.27, 0.16), 0.004, true)
	wl.double_sided = false
	wl2.double_sided = false
	# console, relay with solar lead, drawer
	mesh(node, box_mesh(Vector3(0.6, 0.9, 2.2)), whm, wh + Vector3(2.65, 0.45, 0), 30.0)
	collider(body, c + wh + Vector3(2.65, 0.45, 0), Vector3(0.6, 0.9, 2.2))
	var relay := mesh(node, box_mesh(Vector3(0.16, 0.08, 0.12)), std(Color(0.15, 0.17, 0.16), 0.5), wh + Vector3(2.5, 0.94, 0.55), 33.0)
	relay.set_meta("dyn", true)
	relay_led = mesh(node, sphere_mesh(0.012, 6), emissive(Color("52e3ff"), 4.0), wh + Vector3(2.42, 0.99, 0.55), 33.0)
	mesh(node, box_mesh(Vector3(1.2, 0.04, 0.8)), std(Color(0.05, 0.07, 0.12), 0.2, 0.4), wh + Vector3(1.5, 2.24, 0), 34.0, Vector3(0, 0, 0.12))
	var drawer := mesh(node, box_mesh(Vector3(0.42, 0.18, 0.5)), mats.wood, wh + Vector3(2.32, 0.6, 0.95 - 0.3), 30.0)
	drawer.name = "drawer"
	var probe := mesh(node, cyl_mesh(0.008, 0.008, 0.3, 6), std(Color(0.7, 0.7, 0.72), 0.3, 0.9), wh + Vector3(2.28, 0.7, 0.62), 30.0, Vector3(0, 0, PI / 2))
	probe.name = "probe"
	# a faint, cold light in the wheelhouse so the wall can be read
	var l := light(c + wh + Vector3(1.4, 1.9, 0), Color("9fdcff"), 0.35, 3.2)
	l.reparent(node)


# ======================================================================== generic entities
func entity(e: Dictionary):
	var t: String = e.type
	match t:
		"box":
			var p := v3(e.pos)
			var s := v3(e.size)
			var yaw := float(e.get("yaw", 0.0))
			if e.get("visible", true):
				var mi := mesh(par(e), box_mesh(s), mats.get(e.get("mat", "none"), mats.none), p, float(e.get("temp_c", 29.5)), Vector3(0, yaw, 0))
				if e.has("thermal_target"):
					mi.set_meta("target", e.thermal_target)
				if e.get("mat", "") in ["lamp_cyan", "lamp_sodium", "lamp_cold", "louvre_glow", "green_line"]:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if e.get("collide", false) is Dictionary:
				collider(static_body(self), p, s, yaw, e.collide.climb, e.collide.occluder)
		"cyl":
			var p := v3(e.pos)
			mesh(par(e), cyl_mesh(float(e.r), float(e.r), float(e.h), 12), mats.get(e.mat, mats.none), p + Vector3(0, float(e.h) * 0.5, 0), float(e.get("temp_c", 29.5)))
		"cyl_h":
			var p := v3(e.pos)
			var rot := Vector3(PI / 2, 0, 0) if e.axis == "z" else Vector3(0, 0, PI / 2)
			mesh(par(e), cyl_mesh(float(e.r), float(e.r), float(e.len), 16), mats.get(e.mat, mats.none), p, float(e.get("temp_c", 29.5)), rot)
		"light":
			var c := Color(e.color)
			var lt := light(v3(e.pos), c, float(e.energy), float(e.range), e.get("shadow", false), e.get("kind", "omni") == "spot", v3(e.get("dir", [0, -1, 0])), float(e.get("angle", 30.0)))
			lt.set_meta("section", e.get("section", ""))
			if e.has("zone"):
				lt.reparent(par(e), true)
		"tower":
			build_tower(e)
		"stack":
			build_stack(e)
		"dial_panel":
			build_dials(e)
		"tap":
			var p := v3(e.pos)
			mesh(self, cyl_mesh(0.03, 0.03, 0.9), mats.pipe, p + Vector3(0, 0.45, 0), 26.0)
			mesh(self, box_mesh(Vector3(0.16, 0.05, 0.05)), mats.pipe, p + Vector3(0.06, 0.88, 0), 26.0)
			mesh(self, cyl_mesh(0.035, 0.035, 0.03), std(Color(0.1, 0.35, 0.7), 0.4), p + Vector3(0, 0.94, 0), 26.0)
		"lng_panel":
			var p := v3(e.pos)
			var yaw := float(e.yaw)
			mesh(self, box_mesh(Vector3(1.4, 2.0, 0.3)), mats.cabinet, p + Vector3(0, 1.0, 0), 22.0, Vector3(0, yaw, 0))
			var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.17)
			mesh(self, box_mesh(Vector3(0.9, 0.35, 0.02)), mats.screen_dark, p + Vector3(0, 1.6, 0) + fwd, 30.0, Vector3(0, yaw, 0))
			label(self, S.reads.stack.public, p + Vector3(0, 1.6, 0) + fwd * 1.06, yaw, 64, Color("6dff9e"), 0.004)
			mesh(self, cyl_mesh(0.12, 0.12, 2.6), std(Color(0.75, 0.78, 0.8), 0.3, 0.8), p + Vector3(1.4, 1.3, 0), 12.0)
		"console":
			var p := v3(e.pos)
			var yaw := float(e.yaw)
			mesh(self, box_mesh(Vector3(2.2, 1.0, 0.8)), mats.cabinet, p + Vector3(0, 0.5, 0), 31.0, Vector3(0, yaw, 0))
			mesh(self, box_mesh(Vector3(2.0, 0.04, 0.6)), mats.screen_dim, p + Vector3(0, 1.02, 0.05), 33.0, Vector3(-0.35, yaw, 0))
			collider(static_body(self), p + Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.8), yaw)
			if e.get("read", "") != "":
				build_dials({"read": e.read, "pos": [p.x + 1.6, p.y, p.z + 0.1], "yaw": yaw, "public_key": e.public_key, "small": true})
		"public_screen":
			var p := v3(e.pos)
			var yaw := float(e.yaw)
			mesh(self, box_mesh(Vector3(float(e.w), float(e.h), 0.1)), mats.screen_dark, p, 34.0, Vector3(0, yaw, 0))
			label(self, lookup(e.key), p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.06), yaw, 120, Color("6dff9e"), 0.006)
		"nameplate":
			var p := v3(e.pos)
			mesh(self, box_mesh(Vector3(0.32, 0.16, 0.01)), std(Color(0.7, 0.72, 0.74), 0.3, 0.9), p, 34.5, Vector3(0, float(e.yaw), 0))
		"racks":
			build_racks(e)
		"door_gap":
			var p := v3(e.pos)
			var yaw := float(e.yaw)
			mesh(self, box_mesh(Vector3(0.06, 2.2, 1.0)), mats.white_wall, p + Vector3(-0.05, 1.1, 0), 24.0)
			var gap := mesh(self, box_mesh(Vector3(0.05, 2.1, 0.03)), mats.screen_dark, p + Vector3(-0.08, 1.05, 0.52), float(e.temp_c) + 0.0)
			gap.set_meta("temp", 26.5)
			gap.set_meta("target", "door_gap")
			var glow := mesh(self, box_mesh(Vector3(0.04, 0.02, 1.0)), emissive(Color(0.9, 0.85, 0.7), 1.2), p + Vector3(-0.09, 0.005, 0), 26.0)
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# the door is closed (the warm gap shows in narrow thermal) and swings open when she is close
			room_door = Node3D.new()
			room_door.position = p + Vector3(-0.03, 0, 0.5)
			add_child(room_door)
			var door := mesh(room_door, box_mesh(Vector3(0.05, 2.1, 1.0)), mats.white_wall, Vector3(0, 1.05, -0.5), 24.0)
			door.name = "room_door"
		"bed":
			var p := v3(e.pos)
			mesh(self, box_mesh(Vector3(2.0, 0.45, 0.95)), mats.bed, p + Vector3(0, 0.225, 0), 28.0)
			mesh(self, box_mesh(Vector3(1.4, 0.12, 0.9)), std(Color(0.72, 0.74, 0.78), 0.95), p + Vector3(-0.25, 0.5, 0), 29.0)
			var pil := mesh(self, box_mesh(Vector3(0.45, 0.12, 0.7)), std(Color(0.9, 0.9, 0.88), 0.95), p + Vector3(0.7, 0.52, 0), 30.5)
			for sz in [-0.15, 0.15]:
				var spot := mesh(self, cyl_mesh(0.11, 0.11, 0.01, 12), mats.none, p + Vector3(0.7, 0.6, sz), 39.0)
				spot.set_meta("dyn", true)
				pillow_spots.append(spot)
				spot.visible = false
				spot.set_meta("thermal_only", true)
				spot.add_to_group("thermal_only")
			collider(static_body(self), p + Vector3(0, 0.3, 0), Vector3(2.0, 0.6, 0.95))
			# a reading lamp left on, low and warm
			mesh(self, cyl_mesh(0.08, 0.12, 0.2, 12), emissive(Color(1.0, 0.8, 0.55), 2.0), p + Vector3(1.25, 0.75, -0.7), 30.0)
			light(p + Vector3(1.1, 0.95, -0.5), Color(1.0, 0.8, 0.55), 1.4, 4.5, true)
		"schedule_screen":
			var p := v3(e.pos)
			mesh(self, box_mesh(Vector3(1.2, 0.75, 0.04)), emissive(Color(0.05, 0.09, 0.16), 1.5), p, 32.0, Vector3(0, float(e.yaw), 0))
			light(p + Vector3(0, 0, -0.8), Color(0.55, 0.7, 1.0), 0.9, 4.0)
			schedule_label = label(self, "", p + Vector3(0, 0, -0.03), PI, 22, Color(0.75, 0.88, 1.0), 0.0016)
			schedule_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			schedule_label.width = 600
			schedule_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		"podium":
			var p := v3(e.pos)
			mesh(self, cyl_mesh(float(e.r), float(e.r) + 0.1, 0.35, 32), std(Color(0.3, 0.31, 0.33), 0.25, 0.4), p + Vector3(0, 0.175, 0), 27.0)
			var ring := mesh(self, cyl_mesh(float(e.r) + 0.12, float(e.r) + 0.12, 0.02, 48), emissive(Color(0.7, 0.8, 1.0), 1.2), p + Vector3(0, 0.02, 0), 27.0)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			collider(static_body(self), p + Vector3(0, 0.175, 0), Vector3(float(e.r) * 1.4, 0.35, float(e.r) * 1.4))
		"big_screen":
			var p := v3(e.pos)
			mesh(self, box_mesh(Vector3(float(e.w), float(e.h), 0.2)), emissive(Color(0.07, 0.12, 0.2), 1.6), p, 30.0)
			light(p + Vector3(0, 0, 4.0), Color(0.45, 0.6, 1.0), 2.5, 26.0)
			big_screen_label = label(self, "", p + Vector3(0, 0, 0.12), 0.0, 96, Color(0.75, 0.85, 1.0, 0.85), 0.02)
		"risers":
			build_risers(e)
		"floor_line":
			var pts: Array = e.pts.map(func(a): return v3(a))
			for i in pts.size() - 1:
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var m := mesh(self, box_mesh(Vector3(float(e.w), 0.006, a.distance_to(b) + float(e.w))), mats.get(e.mat), (a + b) * 0.5, 30.0, Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"exit_door":
			build_exit_door(e)
		"light_cone":
			var p := v3(e.pos)
			var h := float(e.h)
			var cm := StandardMaterial3D.new()
			cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			cm.albedo_color = Color(0.75, 0.82, 1.0, float(e.energy))
			cm.proximity_fade_enabled = true
			cm.proximity_fade_distance = 4.0
			cm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			cm.distance_fade_min_distance = 3.0
			cm.distance_fade_max_distance = 12.0
			cm.disable_receive_shadows = true
			var cone := mesh(self, cyl_mesh(0.25, float(e.r), h, 32), cm, p - Vector3(0, h * 0.5, 0), 27.0)
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cone.add_to_group("no_thermal")
		"steam":
			steam(v3(e.pos), int(e.amount), float(e.size), Vector3(0.3, 0.6, 0.4))
		"sample_port":
			var p := v3(e.pos)
			mesh(par(e), cyl_mesh(0.07, 0.07, 0.25, 12), mats.metal_hot, p, 120.0, Vector3(0, 0, PI / 2))
			mesh(par(e), cyl_mesh(0.1, 0.1, 0.04, 12), mats.pipe, p + Vector3(0.12, 0, 0), 90.0, Vector3(0, 0, PI / 2))
		"boxes", "sign", "label", "device", "model", "cleaner":
			v2_entity(e)
		_:
			push_warning("layout: unknown entity type " + t)


func lookup(key: String):
	var cur = S
	for k in key.split("."):
		cur = cur[int(k)] if cur is Array else cur[k]
	return cur


func build_tower(e: Dictionary):
	var p := v3(e.pos)
	var r := float(e.r)
	var h := float(e.h)
	var node := Node3D.new()
	node.position = p
	add_child(node)
	mesh(node, cyl_mesh(r, r, h, 24), mats.tower, Vector3(0, h * 0.5, 0), 46.0)
	mesh(node, cyl_mesh(0.4, r, 1.6, 24), mats.tower, Vector3(0, h + 0.8, 0), 46.0)
	for k in range(1, int(h / 2.5)):
		mesh(node, cyl_mesh(r + 0.07, r + 0.07, 0.14, 24), mats.metal_dark, Vector3(0, k * 2.5, 0), 44.0)
	# ladder cage on the yard side
	mesh(node, box_mesh(Vector3(0.5, h, 0.04)), mats.metal_dark, Vector3(0, h * 0.5, r + 0.3), 40.0)
	mesh(node, cyl_mesh(0.18, 0.18, h * 0.8, 10), mats.pipe, Vector3(r * 0.75, h * 0.4, r * 0.75), 44.0)
	var b := static_body(self)
	collider(b, p + Vector3(0, h * 0.5, 0), Vector3(r * 1.6, h, r * 1.6), 0.0, false, true)


func build_stack(e: Dictionary):
	var p := v3(e.pos)
	var r := float(e.r)
	var h := float(e.h)
	var node := Node3D.new()
	node.position = p
	add_child(node)
	var stack := mesh(node, cyl_mesh(r * 0.72, r, h, 28), mats.stack, Vector3(0, h * 0.5, 0), 312.0)
	stack.set_meta("target", "stack")
	for k in [0.3, 0.6, 0.85]:
		var rr := lerpf(r, r * 0.72, k) + 0.25
		mesh(node, cyl_mesh(rr, rr, 0.3, 28), mats.metal_dark, Vector3(0, h * k, 0), 200.0)
	# the only red in the chapter: one dot at the top of the stack
	var dot := mesh(node, sphere_mesh(0.45), emissive(Color(1.0, 0.08, 0.04), 14.0, true), Vector3(0, h + 0.4, 0), 40.0)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := glow_card(node, Vector3(0, h + 0.4, 0), 9.0, Color(1.0, 0.1, 0.05), 0.9)
	g.name = "red_glow"
	# exhaust and steam where rain meets it
	steam(p + Vector3(0, h + 0.6, 0), 60, 3.2, Vector3(0.5, 1.5, 0.2))
	collider(static_body(self), p + Vector3(0, h * 0.5, 0), Vector3(r * 1.6, h, r * 1.6), 0.0, false, true)


func glow_card(parent: Node3D, p: Vector3, size: float, c: Color, e: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.set_surface_override_material(0, m)
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_thermal")
	parent.add_child(mi)
	return mi


## A reflection streak on the sea below a light (see streak.gdshader). Follows the tide.
func streak(p: Vector3, c: Color, e: float, width: float, length: float):
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	q.center_offset = Vector3(0, 0, -0.5)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/streak.gdshader")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.set_surface_override_material(0, m)
	mi.scale = Vector3(width, 1, length)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = length
	mi.add_to_group("no_thermal")
	sea.add_child(mi)
	mi.global_position = Vector3(p.x, sea.global_position.y + 0.2, p.z)
	streaks.append(mi)


func steam(p: Vector3, amount: int, size: float, drift: Vector3):
	var vapor := GPUParticles3D.new()
	vapor.position = p
	vapor.amount = amount
	vapor.lifetime = 9.0
	vapor.preprocess = 9.0
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vapor.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 80, 80))
	var c := ParticleProcessMaterial.new()
	c.direction = Vector3.UP
	c.spread = 12
	c.gravity = drift * 0.3
	c.initial_velocity_min = 2.0
	c.initial_velocity_max = 3.5
	c.scale_min = 1.0
	c.scale_max = 2.4
	c.damping_min = 0.2
	c.damping_max = 0.4
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	c.color_ramp = ramp
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 2.5))
	var sct := CurveTexture.new()
	sct.curve = sc
	c.scale_curve = sct
	vapor.process_material = c
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.85, 0.78, 0.72)
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(0.5, 1.0)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	m.albedo_texture = radial
	q.material = m
	vapor.draw_pass_1 = q
	vapor.add_to_group("no_thermal")
	steams.append(vapor)
	add_child(vapor)


func build_dials(e: Dictionary):
	var R: Dictionary = S.reads[e.read]
	var p := v3(e.pos)
	var yaw := float(e.yaw)
	var bs := Basis(Vector3.UP, yaw)
	var small: bool = e.get("small", false)
	var node := Node3D.new()
	node.position = p
	node.rotation.y = yaw
	add_child(node)
	if not small:
		mesh(node, box_mesh(Vector3(1.4, 2.0, 0.4)), mats.cabinet, Vector3(0, 1.0, -0.2), 40.0)
		collider(static_body(self), p + bs * Vector3(0, 1.0, -0.2), Vector3(1.4, 2.0, 0.4), yaw, false, true)
	var dials: Array = R.analog
	var n := dials.size()
	for i in n:
		var d: Dictionary = dials[i]
		var x := (i - (n - 1) * 0.5) * 0.5
		var y := 1.45 if not small else 1.1
		var face := mesh(node, cyl_mesh(0.17, 0.17, 0.03, 24), mats.dial_face, Vector3(x, y, 0.03), 32.0, Vector3(PI / 2, 0, 0))
		mesh(node, cyl_mesh(0.19, 0.19, 0.02, 24), mats.metal_dark, Vector3(x, y, 0.015), 32.0, Vector3(PI / 2, 0, 0))
		# the needle sits at about two-thirds of the scale, a real reading
		var needle := mesh(node, box_mesh(Vector3(0.012, 0.15, 0.006)), mats.needle, Vector3(x, y, 0.05), 32.0)
		needle.rotation.z = -0.6
		needle.position += Vector3(0.06, 0.04, 0)
		var txt := "%s\n%s %s" % [d.dial, str(d.value) if float(d.value) != int(d.value) else str(int(d.value)), d.unit]
		label(node, txt, Vector3(x, y - 0.3, 0.05), 0.0, 22, Color(0.9, 0.9, 0.85), 0.0028, true)
	# a pool of light at the read point: a small hooded lamp above the dials, readable from 2 m
	var lamp_y := (2.25 if not small else 1.75)
	mesh(node, box_mesh(Vector3(0.5, 0.06, 0.18)), mats.metal_dark, Vector3(0, lamp_y, 0.12), 30.0)
	mesh(node, box_mesh(Vector3(0.44, 0.015, 0.12)), emissive(Color(1.0, 0.9, 0.72), 3.0), Vector3(0, lamp_y - 0.035, 0.12), 45.0)
	var pl := light(p + bs * Vector3(0, lamp_y - 0.15, 0.55), Color(1.0, 0.88, 0.7), 1.5, 3.8)
	pl.reparent(node)
	# public display: only 正常 / 达标 ✓
	mesh(node, box_mesh(Vector3(0.6, 0.22, 0.02)), mats.screen_dark, Vector3(0, (1.85 if not small else 1.4), 0.03), 33.0)
	label(node, lookup(e.public_key), Vector3(0, (1.85 if not small else 1.4), 0.045), 0.0, 40, Color("6dff9e"), 0.004)


func build_racks(e: Dictionary):
	var unit_w := float(e.unit_w)
	var boxes := []
	var leds := []
	var lcols := []
	for row in e.rows:
		var a := v3(row.from)
		var b := v3(row.to)
		var n := int(a.distance_to(b) / unit_w)
		for i in n:
			var c := a.lerp(b, (i + 0.5) / n)
			boxes.append(Transform3D(Basis().scaled(Vector3(unit_w * 0.96, float(row.h), float(row.d))), c + Vector3(0, float(row.h) * 0.5, 0)))
			for side in [-1.0, 1.0]:
				for k in 6:
					var lp := c + Vector3(rng.randf_range(-0.2, 0.2), 0.3 + k * 0.32, side * (float(row.d) * 0.5 + 0.005))
					leds.append(Transform3D(Basis().scaled(Vector3(0.06, 0.025, 0.004)), lp))
					lcols.append(Color(0.3, 0.9, 0.6) if rng.randf() < 0.75 else Color(0.45, 0.7, 1.0))
		# floor guide strips along both sides of each row, and a cold rim light at each row end
		var len := a.distance_to(b)
		for side in [-1.0, 1.0]:
			var gs := mesh(self, box_mesh(Vector3(len, 0.01, 0.05)), emissive(Color(0.35, 0.6, 1.0), 1.6), (a + b) * 0.5 + Vector3(0, 0.012, side * (float(row.d) * 0.5 + 0.35)), 30.0)
			gs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gs.name = "rack_strip"    # lane F: on the rack feed (glow.gd keeps it lit when the lighting section is off)
		mesh(self, box_mesh(Vector3(0.04, float(row.h), float(row.d))), emissive(Color(0.5, 0.72, 1.0), 1.2), b + Vector3(0.02, float(row.h) * 0.5, 0), 30.0).name = "rack_rim"
	multimesh(self, box_mesh(Vector3.ONE), mats.rack, boxes, float(e.temp_c))
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(4.0, 4.0, 4.0)
	var mmi := multimesh(self, box_mesh(Vector3.ONE), lm, leds, float(e.temp_c), lcols)
	for row in e.rows:
		var b := v3(row.to)
		light(b + Vector3(1.2, 0.4, 0), Color(0.45, 0.65, 1.0), 0.9, 7.0)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Choir risers in a U around the podium: tiers (walkable), rack cabinets at the back of each tier,
## and exactly `lights` indicator lights spread over the cabinets (one MultiMesh, per-instance colour).
func build_risers(e: Dictionary):
	var pod := v3(e.pod)
	var boxes := []
	var slots := []          # [center, facing yaw]
	var body := static_body(self)
	var g := float(L.meta.ground_y)
	var tiers: Array = e.tiers
	for t in tiers:
		var y := float(t.y)
		var d := float(t.depth)
		var x0 := float(t.x0)
		var x1 := float(t.x1)
		var zn := float(t.zn)
		var zs := float(t.zs)
		# west, north, east blocks of this tier (solid from the floor to its top)
		var parts := [
			[Vector3(x0 + d * 0.5, (g + y) * 0.5, (zn + zs) * 0.5), Vector3(d, y - g, zs - zn), PI / 2, "w"],
			[Vector3((x0 + x1) * 0.5, (g + y) * 0.5, zn + d * 0.5), Vector3(x1 - x0, y - g, d), 0.0, "n"],
			[Vector3(x1 - d * 0.5, (g + y) * 0.5, (zn + zs) * 0.5), Vector3(d, y - g, zs - zn), -PI / 2, "e"]]
		for p in parts:
			# each block is cut where an aisle stair passes through it
			for sub in cut_aisle(p[0], p[1], p[3], pod):
				mesh(self, box_mesh(sub[1]), mats.risers, sub[0], 27.0)
				collider(body, sub[0], sub[1], 0.0, true, true)
		# a thin cold line along the front edge of each tier: the risers read as steps in the dark
		var edge := emissive(Color(0.35, 0.5, 1.0), 2.4)
		for ed in [[Vector3(x0 + d, y + 0.01, (zn + d + zs) * 0.5), Vector3(0.04, 0.02, zs - zn - d)],
				[Vector3((x0 + x1) * 0.5, y + 0.01, zn + d), Vector3(x1 - x0 - 2 * d, 0.02, 0.04)],
				[Vector3(x1 - d, y + 0.01, (zn + d + zs) * 0.5), Vector3(0.04, 0.02, zs - zn - d)]]:
			var em := mesh(self, box_mesh(ed[1]), edge, ed[0], 27.0)
			em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			em.name = "rack_tier_edge"    # lane F: the copies' tiers are on the rack feed
		# cabinets on the back 0.9 m of each part, facing the podium
		var cw := 0.72
		var segs := [
			[Vector3(x0 + 0.45, y, zs - 0.5), Vector3(x0 + 0.45, y, zn + d), PI / 2],
			[Vector3(x0 + d, y, zn + 0.45), Vector3(x1 - d, y, zn + 0.45), 0.0],
			[Vector3(x1 - 0.45, y, zn + d), Vector3(x1 - 0.45, y, zs - 0.5), -PI / 2]]
		for s in segs:
			var a: Vector3 = s[0]
			var b: Vector3 = s[1]
			var n := int(a.distance_to(b) / cw)
			for i in n:
				var c := a.lerp(b, (i + 0.5) / n)
				if in_aisle(c, pod, 0.5):
					continue
				var bs := Basis(Vector3.UP, s[2])
				boxes.append(Transform3D(bs.scaled(Vector3(cw * 0.94, 2.0, 0.85)), c + Vector3(0, 1.0, 0)))
				slots.append([c, s[2]])
	multimesh(self, box_mesh(Vector3.ONE), mats.rack_hall, boxes, float(e.temp_c))
	build_aisles(tiers, pod)
	# exactly N lights, spread evenly over the cabinet fronts
	var N := int(e.lights)
	var xf := []
	var cols := []
	var per := N / slots.size()
	var extra := N - per * slots.size()
	for i in slots.size():
		var c: Vector3 = slots[i][0]
		var bs := Basis(Vector3.UP, slots[i][1])
		var k := per + (1 if i < extra else 0)
		for j in k:
			var col := j % 2
			var row := j / 2
			var lp := c + bs * Vector3(-0.16 + col * 0.32, 0.45 + row * 0.42, 0.43)
			xf.append(Transform3D(bs.scaled(Vector3(0.13, 0.07, 0.01)), lp))
			cols.append(Color(0.4, 0.78, 1.0))
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(2.0, 2.0, 2.0)
	hall_lights = multimesh(self, box_mesh(Vector3.ONE), lm, xf, float(e.temp_c), cols)
	hall_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall_light_count = hall_lights.multimesh.instance_count
	# low cold light grazing the tier fronts from the floor, so the steps read as masses from the door
	var t0: Dictionary = tiers[0]
	for q in [Vector3(float(t0.x0) + float(t0.depth) + 3.0, g + 0.3, pod.z + 4.0), Vector3(pod.x, g + 0.3, float(t0.zn) + float(t0.depth) + 3.0), Vector3(float(t0.x1) - float(t0.depth) - 3.0, g + 0.3, pod.z + 4.0)]:
		light(q, Color(0.35, 0.5, 1.0), 1.6, 16.0)
	# cold light raking along the U from above, so the cabinets show as silhouettes between the points
	var top_y := float(tiers[tiers.size() - 1].y) + 12.0
	for t in [tiers[2], tiers[5]]:
		for q in [Vector3(float(t.x0) + 1.0, top_y, (float(t.zn) + float(t.zs)) * 0.5), Vector3((float(t.x0) + float(t.x1)) * 0.5, top_y, float(t.zn) + 1.0), Vector3(float(t.x1) - 1.0, top_y, (float(t.zn) + float(t.zs)) * 0.5)]:
			light(q, Color(0.4, 0.55, 1.0), 0.45, 22.0)
	print("Rehearsal hall: %d cabinets, %d lights" % [slots.size(), hall_light_count])


const AISLE_W := 1.6

func in_aisle(c: Vector3, pod: Vector3, margin := 0.0) -> bool:
	var half := AISLE_W * 0.5 + margin
	return absf(c.z - (pod.z - 2.0)) < half and absf(c.x - pod.x) > 3.0 or absf(c.x - pod.x) < half and c.z < pod.z - 3.0


## Split a riser block around the aisle that crosses it.
func cut_aisle(c: Vector3, sz: Vector3, kind: String, pod: Vector3) -> Array:
	var axis := 0 if kind == "n" else 2
	var gc := pod.x if kind == "n" else pod.z - 2.0
	var lo := c[axis] - sz[axis] * 0.5
	var hi := c[axis] + sz[axis] * 0.5
	var g0 := gc - AISLE_W * 0.5
	var g1 := gc + AISLE_W * 0.5
	if g1 <= lo or g0 >= hi:
		return [[c, sz]]
	var out := []
	for seg in [[lo, g0], [g1, hi]]:
		if seg[1] - seg[0] > 0.05:
			var nc := c
			var ns := sz
			nc[axis] = (seg[0] + seg[1]) * 0.5
			ns[axis] = seg[1] - seg[0]
			out.append([nc, ns])
	return out


## Aisle stairs up the U (west, north, east): 4 steps per tier, each nose with a thin cold light. Walkable.
func build_aisles(tiers: Array, pod: Vector3):
	var body := static_body(self)
	var g := float(L.meta.ground_y)
	var edge := emissive(Color(0.45, 0.6, 1.0), 2.0)
	var stair_m: Material = mats.risers
	for aisle in ["w", "n", "e"]:
		var prev_y := g
		for t in tiers:
			var y := float(t.y)
			var d := float(t.depth)
			for k in 4:
				var sy := prev_y + (y - prev_y) * (k + 1) / 4.0
				var frac := (k + 0.5) / 4.0
				var c: Vector3
				var sz: Vector3
				match aisle:
					"w":
						c = Vector3(float(t.x0) + d - d * frac, (g + sy) * 0.5, pod.z - 2.0)
						sz = Vector3(d / 4.0 + 0.02, sy - g, AISLE_W)
					"e":
						c = Vector3(float(t.x1) - d + d * frac, (g + sy) * 0.5, pod.z - 2.0)
						sz = Vector3(d / 4.0 + 0.02, sy - g, AISLE_W)
					"n":
						c = Vector3(pod.x, (g + sy) * 0.5, float(t.zn) + d - d * frac)
						sz = Vector3(AISLE_W, sy - g, d / 4.0 + 0.02)
				mesh(self, box_mesh(sz), stair_m, c, 27.0)
				collider(body, c, sz, 0.0, true, false)
				var nose := mesh(self, box_mesh(Vector3(sz.x if aisle == "n" else 0.03, 0.015, sz.z if aisle != "n" else 0.03)), edge,
					Vector3(c.x + (sz.x * 0.5 if aisle == "w" else (-sz.x * 0.5 if aisle == "e" else 0.0)), sy + 0.008, c.z + (sz.z * 0.5 if aisle == "n" else 0.0)), 27.0)
				nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				nose.name = "rack_aisle_nose"    # lane F: on the rack feed with the tiers
			prev_y = y


func build_silhouette_fx():
	for g in L.glows:
		glow_card(self, v3(g), 46.0, Color(1.0, 0.45, 0.12), 0.22)
	# the plant's light lies on the sea all the way to her: long broken orange streaks
	var lz := float(L.meta.reef_z[1])
	for x in [-6.0, 6.0, 16.0]:
		streak(Vector3(x, 0, lz - 8.0), Color(1.0, 0.45, 0.15), 0.22, 7.0, 12.0)   # runs north only to the breakwater (it used to run on under the plant)
	var gl := light(v3(L.glows[0]) + Vector3(0, 6, 8), Color("ff8a30"), 4.0, 60.0)
	gl.light_volumetric_fog_energy = 2.0


func build_rain():
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.1, 16)
	pm.gravity = Vector3(1, -3, 0.2)
	pm.direction = Vector3(0.07, -1, 0)
	pm.spread = 1
	pm.initial_velocity_min = 12
	pm.initial_velocity_max = 15
	var drop := BoxMesh.new()
	drop.size = Vector3(0.006, 0.17, 0.006)
	var m := ShaderMaterial.new()
	m.shader = RAIN
	drop.material = m
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.amount = 5000
	rain.lifetime = 0.9
	rain.preprocess = 0.9
	rain.visibility_aabb = AABB(Vector3(-18, -18, -18), Vector3(36, 22, 36))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.add_to_group("no_thermal")
	add_child(rain)


# ======================================================================== runtime
## Sink or raise one half of a path. Sunk halves lose collision.
func set_half(f: int, side: String, half: String, up: bool, animate := true):
	var h = halves.get("%d:%s:%s" % [f, side, half])
	if h == null:
		return
	var node: Node3D = h.node
	var body: StaticBody3D = h.body
	var want := 0.0 if up else -1.6
	body.collision_layer = 1 if up else 0
	for c in body.get_children():
		(c as CollisionShape3D).disabled = not up
	if animate and node.is_inside_tree():
		create_tween().tween_property(node, "position:y", want, 2.2 if not up else 0.6).set_trans(Tween.TRANS_SINE)
	else:
		node.position.y = want
	h.up = up

func half_up(f: int, side: String, half: String) -> bool:
	var h = halves.get("%d:%s:%s" % [f, side, half])
	return h != null and h.get("up", true)


func set_schedule(lines: Array):
	if schedule_label:
		schedule_label.text = "\n".join(lines)


## The two exit doors: a frame, a sliding panel (solid until the exit phase), a thin gap strip whose temperature
## is what stands behind it, and a sign that lights up when the exit begins.
func build_exit_door(e: Dictionary):
	var p := v3(e.pos)
	var yaw := float(e.yaw)
	var node := Node3D.new()
	node.position = p
	node.rotation.y = yaw
	add_child(node)
	var lit: bool = e.lit
	var frame_m: Material = mats.gold if false else std(Color(0.12, 0.13, 0.15), 0.4, 0.6)
	for sx in [-1.08, 1.08]:
		mesh(node, box_mesh(Vector3(0.14, 2.55, 0.5)), frame_m, Vector3(sx, 1.275, 0), 27.0)
	mesh(node, box_mesh(Vector3(2.3, 0.16, 0.5)), frame_m, Vector3(0, 2.48, 0), 27.0)
	var panel := Node3D.new()
	node.add_child(panel)
	var pm: Material = mats.door_lit if lit else mats.door_dark
	var pmi := mesh(panel, box_mesh(Vector3(2.0, 2.38, 0.08)), pm, Vector3(0, 1.2, 0), 26.5)
	pmi.set_meta("target", "exit_" + String(e.side))
	pmi.set_meta("dyn", true)
	var body := StaticBody3D.new()
	panel.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 2.4, 0.3)
	cs.shape = bs
	cs.position = Vector3(0, 1.2, 0)
	body.add_child(cs)
	# the gap under and beside the door: warm if something waits behind it
	var gap := mesh(node, box_mesh(Vector3(2.0, 0.03, 0.06)), emissive(Color(0.9, 0.9, 1.0) if lit else Color(0.2, 0.25, 0.35), 0.8 if lit else 0.2), Vector3(0, 0.02, -0.06), 27.0)
	gap.set_meta("target", "exit_" + String(e.side))
	gap.set_meta("dyn", true)
	var gap2 := mesh(node, box_mesh(Vector3(0.03, 2.3, 0.06)), mats.none, Vector3(1.0, 1.2, -0.06), 27.0)
	gap2.set_meta("target", "exit_" + String(e.side))
	gap2.set_meta("dyn", true)
	if not lit:
		# the dark door is still findable: a thin cold edge on the frame and a dying emergency strip at the threshold
		var edge := emissive(Color(0.45, 0.55, 0.7), 0.9)
		for sx in [-1.0, 1.0]:
			mesh(node, box_mesh(Vector3(0.02, 2.4, 0.02)), edge, Vector3(sx * 1.0, 1.2, -0.26), 27.0)
		mesh(node, box_mesh(Vector3(2.02, 0.02, 0.02)), edge, Vector3(0, 2.4, -0.26), 27.0)
		var strip := mesh(node, box_mesh(Vector3(1.8, 0.012, 0.06)), emissive(Color(0.55, 0.8, 0.65), 1.4), Vector3(0, 0.01, -0.9), 27.0)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dying_strips.append(strip)
		var corr := light(node.global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0.25, -1.0), Color(0.5, 0.75, 0.65), 0.25, 3.0)
		corr.reparent(node)
	var sign := label(node, "", Vector3(0, 2.95, -0.3), PI, 40, Color(0.75, 0.95, 0.9) if lit else Color(0.6, 0.68, 0.8), 0.006)
	sign.visible = false
	exit_doors[String(e.side)] = {"node": node, "panel": panel, "body": body, "gaps": [gap, gap2], "sign": sign, "open": false, "pos": p}


func set_exit_open(side: String, open: bool):
	var d: Dictionary = exit_doors[side]
	if d.open == open:
		return
	d.open = open
	(d.body as StaticBody3D).collision_layer = 0 if open else 1
	(d.body.get_child(0) as CollisionShape3D).disabled = open
	create_tween().tween_property(d.panel, "position:x", 2.1 if open else 0.0, 0.9).set_trans(Tween.TRANS_SINE)


func tick_door(p: Vector3, dt: float):
	if room_door == null:
		return
	var near := Vector2(p.x - room_door.position.x, p.z - (room_door.position.z - 0.5)).length() < 1.8
	room_door.rotation.y = move_toward(room_door.rotation.y, -1.45 if near else 0.0, dt * 2.5)


## The pillow keeps his warmth for a while: 39 °C, cooling toward 30 over a few minutes of play.
func tick_pillow(dt: float):
	pillow_t += dt
	var T := 30.0 + 9.0 * exp(-pillow_t / 420.0)
	for sp in pillow_spots:
		main.thermal.set_temp(sp, T)


func tick(t: float):
	for st in dying_strips:
		# a failing tube: mostly on, dropping out now and then
		st.visible = fmod(t * 1.7, 5.3) > 0.35 and fmod(t * 3.1, 2.9) > 0.08
	if relay_led:
		relay_led.visible = fmod(t, 3.0) < 0.15


# ======================================================================== 北岸 2.0 (step A): zones, props, pipes, signs, devices
var zone_nodes := {}                 # zone id -> Node3D holding that zone's detail (hidden by graph distance)
var prop_counts := {}                # zone id -> instances, for the report

func make_mats_v2():
	mats.grating_see = StandardMaterial3D.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var bar := (x % 8) < 2 or (y % 16) < 2
			img.set_pixel(x, y, Color(0.22, 0.21, 0.19, 1.0) if bar else Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	mats.grating_see.albedo_texture = tex
	mats.grating_see.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mats.grating_see.alpha_scissor_threshold = 0.5
	mats.grating_see.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.grating_see.uv1_triplanar = true
	mats.grating_see.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mats.grating_see.metallic = 0.6
	mats.grating_see.roughness = 0.5
	mats.asphalt = surf(Color(0.1, 0.1, 0.1), Color(0.06, 0.06, 0.065), 0.55, 0.0, 0.8, 0.0, 0.5)
	mats.floor_white = surf(Color(0.62, 0.63, 0.62), Color(0.55, 0.56, 0.55), 0.35, 0.0, 0.0, 1.2, 0.1)
	mats.cabinet_v7 = surf(Color(0.36, 0.38, 0.3), Color(0.25, 0.27, 0.2), 0.6, 0.3, 0.0, 0.5, 0.8)
	mats.pod = surf(Color(0.62, 0.6, 0.52), Color(0.45, 0.44, 0.38), 0.45, 0.3, 0.0, 1.0, 0.4)
	mats.booth = surf(Color(0.5, 0.5, 0.48), Color(0.4, 0.4, 0.38), 0.6, 0.0, 0.2, 1.0, 0.5)
	mats.water_cold = std(Color(0.025, 0.05, 0.06), 0.45, 0.0)
	mats.water_cold.metallic_specular = 0.25
	mats.frost = std(Color(0.85, 0.88, 0.9), 0.9)
	mats.frost.emission_enabled = true
	mats.frost.emission = Color(0.5, 0.55, 0.6)
	mats.frost.emission_energy_multiplier = 0.15
	mats.pipe_hot = std(Color(0.58, 0.58, 0.56), 0.45, 0.6)
	mats.pipe_cold = surf(Color(0.18, 0.32, 0.36), Color(0.12, 0.22, 0.25), 0.3, 0.3, 0.9, 0.0, 0.3)
	mats.pipe_dark = std(Color(0.12, 0.13, 0.12), 0.5, 0.6)
	mats.pipe_insul = std(Color(0.7, 0.7, 0.68), 0.35, 0.7)
	mats.cable = std(Color(0.03, 0.03, 0.03), 0.6, 0.0)
	mats.crate = surf(Color(0.33, 0.27, 0.18), Color(0.24, 0.19, 0.12), 0.8, 0.0, 0.0, 0.0, 0.6)
	mats.locker = std(Color(0.3, 0.36, 0.4), 0.5, 0.5)
	mats.paint_yellow = std(Color(0.62, 0.5, 0.1), 0.7)
	mats.tray = std(Color(0.42, 0.43, 0.42), 0.45, 0.7)
	mats.glow_blue = emissive(Color(0.35, 0.55, 1.0), 2.5)
	mats.lamp_amber = emissive(Color("ffb347"), 3.0)
	mats.lamp_green = emissive(Color(0.3, 1.0, 0.55), 2.0)
	mats.lamp_warm = emissive(Color(1.0, 0.85, 0.6), 3.0)
	mats.screen_amber = emissive(Color(0.75, 0.55, 0.2), 1.2)
	mats.window_glow = emissive(Color(0.55, 0.65, 0.75), 0.6)
	mats.container = StandardMaterial3D.new()
	mats.container.vertex_color_use_as_albedo = true
	mats.container.roughness = 0.6
	mats.container.metallic = 0.3
	mats.container.albedo_texture = louvre_tex()
	mats.container.uv1_scale = Vector3(18, 1, 1)
	mats.puddle = std(Color(0.02, 0.02, 0.025), 0.03, 0.0)
	mats.leaf = std(Color(0.12, 0.25, 0.12), 0.8)
	mats.drip = emissive(Color(0.6, 0.7, 0.8), 0.4)
	mats.sign_plate = std(Color(0.08, 0.16, 0.14), 0.6)
	mats.sign_warn = std(Color(0.7, 0.56, 0.1), 0.6)
	mats.sign_blank = std(Color(0.78, 0.78, 0.74), 0.7)
	mats.model_white = std(Color(0.82, 0.82, 0.8), 0.6)
	mats.model_grey = std(Color(0.42, 0.42, 0.42), 0.8)
	mats.glass = StandardMaterial3D.new()
	mats.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats.glass.albedo_color = Color(0.7, 0.8, 0.85, 0.12)
	mats.glass.roughness = 0.05
	mats.glass.metallic_specular = 0.9


## Creative mode's work light shows the geometry: the wet, blotchy concrete is calmed while it is on.
func calm_surfaces(on: bool):
	for k in mats:
		var m = mats[k]
		if m is ShaderMaterial and (m as ShaderMaterial).shader == SURFACE:
			m.set_shader_parameter("calm", 1.0 if on else 0.0)


func zone_node(z: String) -> Node3D:
	if not zone_nodes.has(z):
		var n := Node3D.new()
		n.name = "zone_" + z
		add_child(n)
		zone_nodes[z] = n
	return zone_nodes[z]


func par(e: Dictionary) -> Node3D:
	return zone_node(e.zone) if e.has("zone") else self


func v2_entity(e: Dictionary):
	match e.type:
		"boxes":
			var xf := []
			var body: StaticBody3D = null
			var col = e.get("collide", false)
			if col is Dictionary:
				body = static_body(self)
			for it in e.items:
				var c := Vector3(float(it[0]), float(it[1]), float(it[2]))
				var sz := Vector3(float(it[3]), float(it[4]), float(it[5]))
				xf.append(Transform3D(Basis().scaled(sz), c))
				if body:
					collider(body, c, sz, 0.0, col.climb, col.occluder)
			multimesh(par(e), box_mesh(Vector3.ONE), mats.get(e.mat, mats.none), xf, float(e.get("temp_c", 30.0)))
			prop_counts[e.get("zone", "")] = int(prop_counts.get(e.get("zone", ""), 0)) + xf.size()
		"sign":
			var p := v3(e.pos)
			var yaw := float(e.yaw)
			var w := float(e.w)
			var txt: String = lookup(e.key)
			var lines := maxi(1, txt.length() / 14 + 1)
			var h := 0.34 + 0.2 * (lines - 1)
			var warn: bool = e.get("style", "plate") == "warn"
			mesh(par(e), box_mesh(Vector3(w, h, 0.03)), mats.sign_warn if warn else mats.sign_plate, p, 29.0, Vector3(0, yaw, 0))
			var l := label(par(e), txt, p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.02), yaw, 34, Color(0.08, 0.07, 0.05) if warn else Color(0.85, 0.9, 0.86), 0.0055)
			l.width = (w - 0.1) / 0.0055
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			l.name = "sign"
		"label":
			var p := v3(e.pos)
			var l := label(par(e), str(lookup(e.key)), p, float(e.yaw), int(e.get("size", 40)), Color(0.85, 0.86, 0.82), 0.006)
			if e.get("flat", false):
				l.rotation = Vector3(-PI / 2, float(e.yaw), 0)
				l.modulate = Color(0.7, 0.6, 0.25, 0.8)
		"device":
			build_device(e)
		"cleaner":
			var p := v3(e.pos)
			var n := Node3D.new()
			n.position = p
			n.rotation.y = float(e.yaw)
			par(e).add_child(n)
			mesh(n, box_mesh(Vector3(0.75, 0.32, 0.95)), mats.white_tech, Vector3(0, 0.22, 0), 31.0)
			mesh(n, cyl_mesh(0.3, 0.3, 0.08, 16), mats.metal_dark, Vector3(0, 0.05, 0), 30.0)
			mesh(n, box_mesh(Vector3(0.6, 0.05, 0.05)), mats.metal_dark, Vector3(0, 0.12, -0.5), 30.0)
			for sx in [-0.16, 0.16]:
				var eye := mesh(n, sphere_mesh(0.035, 8), mats.lamp_amber, Vector3(sx, 0.3, -0.48), 32.0)
				eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"model":
			pass        # built by plant.gd from L.v2.model


## Inert devices for later steps: small recognisable objects, one node each ("dev_<id>").
func build_device(e: Dictionary):
	var n := Node3D.new()
	n.name = "dev_" + str(e.id)
	n.position = v3(e.pos)
	n.rotation.y = float(e.yaw)
	n.set_meta("device", e.id)
	par(e).add_child(n)
	match str(e.kind):
		"valve":
			mesh(n, cyl_mesh(0.12, 0.12, 0.35, 12), mats.metal_rust, Vector3(0, 0, 0), 60.0, Vector3(PI / 2, 0, 0))
			var tm := TorusMesh.new()
			tm.inner_radius = 0.16
			tm.outer_radius = 0.2
			mesh(n, tm, mats.paint_yellow, Vector3(0, 0, -0.28), 40.0, Vector3(PI / 2, 0, 0))
			mesh(n, box_mesh(Vector3(0.06, 0.1, 0.01)), mats.sign_blank, Vector3(0.22, -0.12, -0.28), 30.0)
		"gate":
			mesh(n, cyl_mesh(0.1, 0.12, 1.0, 10), mats.metal_rust, Vector3(0, 0.5, 0), 29.0)
			var tm := TorusMesh.new()
			tm.inner_radius = 0.3
			tm.outer_radius = 0.36
			mesh(n, tm, mats.metal_rust, Vector3(0, 1.05, 0), 29.0)
			mesh(n, box_mesh(Vector3(0.3, 0.16, 0.01)), mats.sign_blank, Vector3(0, 0.7, -0.13), 29.0)
		"pump":
			mesh(n, cyl_mesh(0.35, 0.35, 0.7, 16), mats.cabinet, Vector3(0, 0.45, 0), 38.0, Vector3(0, 0, PI / 2))
			mesh(n, box_mesh(Vector3(1.2, 0.1, 0.7)), mats.metal_dark, Vector3(0, 0.05, 0), 30.0)
			mesh(n, cyl_mesh(0.2, 0.2, 0.4, 12), mats.pipe_cold, Vector3(0.75, 0.45, 0), 24.0, Vector3(0, 0, PI / 2))
			mesh(n, sphere_mesh(0.03, 6), mats.lamp_green, Vector3(0, 0.85, -0.2), 30.0)
		"breaker", "breaker_locked", "tie":
			var big: bool = str(e.kind) == "tie"
			if big:
				mesh(n, box_mesh(Vector3(0.9, 2.1, 0.6)), mats.cabinet, Vector3(0, 1.05, 0), 32.0)
				mesh(n, box_mesh(Vector3(0.08, 0.5, 0.08)), mats.paint_yellow, Vector3(0.25, 1.3, -0.34), 32.0, Vector3(0.4, 0, 0))
			else:
				mesh(n, box_mesh(Vector3(0.36, 0.5, 0.06)), mats.metal_dark, Vector3(0, 0, 0), 32.0)
				mesh(n, box_mesh(Vector3(0.06, 0.18, 0.08)), mats.paint_yellow, Vector3(0, 0.05, -0.06), 32.0)
				mesh(n, sphere_mesh(0.025, 6), mats.lamp_green, Vector3(0.12, 0.19, -0.04), 30.0)
				if str(e.kind) == "breaker_locked":
					mesh(n, box_mesh(Vector3(0.08, 0.1, 0.05)), mats.gold, Vector3(-0.1, -0.12, -0.07), 30.0)
		"terminal":
			mesh(n, box_mesh(Vector3(0.5, 1.1, 0.35)), mats.cabinet, Vector3(0, 0.55, 0), 32.0)
			var scr := mesh(n, box_mesh(Vector3(0.42, 0.3, 0.02)), mats.screen_dim, Vector3(0, 1.25, -0.12), 34.0, Vector3(-0.35, 0, 0))
			scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"printer", "printer_dead":
			mesh(n, box_mesh(Vector3(0.45, 1.0, 0.35)), mats.white_tech if str(e.kind) == "printer" else mats.cabinet_v7, Vector3(0, 0.5, 0), 30.0)
			mesh(n, box_mesh(Vector3(0.3, 0.02, 0.06)), mats.metal_dark, Vector3(0, 0.85, -0.18), 30.0)
			if str(e.kind) == "printer":
				mesh(n, box_mesh(Vector3(0.12, 0.06, 0.01)), mats.screen_dim, Vector3(0.1, 0.95, -0.18), 31.0)
		"sign_slot":
			mesh(n, box_mesh(Vector3(0.8, 0.5, 0.03)), mats.sign_blank, Vector3(0, 1.6, 0), 29.0)
			mesh(n, cyl_mesh(0.025, 0.025, 1.4, 6), mats.metal_dark, Vector3(0, 0.7, 0.03), 29.0)


## One MultiMesh per (zone, kind). Unit meshes scaled per instance.
func prop_mesh(k: String) -> Array:
	var B := box_mesh(Vector3.ONE)
	var C := cyl_mesh(0.5, 0.5, 1.0, 12)
	var t := TorusMesh.new()
	t.inner_radius = 0.4
	t.outer_radius = 0.5
	match k:
		"bar", "railbar": return [B, mats.metal_rust, 29.0]
		"barrier_arm": return [B, mats.paint_yellow, 29.0]
		"barrier_post", "brace", "hanger", "leg", "fan", "spot_fixture", "camera": return [B if k != "fan" else C, mats.metal_dark, 30.0]
		"bollard": return [C, mats.paint_yellow, 29.0]
		"cab_door": return [B, mats.cabinet, 31.0]
		"cable": return [B, mats.cable, 30.0]
		"cart": return [B, mats.white_tech, 29.0]
		"ceiling_panel", "lamp_cold": return [B, mats.lamp_cold, 34.0]
		"chair", "chair_fold": return [B, mats.locker, 26.0]
		"condenser": return [C, mats.pipe, 36.0]
		"container": return [B, mats.container, 29.0]
		"cooler": return [B, mats.cabinet, 34.0]
		"charger", "dispenser": return [B, mats.white_tech, 30.0]
		"door_closed", "robot_door": return [B, mats.door_dark, 27.0]
		"drain": return [B, mats.grille, 29.0]
		"drip": return [B, mats.drip, 29.0]
		"fan_ring": return [C, mats.metal_dark, 44.0]
		"flange": return [C, mats.pipe, 40.0]
		"frost": return [C, mats.frost, -30.0]
		"gate_leaf": return [B, mats.fence, 29.0]
		"gauge", "gauge_small": return [C, mats.dial_face, 30.0]
		"girder", "hook", "trolley": return [B, mats.gantry, 29.0]
		"glow_blue": return [B, mats.glow_blue, 22.0]
		"jbox", "motor": return [B, mats.cabinet, 33.0]
		"lamp_amber": return [B, mats.lamp_amber, 32.0]
		"lamp_green": return [B, mats.lamp_green, 32.0]
		"lamp_sodium": return [B, mats.lamp_sodium, 50.0]
		"lamp_warm": return [B, mats.lamp_warm, 40.0]
		"locker": return [B, mats.locker, 29.0]
		"louvre": return [B, mats.louvre_glow, 46.0]
		"pallet": return [B, mats.wood, 29.0]
		"pedestal": return [C, mats.pipe, 20.0]
		"plinth", "saddle", "sleeper": return [B, mats.concrete_old, 32.0]
		"pod_band": return [B, mats.screen_amber, 31.0]
		"poster", "window": return [B, mats.window_glow, 26.0]
		"puddle": return [B, mats.puddle, 30.0]
		"pump": return [C, mats.pipe_cold, 34.0]
		"screen_v7": return [B, mats.screen_amber, 33.0]
		"stringer": return [B, mats.rail, 30.0]
		"stripe": return [B, mats.paint_yellow, 29.0]
		"tier": return [B, mats.risers, 30.0]
		"tray": return [B, mats.tray, 30.0]
		"vent": return [B, mats.duct, 33.0]
		"wheel": return [t, mats.paint_yellow, 0.0]
		"crate": return [B, mats.crate, 29.0]
		"desk_top", "book": return [B, mats.white_tech, 25.0]
		"screen_small": return [B, mats.screen_dim, 30.0]
		"rack_brochure", "poster_frame", "stand_sign": return [B, mats.metal_dark, 25.0]
		"pot": return [C, mats.crate, 24.0]
		"leaf": return [sphere_mesh(0.5, 8), mats.leaf, 22.0]
		"toolbox": return [B, mats.paint_yellow, 29.0]
		"reel": return [C, mats.wood, 29.0]
		"bump": return [B, mats.paint_yellow, 29.0]
		"cone": return [cyl_mesh(0.08, 0.5, 1.0, 10), mats.paint_yellow, 29.0]
		"kerb": return [B, mats.concrete_old, 29.0]
		"drum": return [C, mats.locker, 29.0]
		"skylight": return [B, mats.glass, 26.0]
	return [B, mats.metal_dark, 29.5]


func build_props():
	var groups := {}
	for pr in L.get("props", []):
		var key := "%s|%s" % [pr.z, pr.k]
		if not groups.has(key):
			groups[key] = {"z": pr.z, "k": pr.k, "xf": [], "c": []}
		var s := v3(pr.s)
		var r := v3(pr.r) if pr.has("r") else Vector3.ZERO
		var b := Basis.from_euler(r) * Basis().scaled(s)
		groups[key].xf.append(Transform3D(b, v3(pr.p)))
		groups[key].c.append(Color(pr.c) if pr.has("c") else Color.WHITE)
	for key in groups:
		var g: Dictionary = groups[key]
		var pm := prop_mesh(g.k)
		var mmi := multimesh(zone_node(g.z), pm[0], pm[1], g.xf, float(pm[2]), g.c if g.k == "container" else [])
		mmi.name = "props_" + g.k
		if g.k.begins_with("lamp") or g.k in ["glow_blue", "louvre", "drip", "pod_band", "screen_v7", "window", "poster", "ceiling_panel"]:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop_counts[g.z] = int(prop_counts.get(g.z, 0)) + g.xf.size()


func build_pipes():
	var groups := {}
	for pp in L.get("pipes", []):
		var key := "%s|%s|%d" % [pp.z, pp.m, int(pp.t)]
		if not groups.has(key):
			groups[key] = {"z": pp.z, "m": pp.m, "t": float(pp.t), "xf": []}
		groups[key].xf.append(seg_xform(v3(pp.a), v3(pp.b), float(pp.r)))
	var unit := cyl_mesh(1.0, 1.0, 1.0, 12)
	for key in groups:
		var g: Dictionary = groups[key]
		var mmi := multimesh(zone_node(g.z), unit, mats.get(g.m, mats.pipe), g.xf, g.t)
		mmi.name = "pipes_" + g.m
		prop_counts[g.z] = int(prop_counts.get(g.z, 0)) + g.xf.size()
