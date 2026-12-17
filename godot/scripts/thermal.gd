extends Node
## 热读 (T): per-mesh temperatures in °C, the ironbow material swap, and the crosshair readout.
## Reference temperatures: AGENTS.md §5.4. The GLB carries no per-object data, so meshes are classified
## by position and shape, with known hot spots pinned by position (see HOT / PEOPLE).
## Robots set their own `temp` meta; their compute modules update `temp_now` while spiking.

const MAT_SHADER := preload("res://shaders/thermal.gdshader")
const SEA_SHADER := preload("res://shaders/thermal_sea.gdshader")

# [point, radius, °C]: a small mesh whose centre lies within radius of the point takes this temperature
const HOT := [
	[Vector3(50.5, 1.05, -49.4), 1.1, 52.0],    # cable cabinet
	[Vector3(46.8, 0.15, -49.8), 2.9, 47.0],    # cable tray toward the causeway
	[Vector3(-0.38, 1.2, -19.98), 0.55, 78.0],  # 老谭's stoves
	[Vector3(-1.19, 1.3, -21.04), 0.55, 78.0],
	[Vector3(-28.0, 0.55, -49.5), 0.6, 34.0],   # buoy data port
	[Vector3(1.2, 1.1, -21.3), 0.7, 38.0],      # 界碑 terminal screen
	[Vector3(29.0, 1.0, -3.2), 0.9, 38.0],      # vending machine
]
# 老谭, 阿姨, 法伊兹, the diner (head pivots in layout.json motion groups)
const PEOPLE := [Vector3(-1.1, 0, -19.8), Vector3(-19, 0, 6.1), Vector3(22.36, 0, -28.3), Vector3(5.9, 0, -14.19)]

var main
var on := false
var mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var items: Array = []           # {mi, aabb, temp, sea, dyn}
var stacks: Array[Vector3] = []
var saved := {}


func setup(m):
	main = m
	mat.shader = MAT_SHADER
	sea_mat.shader = SEA_SHADER
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		if mi.is_in_group("no_thermal"):
			continue
		var it := classify(mi)
		it.mi = mi
		it.aabb = mi.global_transform * mi.get_aabb()
		items.append(it)
	stacks.sort_custom(func(a, b): return a.x < b.x)
	print("Thermal items ", items.size(), "  stacks ", stacks.size())


func classify(mi: MeshInstance3D) -> Dictionary:
	if mi.has_meta("temp"):
		return {"temp": float(mi.get_meta("temp")), "sea": false, "dyn": true}
	var box: AABB = mi.global_transform * mi.get_aabb()
	var c := box.get_center()
	var s := box.size
	var m0 := mi.get_active_material(0)
	var mname := String(m0.resource_name) if m0 else ""
	var r := {"temp": 29.0, "sea": false, "dyn": false}
	if mname == "Strait":
		r.sea = true
		r.temp = 30.2
	elif c.z < -900.0:
		# 北岸: the data-centre halls (41), the "desalination plant" (46) and its stacks (312)
		if s.y > 60.0 and maxf(s.x, s.z) < 20.0:
			r.temp = 312.0
			stacks.append(Vector3(c.x, c.y, c.z))
		elif s.y < 8.0 and maxf(s.x, s.z) > 200.0:
			r.temp = 29.0
		elif c.x > -320.0 and c.x < -180.0:
			r.temp = 46.0
		else:
			r.temp = 41.0
	else:
		var small := s.length() < 3.5
		var pinned := false
		if small:
			for h in HOT:
				if c.distance_to(h[0]) < h[1]:
					r.temp = h[2]
					pinned = true
					break
		if not pinned and s.length() < 2.2 and c.y < 2.0:
			for p in PEOPLE:
				if Vector2(c.x - p.x, c.z - p.z).length() < 0.6:
					r.temp = 34.5 if c.y > 1.35 else 31.5   # skin / clothes
					pinned = true
					break
		if not pinned:
			if is_emissive(m0):
				r.temp = 55.0 if s.length() < 2.0 else 38.0   # lamp heads / signs and screens
			elif mname.begins_with("road"):
				r.temp = 31.0
			elif s.y > 8.0:
				r.temp = 29.5
			elif s.y < 0.4 and c.y < 0.5:
				r.temp = 30.5
	return r


