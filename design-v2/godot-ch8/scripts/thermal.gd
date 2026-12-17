extends Node
## 热读 (T), from the author's Chapter 0 thermal.gd: per-mesh temperatures in °C (meta "temp", set by layout.gd
## and robots.gd from layout.json `temp_c`), the ironbow material swap and the crosshair readout.
## Chapter 8 adds three spans (narrow / mid / wide, mouse wheel) as global shader uniforms, and out-of-span
## readings that print story.thermal.over / under. The sea uses the plume function (warm tongue).

const MAT_SHADER := preload("res://shaders/thermal.gdshader")
const SEA_SHADER := preload("res://shaders/thermal_sea.gdshader")

var main
var on := false
var span_i := 1
var spans: Array = []
var mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var items: Array = []           # {mi, temp, sea, dyn, target}
var saved := {}
var plume := {}
var sea_t := 30.2


func setup(m):
	main = m
	spans = m.S.thermal.spans
	for i in spans.size():
		if spans[i].id == m.S.thermal.default:
			span_i = i
	mat.shader = MAT_SHADER
	sea_mat.shader = SEA_SHADER
	plume = m.L.meta.plume
	sea_t = float(m.L.meta.sea_temp)
	sea_mat.set_shader_parameter("p0", Vector2(plume.from[0], plume.from[2]))
	sea_mat.set_shader_parameter("dir", Vector2(plume.dir[0], plume.dir[1]).normalized())
	sea_mat.set_shader_parameter("len", float(plume.len))
	sea_mat.set_shader_parameter("w0", float(plume.w0))
	sea_mat.set_shader_parameter("w1", float(plume.w1))
	sea_mat.set_shader_parameter("dt", float(plume.dt))
	sea_mat.set_shader_parameter("base_t", sea_t)
	apply_span()
	rescan()


## Collect every visible-geometry node. Call again after spawning actors.
func rescan():
	items.clear()
	for gi in main.find_children("*", "GeometryInstance3D", true, false):
		if gi.is_in_group("no_thermal") or not (gi is MeshInstance3D or gi is MultiMeshInstance3D):
			continue
		var it := {"mi": gi, "temp": float(gi.get_meta("temp", 29.5)), "sea": gi.get_meta("sea", false),
			"dyn": gi.get_meta("dyn", false), "target": String(gi.get_meta("target", ""))}
		items.append(it)
		if on:
			skin(it)


func span() -> Dictionary:
	return spans[span_i]


func apply_span():
	RenderingServer.global_shader_parameter_set("thermal_min", float(span().min))
	RenderingServer.global_shader_parameter_set("thermal_max", float(span().max))


func set_span(id: String):
	for i in spans.size():
		if spans[i].id == id:
			span_i = i
	apply_span()


func cycle(dir: int):
	span_i = clampi(span_i + dir, 0, spans.size() - 1)
	apply_span()


func skin(it: Dictionary):
	var mi: GeometryInstance3D = it.mi
	if not is_instance_valid(mi):
		return
	mi.material_override = sea_mat if it.sea else mat
	if not it.sea:
		mi.set_instance_shader_parameter("temp", float(mi.get_meta("temp_now", it.temp)))


func enable():
	if on:
		return
	on = true
	for it in items:
		skin(it)
	var env: Environment = main.env
	saved = {
		"fog": env.fog_enabled, "vfog": env.volumetric_fog_enabled, "ssr": env.ssr_enabled, "ssao": env.ssao_enabled,
		"ssil": env.ssil_enabled, "glow": env.glow_intensity, "tm": env.tonemap_mode, "exp": env.tonemap_exposure,
		"bg": env.background_color, "bgm": env.background_mode,
	}
	env.background_mode = Environment.BG_COLOR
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
	env.background_mode = saved.bgm
	main.set_weather_visible(true)


## Update a dynamic item's temperature (robots' modules); works whether thermal is on or not.
func set_temp(gi: GeometryInstance3D, t: float):
	gi.set_meta("temp_now", t)
	if on and gi.material_override == mat:
		gi.set_instance_shader_parameter("temp", t)


var saturate := false           # inside a steam cloud: the view is white

## The first surface on a segment (the robots' infrared uses the same data the view draws): {T, dist, pos} or null.
func first_hit(from: Vector3, to: Vector3):
	var best = null
	var best_d := INF
	for it in items:
		var mi: GeometryInstance3D = it.mi
		if it.sea or not is_instance_valid(mi) or mi is MultiMeshInstance3D or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if box.size.x > 120.0 or box.size.z > 300.0:
			continue
		var hit = box.intersects_segment(from, to)
		if hit == null:
			continue
		var dd := from.distance_to(hit)
		if dd < best_d:
			best_d = dd
			best = {"T": float(mi.get_meta("temp_now", it.temp)), "dist": dd, "pos": hit}
	return best


## What the crosshair is on: {T, dist, target, pos} or null (sky).
func aim(cam: Camera3D):
	if saturate:
		return {"T": 100.0, "dist": 0.5, "target": "", "pos": cam.global_position}
	var from := cam.global_position
	var f := -cam.global_basis.z
	var to := from + f * 1500.0
	var best = null
	var best_d := INF
	for it in items:
		var mi: GeometryInstance3D = it.mi
		if not is_instance_valid(mi) or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if box.has_point(from) and not it.sea:
			continue
		var hit = box.intersects_segment(from, to)
		if hit == null:
			continue
		var dd := from.distance_to(hit)
		if it.sea:
			# the sea plane: hit its actual surface, not its AABB top
			if f.y >= -0.001:
				continue
			var y := mi.global_position.y
			var k := (y - from.y) / f.y
			if k <= 0.0:
				continue
			hit = from + f * k
			dd = k
		if dd < best_d:
			best_d = dd
			var T: float = sea_temp(hit.x, hit.z) if it.sea else float(mi.get_meta("temp_now", it.temp))
			best = {"T": T, "dist": dd, "target": it.target, "pos": hit}
	return best


func readout(T: float) -> String:
	var sp := span()
	if T > float(sp.max):
		return main.S.thermal.over % int(sp.max)
	if T < float(sp.min):
		return main.S.thermal.under % int(sp.min)
	return "%.1f °C" % T


func in_span(T: float) -> bool:
	return T >= float(span().min) and T <= float(span().max)


## Same function as thermal_sea.gdshader.
func sea_temp(x: float, z: float) -> float:
	var p0 := Vector2(plume.from[0], plume.from[2])
	var d := Vector2(plume.dir[0], plume.dir[1]).normalized()
	var p := Vector2(x, z)
	var L := float(plume.len)
	var s_raw := (p - p0).dot(d) / L
	var s := clampf(s_raw, 0.0, 1.0)
	var c := p0 + d * s * L
	var w := lerpf(float(plume.w0), float(plume.w1), s)
	var warm := float(plume.dt) * exp(-2.2 * s) * exp(-pow((p - c).length() / w, 2.0))
	if s_raw < 0.0:
		warm *= exp(s_raw * 40.0)
	return sea_t + warm
