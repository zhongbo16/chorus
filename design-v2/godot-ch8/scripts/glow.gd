extends Node
## Lane F (北岸 2.0, step C): two repairs of what light does.
##  1. Inside a steam cloud the screen goes white: a full-screen fade whose alpha follows how deep in the cloud the
##     camera is (0 at the cloud's edge or outside, 1 at its core). The thermal reading still saturates (systems.gd).
##  2. When a lighting section loses power, the small self-lit things in its zones go dark too: screens, indicator lamps,
##     gauge faces (emissive meshes and unshaded screen text). Kept lit: whatever is on the rack feed (systems.json
##     power.self_lit.rack_feed: node names and zones), the emergency lamps, robots and people, the lamp heads the
##     section already switches.

var main
var Y: Dictionary
var white: ColorRect
var white_a := 0.0
var by_section := {}          # breaker id -> [{n, kind, mat?, vis}]
var dark_mat: StandardMaterial3D
var was_on := {}              # breaker id -> bool (last state applied)


func setup(m):
	main = m
	Y = m.Y
	var layer := CanvasLayer.new()
	layer.layer = 5               # over the world and the post pass, under the HUD (10)
	add_child(layer)
	white = ColorRect.new()
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.color = Color(0.93, 0.94, 0.95, 0.0)
	white.visible = false
	layer.add_child(white)
	dark_mat = StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.015, 0.018, 0.02)
	dark_mat.roughness = 0.35
	collect()


# ------------------------------------------------------------------ white-out
## How deep point p is in the nearest steam cloud: 0 outside or at the edge, 1 at the core (core_radius_m).
func whiteout_at(p: Vector3) -> float:
	var core := float(Y.steam.core_radius_m)
	var best := 0.0
	for c in main.systems.clouds():
		var r := float(c[1])
		var d: float = p.distance_to(c[0])
		if d >= r:
			continue
		var k := 1.0 if d <= core else clampf((r - d) / maxf(r - core, 0.01), 0.0, 1.0)
		best = maxf(best, k)
	return best


# ------------------------------------------------------------------ self-lit devices
func emissive_mat(mat) -> bool:
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		return sm.emission_enabled and sm.emission_energy_multiplier > 0.0 and sm.emission.get_luminance() > 0.01
	return false


func mat_of(g: GeometryInstance3D):
	if g.material_override != null:
		return g.material_override
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.get_surface_override_material(0) != null:
			return mi.get_surface_override_material(0)
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			return mi.mesh.surface_get_material(0)
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null and mm.mesh.get_surface_count() > 0:
			return mm.mesh.surface_get_material(0)
	return null


## Self-lit: an emissive mesh, or unshaded screen text in a display colour (systems.json power.self_lit.screen_text).
func self_lit(g: GeometryInstance3D) -> bool:
	if g is Label3D:
		var l := g as Label3D
		if l.shaded:
			return false
		for c in Y.power.self_lit.screen_text:
			var cc := Color(c)
			if absf(l.modulate.r - cc.r) < 0.02 and absf(l.modulate.g - cc.g) < 0.02 and absf(l.modulate.b - cc.b) < 0.02:
				return true
		return false
	return emissive_mat(mat_of(g))


## Is this node something the section switch leaves alone (rack feed, emergency lamps, lamp heads, robots, people)?
func exempt(g: Node) -> bool:
	var S: Dictionary = Y.power.self_lit
	var n: Node = g
	while n != null and n != main:
		if n == main.robots or n == main.player:
			return true
		var nm := str(n.name)
		for pre in S.rack_feed_names + S.not_self_lit:
			if nm.begins_with(str(pre)):
				return true
		n = n.get_parent()
	if g == main.world.hall_lights:
		return true
	for sec in main.systems.sections:
		var s: Dictionary = main.systems.sections[sec]
		if g in s.lamps:
			return true
		for e in s.emerg:
			if e.is_ancestor_of(g):
				return true
	return false


func zone_of(g: Node3D) -> String:
	var p := g.get_parent()
	if p != null and str(p.name).begins_with("zone_"):
		return str(p.name).substr(5)
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.instance_count > 0:
			return main.world_zone(g.global_transform * mm.get_instance_transform(0).origin, true)
	return main.world_zone(g.global_position, true)


func collect():
	by_section.clear()
	var zs: Dictionary = main.systems.zone_section
	for gi in main.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not self_lit(g) or exempt(g):
			continue
		var z := zone_of(g)
		if not zs.has(z) or z in Y.power.self_lit.rack_feed_zones:
			continue
		var sec: String = zs[z]
		if not by_section.has(sec):
			by_section[sec] = []
		by_section[sec].append({"n": g, "zone": z})
	for sec in main.systems.sections:
		was_on[sec] = true


## Power state of one section applied to its self-lit things: a screen or lamp mesh gets a dark face (its surface
## override; the thermal view's material_override still wins), multimesh lamps and screen text go out.
func apply(sec: String, on: bool):
	was_on[sec] = on
	for e in by_section.get(sec, []):
		var g: GeometryInstance3D = e.n
		if not is_instance_valid(g):
			continue
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			if not on:
				if not e.has("orig"):
					e.orig = mi.get_surface_override_material(0)
				mi.set_surface_override_material(0, dark_mat)
			elif e.has("orig"):
				mi.set_surface_override_material(0, e.orig)
				e.erase("orig")
		else:
			g.visible = on


## Does this node give light now (tests): visible in the tree and self-lit by its own material or text colour.
func emits(g: GeometryInstance3D) -> bool:
	var n: Node = g
	while n != null and n != main:
		if n is Node3D and not (n as Node3D).visible and not str(n.name).begins_with("zone_"):
			return false     # a zone hidden because she is far away still has its lamps on
		n = n.get_parent()
	if g is Label3D:
		return self_lit(g) and (g as Label3D).text != ""
	return emissive_mat(mat_of(g))


## Everything in a section's zones that gives light now and is not exempt (tests read the scene, not the list).
func scan(sec: String) -> Array:
	var out := []
	var zones: Array = Y.power.lighting_sections[sec]
	for gi in main.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not emits(g) or exempt(g):
			continue
		var z := zone_of(g)
		if z in zones and not (z in Y.power.self_lit.rack_feed_zones):
			out.append(g)
	return out


func tick(_dt: float):
	var a := 0.0
	if main.game.state == "play" and not main.player.flying:
		a = whiteout_at(main.player.camera.global_position)
	white_a = a
	white.visible = a > 0.001
	white.color.a = a
	for sec in main.systems.sections:
		var on: bool = main.systems.sections[sec].on
		if was_on.get(sec, true) != on:
			apply(sec, on)
