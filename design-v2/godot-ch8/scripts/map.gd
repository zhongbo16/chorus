extends CanvasLayer
## M: a top-down map drawn from layout.json. North up. Left panel: the strait and the reef; right panel: the plant.
## In sightseeing mode everything is shown; in normal play only what she has reached (hubs and paths walked,
## zones entered; the boat after ch8_found_boat, Cheng Yao's room after ch8_found_room).

var main
var L: Dictionary
var S: Dictionary
var open := false
var canvas: MapDraw
var seen_zones := {}
var layer_view := 0          # 北岸 2.0: the plant panel shows one layer at a time (PageUp / PageDown)


class MapDraw extends Control:
	var m          # the map node
	func _draw():
		m.draw_map(self)


func setup(mm):
	main = mm
	L = mm.L
	S = mm.S
	layer = 18
	canvas = MapDraw.new()
	canvas.m = self
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.visible = false
	add_child(canvas)


func toggle():
	open = not open
	if open:
		layer_view = int(main.plant.layer_of.get(main.world.zone, 0))
		if main.world.zone == "gallery":
			layer_view = 0
	canvas.visible = open
	canvas.queue_redraw()


func shift_layer(d: int):
	layer_view = clampi(layer_view + d, -1, 1)
	canvas.queue_redraw()


func layer_band(y: float) -> int:
	if y < -0.9:
		return -1
	if y > 9.4:
		return 1
	return 0


func tick():
	var z: String = main.world.zone
	if z != "":
		seen_zones[z] = true
	if open and Engine.get_process_frames() % 6 == 0:
		canvas.queue_redraw()


func all() -> bool:
	return main.free_mode


func boat_shown() -> bool:
	return all() or main.flags.get("ch8_found_boat", false)


# ------------------------------------------------------------------ what she has reached
func hub_reached(i: int) -> bool:
	if all():
		return true
	var R = main.reef
	if not R.started:
		return false
	if i == 1:
		return true
	for m in R.sess.log:
		if int(m.fork) + 2 >= i and not m.caught:
			return true
	return R.landed and i == 16


func path_walked(f: int, side: String) -> bool:
	if all():
		return true
	for m in main.reef.sess.log:
		if int(m.fork) == f and m.side == side:
			return true
	return false


func zone_seen(z: String) -> bool:
	return all() or seen_zones.has(z)


# ------------------------------------------------------------------ drawing
var panels := {}

func layout(size: Vector2):
	var top := 86.0
	var H := size.y - top - 40.0
	var s := H / 262.0
	var lw := 80.0 * s
	var rw := 114.0 * s
	var gap := 40.0
	var x0 := (size.x - lw - rw - gap) * 0.5
	panels = {
		"reef": {"rect": Rect2(x0, top, lw, H), "xmin": -32.0, "ztop": -204.0, "s": s},
		"plant": {"rect": Rect2(x0 + lw + gap, top, rw, H), "xmin": -42.0, "ztop": -456.0, "s": s},
	}


func to(pn: String, x: float, z: float) -> Vector2:
	var P: Dictionary = panels[pn]
	var r: Rect2 = P.rect
	return Vector2(r.position.x + (x - P.xmin) * P.s, r.position.y + (z - P.ztop) * P.s)


func panel_of(z: float) -> String:
	return "reef" if z > -200.0 else "plant"


func zone_of(p: Vector3) -> String:
	for zz in L.zones:
		if p.x >= zz.min[0] and p.x <= zz.max[0] and p.z >= zz.min[2] and p.z <= zz.max[2]:
			return zz.id
	return ""