func is_emissive(m: Material) -> bool:
	if m is BaseMaterial3D:
		return m.emission_enabled or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	return false


func enable():
	if on:
		return
	on = true
	for it in items:
		var mi: MeshInstance3D = it.mi
		if not is_instance_valid(mi):
			continue
		mi.material_override = sea_mat if it.sea else mat
		if not it.sea:
			mi.set_instance_shader_parameter("temp", it.temp)
	var env: Environment = main.env
	saved = {
		"fog": env.fog_enabled, "vfog": env.volumetric_fog_enabled, "ssr": env.ssr_enabled, "ssao": env.ssao_enabled,
		"ssil": env.ssil_enabled, "glow": env.glow_intensity, "tm": env.tonemap_mode, "exp": env.tonemap_exposure,
		"bg": env.background_color,
	}
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.ssr_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.glow_intensity = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.background_color = Color(0.0, 0.0, 0.025)   # sky ≈ -20 °C
	main.set_weather_visible(false)


func disable():
	if not on:
		return
	on = false
	for it in items:
		if is_instance_valid(it.mi):
			it.mi.material_override = null
	var env: Environment = main.env
	env.fog_enabled = saved.fog
	env.volumetric_fog_enabled = saved.vfog
	env.ssr_enabled = saved.ssr
	env.ssao_enabled = saved.ssao
	env.ssil_enabled = saved.ssil
	env.glow_intensity = saved.glow
	env.tonemap_mode = saved.tm
	env.tonemap_exposure = saved.exp
	env.background_color = saved.bg
	main.set_weather_visible(true)


## What the crosshair is on: {T, dist, stack} or null (sky). The stacks are ~13 m wide at 1.2 km (≈0.6°),
## so aiming within assist_deg of one counts — but only with a clear line of sight (no locking through walls).
func aim(cam: Camera3D, assist_deg: float):
	var from := cam.global_position
	var f := -cam.global_basis.z
	for s in stacks:
		var d := s - from
		if f.angle_to(d) < deg_to_rad(assist_deg) and not main.segment_blocked(from, from + d.normalized() * minf(d.length(), 400.0)):
			return {"T": 312.0, "dist": d.length(), "stack": true}
	var to := from + f * 2500.0
	var best = null
	var best_d := INF
	for it in items:
		var mi: MeshInstance3D = it.mi
		if not is_instance_valid(mi) or not mi.is_visible_in_tree():
			continue
		var box: AABB = (mi.global_transform * mi.get_aabb()) if it.dyn else it.aabb
		if box.has_point(from):
			continue
		var hit = box.intersects_segment(from, to)
		if hit == null:
			continue
		var dd := from.distance_to(hit)
		if dd < best_d:
			best_d = dd
			var T: float = sea_temp(hit.x, hit.z) if it.sea else float(mi.get_meta("temp_now", it.temp))
			best = {"T": T, "dist": dd, "stack": T > 300.0}
	return best


static func sea_temp(x: float, z: float) -> float:
	var sx := -250.0
	var sz := -1165.0
	var vx := 500.0
	var vz := 185.0
	var s_raw := ((x - sx) * vx + (z - sz) * vz) / (vx * vx + vz * vz)
	var s := clampf(s_raw, 0.0, 1.0)
	var d := Vector2(x - (sx + vx * s), z - (sz + vz * s)).length()
	var w := 30.0 + 170.0 * s
	var warm := 8.0 * exp(-1.6 * s) * exp(-pow(d / w, 2.0))
	if s_raw < 0.0:
		warm *= exp(s_raw * 12.0)
	return 30.2 + warm