func draw_map(c: Control):
	var size := c.size
	layout(size)
	var font: Font = main.hud.font
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.035, 0.94))
	c.draw_string(font, Vector2(40, 46), S.ui.map_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 0.92, 0.9))
	c.draw_string(font, Vector2(40, 72), S.ui.map_hint + "    " + S.v2.ui.map_layer, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.6, 0.65))
	for pn in panels:
		c.draw_rect(panels[pn].rect, Color(0.04, 0.06, 0.08), true)
		c.draw_rect(panels[pn].rect, Color(0.2, 0.26, 0.3), false, 1.0)
	c.draw_string(font, panels.reef.rect.position + Vector2(6, -8), S.ui.map_reef, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("8fe6ff"))
	var s: float = panels.reef.s
	# ---- reef
	var R: Dictionary = L.reef
	# seawall
	if true:
		var a := to("reef", -30.0, 5.0)
		var b := to("reef", 30.0, 12.0)
		c.draw_rect(Rect2(a, b - a), Color(0.18, 0.2, 0.22))
	for p in R.paths:
		var f := int(p.fork)
		if not (path_walked(f, p.side) or (all())):
			continue
		var col := Color(0.32, 0.4, 0.48)
		var w := 2.0
		if p.lit:
			col = Color("52e3ff")
			w = 3.0
		elif p.v7:
			col = Color(0.78, 0.74, 0.62)
			w = 3.0
		var pts := PackedVector2Array()
		for q in p.pts:
			pts.append(to("reef", q[0], q[2]))
		c.draw_polyline(pts, col, w, true)
		var mid: Vector2 = to("reef", p.mid[0] + p.out[0] * 2.5, p.mid[2] + p.out[1] * 2.5)
		c.draw_string(font, mid + Vector2(-4, 5), str(int(p.min)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	# the spur and the boat
	if boat_shown():
		var sp := PackedVector2Array()
		for q in R.spur:
			sp.append(to("reef", q[0], q[2]))
		c.draw_polyline(sp, Color(0.78, 0.74, 0.62), 2.0, true)
		var bc: Array = R.boat.center
		var bx := float(bc[0])
		var bz := float(bc[2])
		var hull := PackedVector2Array([to("reef", bx - 4.8, bz - 1.5), to("reef", bx + 2.5, bz - 1.5), to("reef", bx + 5.2, bz), to("reef", bx + 2.5, bz + 1.5), to("reef", bx - 4.8, bz + 1.5)])
		c.draw_colored_polygon(hull, Color(0.45, 0.5, 0.52))
		c.draw_string(font, to("reef", bx - 4.0, bz + 4.5), codex_name("boat"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.8, 0.75))
	for h in R.hubs:
		var i := int(h.i)
		if not hub_reached(i):
			continue
		var cp := to("reef", h.pos[0], h.pos[2])
		c.draw_circle(cp, float(h.r) * s, Color(0.06, 0.09, 0.11))
		c.draw_arc(cp, float(h.r) * s, 0, TAU, 24, Color(0.6, 0.68, 0.72), 1.5, true)
		c.draw_string(font, cp + Vector2(-6 if i < 10 else -9, 5), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.88, 0.9))
		if i - 1 in L.stations:
			var hw := float(h.r) * s + 4.0
			c.draw_rect(Rect2(cp - Vector2(hw, hw), Vector2(hw, hw) * 2.0), Color(0.95, 0.75, 0.3), false, 2.0)
			c.draw_string(font, cp + Vector2(-hw - 62, 4), S.reef.sign.station, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.75, 0.3))
	# breakwater and its two openings
	if all() or hub_reached(16):
		var a2 := to("reef", -32.0, -200.0)
		var b2 := to("reef", 48.0, -204.0)
		c.draw_rect(Rect2(a2, b2 - a2), Color(0.25, 0.25, 0.25))
		c.draw_rect(Rect2(to("reef", -16, -200), to("reef", -12, -204) - to("reef", -16, -200)), Color(0.02, 0.02, 0.02))
		c.draw_rect(Rect2(to("reef", 8.2, -200), to("reef", 11.8, -204) - to("reef", 8.2, -200)), Color(0.55, 0.3, 0.1))
		c.draw_string(font, to("reef", -28, -196), S.ui.map_shore, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.7, 0.62))
		if all() or zone_seen("shore"):
			var tongue := PackedVector2Array([to("reef", 10.5, -200), to("reef", 14, -195), to("reef", 30, -150), to("reef", 6, -155), to("reef", 9.0, -195)])
			c.draw_colored_polygon(tongue, Color(1.0, 0.55, 0.2, 0.18))
	# ---- plant: one layer
	var LV := layer_view
	c.draw_string(font, panels.plant.rect.position + Vector2(6, -8), S.v2.layers[str(LV)], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.75, 0.45))
	var zone_names := {"med": S.ui.jumps.med, "turbine": S.ui.jumps.turbine, "compute": S.ui.jumps.compute, "hall": S.ui.jumps.hall,
		"gallery": S.ui.map_gallery, "room": codex_name("cheng")}
	var drawn := {}
	for zz in L.zones:
		var lz := int(main.plant.layer_of.get(zz.id, 0))
		if zz.id == "gallery":
			lz = 0
		if lz != LV or not zone_seen(zz.id) or zz.id in ["seawall", "reef", "shore"]:
			continue
		if zone_names.has(zz.id) and LV == 0:
			continue
		var a5 := to("plant", float(zz.min[0]), float(zz.max[2]))
		var b5 := to("plant", float(zz.max[0]), float(zz.min[2]))
		var r5 := Rect2(Vector2(minf(a5.x, b5.x), minf(a5.y, b5.y)), (b5 - a5).abs())
		var tint5: Color = {-1: Color(0.05, 0.08, 0.1), 0: Color(0.1, 0.1, 0.11), 1: Color(0.12, 0.13, 0.16)}[LV]
		c.draw_rect(r5, tint5)
		c.draw_rect(r5, Color(0.3, 0.36, 0.4, 0.6), false, 1.0)
		if not drawn.has(zz.id) and r5.size.x > 18:
			drawn[zz.id] = true
			c.draw_string(font, r5.position + Vector2(4, 14), S.v2.zones.get(zz.id, zz.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.82, 0.85))
	for zz in L.zones:
		if LV != 0 or not zone_names.has(zz.id) or not zone_seen(zz.id):
			continue
		if zz.id == "room" and not (all() or main.flags.get("ch8_found_room", false)):
			continue
		var a3 := to("plant", float(zz.min[0]), float(zz.max[2]))
		var b3 := to("plant", float(zz.max[0]), float(zz.min[2]))
		var tint: Color = {"med": Color(0.1, 0.11, 0.12), "turbine": Color(0.18, 0.11, 0.05), "compute": Color(0.06, 0.09, 0.15), "hall": Color(0.04, 0.045, 0.07),
			"gallery": Color(0.2, 0.12, 0.05), "room": Color(0.16, 0.15, 0.14)}[zz.id]
		var r := Rect2(Vector2(minf(a3.x, b3.x), minf(a3.y, b3.y)), (b3 - a3).abs())
		c.draw_rect(r, tint)
		c.draw_string(font, r.position + Vector2(6, r.size.y - 8), zone_names[zz.id], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.8, 0.7))
	for e in L.entities:
		var t: String = e.type
		var pos = e.get("pos")
		if pos == null or float(pos[2]) > -199.0:
			continue
		if layer_band(float(pos[1])) != LV and t != "tower" and t != "stack":
			if not (LV != 0 and t == "box" and e.get("mat", "") in ["grating_see", "concrete_old"] and layer_band(float(pos[1])) == LV):
				continue
		if LV != 0 and t in ["tower", "stack"] and LV < 0:
			continue
		var zn := zone_of(Vector3(pos[0], pos[1], pos[2]))
		if zn == "room" and not (all() or main.flags.get("ch8_found_room", false)):
			continue
		if zn != "" and not zone_seen(zn):
			continue
		match t:
			"box":
				var sz: Array = e.size
				var walk: bool = LV != 0 and e.get("mat", "") in ["grating_see", "concrete_old"] and float(sz[1]) < 1.0
				if walk:
					var a6 := to("plant", float(pos[0]) - float(sz[0]) * 0.5, float(pos[2]) - float(sz[2]) * 0.5)
					var b6 := to("plant", float(pos[0]) + float(sz[0]) * 0.5, float(pos[2]) + float(sz[2]) * 0.5)
					c.draw_rect(Rect2(a6, (b6 - a6)).abs(), Color(0.32, 0.36, 0.4) if LV > 0 else Color(0.16, 0.22, 0.26))
					continue
				if float(sz[1]) < 1.0 or not (e.get("collide", false) is Dictionary) or e.get("mat", "") in ["none", "floor_epoxy", "concrete_wet", "floor_wood"]:
					continue
				var a4 := to("plant", float(pos[0]) - float(sz[0]) * 0.5, float(pos[2]) - float(sz[2]) * 0.5)
				var b4 := to("plant", float(pos[0]) + float(sz[0]) * 0.5, float(pos[2]) + float(sz[2]) * 0.5)
				var col2 := Color(0.5, 0.52, 0.55)
				if e.get("mat", "") == "package":
					col2 = Color(0.62, 0.48, 0.28)
				c.draw_rect(Rect2(a4, (b4 - a4)).abs(), col2)
			"tower":
				c.draw_circle(to("plant", pos[0], pos[2]), float(e.r) * s, Color(0.4, 0.42, 0.44))
			"stack":
				var sc := to("plant", pos[0], pos[2])
				c.draw_circle(sc, float(e.r) * s, Color(0.45, 0.25, 0.12))
				c.draw_circle(sc, 3.0, Color(1.0, 0.15, 0.08))
			"podium":
				c.draw_arc(to("plant", pos[0], pos[2]), float(e.r) * s, 0, TAU, 24, Color(0.85, 0.88, 1.0), 1.5, true)
			"risers":
				for tr in e.tiers:
					var pts2 := PackedVector2Array([to("plant", tr.x0, tr.zs), to("plant", tr.x0, tr.zn), to("plant", tr.x1, tr.zn), to("plant", tr.x1, tr.zs)])
					c.draw_polyline(pts2, Color(0.45, 0.6, 0.9, 0.8), 1.5, true)
			"racks":
				for row in e.rows:
					c.draw_line(to("plant", row.from[0], row.from[2]), to("plant", row.to[0], row.to[2]), Color(0.4, 0.6, 1.0), 2.0)
			"floor_line":
				var pts3 := PackedVector2Array()
				for q in e.pts:
					pts3.append(to("plant", q[0], q[2]))
				c.draw_polyline(pts3, Color("3fd27a") if e.mat == "green_line" else Color(0.8, 0.6, 0.2), 1.5, true)
			"exit_door":
				var dc := to("plant", pos[0], pos[2])
				c.draw_rect(Rect2(dc - Vector2(5, 5), Vector2(10, 10)), Color("9fe9d0") if e.lit else Color(0.4, 0.45, 0.55))
	# portals between layers on this one: up and down arrows (ladders, stairs, hatches, tiles, the louvre)
	for ed in L.graph.edges:
		var la := int(main.plant.layer_of.get(ed.from, 0))
		var lb := int(main.plant.layer_of.get(ed.to, 0))
		if ed.from == "gallery" or ed.to == "gallery" or la == lb or (la != LV and lb != LV):
			continue
		if not (zone_seen(ed.from) or zone_seen(ed.to)):
			continue
		var other := lb if la == LV else la
		var q := to("plant", float(ed.pos[0]), float(ed.pos[2]))
		var col3 := Color(1.0, 0.8, 0.35) if other > LV else Color(0.45, 0.8, 1.0)
		var dy := -1.0 if other > LV else 1.0
		c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, 7 * dy), q + Vector2(-6, -4 * dy), q + Vector2(6, -4 * dy)]), col3)
	# ---- her
	var p: Vector3 = main.player.body.position
	var pn := panel_of(p.z)
	var me := to(pn, p.x, p.z)
	var yaw: float = main.player.body.rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	c.draw_colored_polygon(PackedVector2Array([me + fwd * 12.0, me - fwd * 6.0 + side * 6.0, me - fwd * 6.0 - side * 6.0]), Color(1.0, 0.85, 0.6))
	c.draw_string(font, me + Vector2(10, -8), S.ui.map_you, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.6))


func codex_name(id: String) -> String:
	for e in main.codex_entries():
		if e.id == id:
			return e.name
	return id
