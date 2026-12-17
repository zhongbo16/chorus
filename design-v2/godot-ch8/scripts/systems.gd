extends Node3D
## 北岸 2.0, step B part 1: the plant's four systems (power, steam, water, cooling), the trolleys, the doors on the
## door breaker, the perception rules that depend on them (light pools, infrared in the dark, steam, the registered
## visitor), the printers' slips, the public boards and the creative-mode queue (J). Faults become tickets on the bus
## (scripts/tickets.gd); robots serve them (scripts/bots.gd). Every number is in systems.json, every word in story.json.

const TicketsS := preload("res://scripts/tickets.gd")

var main
var L: Dictionary
var S: Dictionary
var Y: Dictionary
var bus
var now := 0.0
var sections := {}             # breaker id -> {on, lights, lamps, emerg, zones}
var zone_section := {}
var doors_on := true
var doors: Array = []          # {d, leaf, shape, aabb}
var valves := {}               # id -> {open, t, r, center, node, blocked_t, wet, wet_node, ticket}
var gates := {}                # "intake" / "outfall" -> {closed, t, level, ...}
var pumps := {}                # id -> true (running)
var rise := 0.0
var rise_t := 0.0
var heat := {"copies_heat_peak_c": 0.0, "copies_heat_seconds": 0.0, "pumps_stopped_count": 0}
var trolleys := {}             # id -> {out, node, pos, out_pos}
var board_rows: Array = []
var boards: Array = []         # Label3D
var gauges: Array = []         # Label3D
var hot_racks: Array = []      # GeometryInstance3D at the racks' base temperature
var said := {}                 # first-time lines
var coat_wet := true
var dry_t := 0.0
var dwell_t := 0.0
var dwell_pool := ""
var dwell_done := ""
var push_cool := 0.0
var report_cool := {}
var return_cool := 0.0
var queue_l: Label
var disturbed_until := -1.0
var returns := 0
var result_dirty := false
var result_t := 0.0


func setup(m):
	main = m
	L = m.L
	S = m.S
	Y = m.Y
	bus = TicketsS.new(Y.tickets)
	for b in Y.power.lighting_sections:
		sections[b] = {"on": true, "lights": [], "lamps": [], "emerg": [], "zones": Y.power.lighting_sections[b]}
		for z in Y.power.lighting_sections[b]:
			zone_section[z] = b
	for l in main.world.lights:
		var sec: String = l.get_meta("section", "")
		if sections.has(sec):
			sections[sec].lights.append(l)
	# lamp heads and glowing louvres go dark with their section
	var glow_mats := [main.world.mats.lamp_sodium, main.world.mats.lamp_cold, main.world.mats.louvre_glow, main.world.mats.wall_glow]
	for gi in main.world.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		var is_lamp := false
		if g is MeshInstance3D and (g as MeshInstance3D).get_surface_override_material(0) in glow_mats:
			is_lamp = true
		if g is MultiMeshInstance3D and (str(g.name).begins_with("props_lamp") or str(g.name) == "props_louvre"):
			is_lamp = true
		if not is_lamp:
			continue
		var zid := ""
		if g.get_parent() != null and str(g.get_parent().name).begins_with("zone_"):
			zid = str(g.get_parent().name).substr(5)
		else:
			zid = main.world_zone(g.global_position, true)
		if zone_section.has(zid):
			sections[zone_section[zid]].lamps.append(g)
	# emergency lamps (dim amber; not light pools)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color("ffb347")
	em.emission_enabled = true
	em.emission = Color("ffb347")
	em.emission_energy_multiplier = 0.0
	for e in L.emergency:
		var n := Node3D.new()
		n.position = main.world.v3(e.pos)
		n.visible = false
		add_child(n)
		main.world.mesh(n, main.world.box_mesh(Vector3(0.28, 0.1, 0.12)), em, Vector3.ZERO, 30.0)
		var ol := OmniLight3D.new()
		ol.light_color = Color("ffb347")
		ol.light_energy = 0.4
		ol.omni_range = 5.0
		ol.shadow_enabled = false
		n.add_child(ol)
		if sections.has(e.section):
			sections[e.section].emerg.append(n)
	em.emission_energy_multiplier = 1.2
	# doors on the door breaker
	for d in L.doors:
		var p: Vector3 = main.world.v3(d.pos)
		var w := float(d.w)
		var h := float(d.h)
		var sz := Vector3(w, h, 0.12) if d.axis == "x" else Vector3(0.12, h, w)
		var leaf: MeshInstance3D = main.world.mesh(self, main.world.box_mesh(sz), main.world.mats.door_dark, p + Vector3(0, h * 0.5, 0), 28.0)
		leaf.visible = false
		var body := StaticBody3D.new()
		add_child(body)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = p + Vector3(0, h * 0.5, 0)
		cs.disabled = true
		body.add_child(cs)
		doors.append({"d": d, "leaf": leaf, "shape": cs, "aabb": AABB(p - Vector3(sz.x, 0, sz.z) * 0.5 - Vector3(0.05, 0, 0.05), sz + Vector3(0.1, 0, 0.1))})
	for d in L.devices:
		match str(d.kind):
			"valve":
				valves[d.id] = {"open": false, "t": 0.0, "r": 0.0, "center": main.world.v3(d.pos), "node": null, "blocked_t": -1.0, "wet": false, "wet_node": null,
					"fade": 0.0}
			"pump":
				pumps[d.id] = true
			"trolley":
				var n := Node3D.new()
				n.position = main.world.v3(d.pos)
				add_child(n)
				main.world.mesh(n, main.world.box_mesh(Vector3(0.9, 0.12, 1.3)), main.world.mats.paint_yellow, Vector3(0, 0.25, 0), 29.0)
				main.world.mesh(n, main.world.box_mesh(Vector3(0.9, 0.9, 1.1)), main.world.mats.crate, Vector3(0, 0.78, 0), 29.0)
				main.world.mesh(n, main.world.box_mesh(Vector3(0.05, 1.0, 0.05)), main.world.mats.metal_dark, Vector3(0.4, 0.7, -0.62), 29.0)
				trolleys[d.id] = {"out": false, "node": n, "pos": main.world.v3(d.pos), "out_pos": main.world.v3(d.out)}
	gates = {"intake": {"closed": false, "t": 0.0, "level": float(Y.water.intake.level_open_m), "low": false, "throttle": false, "back_t": -1.0},
		"outfall": {"closed": false, "t": 0.0, "level": float(Y.water.outfall.level_open_m), "throttle": false, "back_t": -1.0}}
	# public boards and rack gauges
	for b in L.systems.boards:
		var p: Vector3 = main.world.v3(b.pos)
		var yaw := float(b.yaw)
		main.world.mesh(self, main.world.box_mesh(Vector3(2.0, 1.5, 0.12)), main.world.mats.screen_dark, p + Vector3(0, 1.9, 0), 30.0, Vector3(0, yaw, 0))
		main.world.mesh(self, main.world.box_mesh(Vector3(0.1, 1.2, 0.1)), main.world.mats.metal_dark, p + Vector3(0, 0.6, 0), 29.0)
		var lb: Label3D = main.world.label(self, "", p + Vector3(0, 1.9, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.07), yaw, 22, Color("6dff9e"), 0.0032)
		lb.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lb.position.y += 0.65
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.width = 560
		lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		boards.append(lb)
	for g in L.systems.gauges:
		var p: Vector3 = main.world.v3(g.pos)
		var yaw := float(g.yaw)
		main.world.mesh(main.world.zone_node(g.zone), main.world.box_mesh(Vector3(0.7, 0.3, 0.05)), main.world.mats.screen_dark, p, 30.0, Vector3(0, yaw, 0))
		var gl: Label3D = main.world.label(main.world.zone_node(g.zone), "", p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.03), yaw, 48, Color("6dff9e"), 0.004)
		gauges.append(gl)
	for gi in main.world.find_children("*", "GeometryInstance3D", true, false):
		if absf(float(gi.get_meta("temp", 0.0)) - float(Y.cooling.base_c)) < 0.01:
			hot_racks.append(gi)
	refresh_boards()
	refresh_gauges()
	queue_l = Label.new()
	queue_l.position = Vector2(20, 150)
	queue_l.add_theme_font_size_override("font_size", 13)
	queue_l.add_theme_color_override("font_color", Color(0.75, 0.9, 0.95))
	queue_l.visible = false
	main.hud.add_child(queue_l)


# ------------------------------------------------------------------ names
func tid(t: Dictionary) -> String:
	return S.v2.tickets.id_fmt % int(t.id)


func action_name(a: String) -> String:
	return S.v2.tickets.action.get(a, a)


func device_name(id: String) -> String:
	if S.v2.devices.names.has(id):
		return S.v2.devices.names[id]
	return main.plant.device_label(id) if main.plant.devices.has(id) else id


func object_name(t: Dictionary) -> String:
	if t.about == "player":
		return S.v2.tickets.about_you_reg if main.flags.get("ch8_registered", false) else S.v2.tickets.about_you
	if main.plant.devices.has(t.object):
		return device_name(t.object)
	if S.v2.tickets.lines.has(t.object):
		return S.v2.tickets.lines[t.object]
	for d in L.doors:
		if d.id == t.object:
			return S.v2.zones.get(main.world_zone(main.world.v3(d.pos), true), t.object)
	if t.zone != "":
		return S.v2.zones.get(t.zone, t.zone)
	return t.object


func row(t: Dictionary) -> String:
	var T: Dictionary = S.v2.tickets
	var names: Array = t.assignee.map(func(a): return T.who.get(a, a))
	var eta := ""
	if t.state in ["assigned", "enroute"] and float(t.eta) > 0.0:
		eta = T.eta.replace("{s}", str(int(ceil(float(t.eta)))))
	var r: String = T.row
	for kv in [["{id}", tid(t)], ["{pri}", T.priority[str(int(t.priority))]], ["{action}", action_name(t.action)], ["{object}", object_name(t)],
			["{who}", " / ".join(names) if names.size() > 0 else T.who.none], ["{state}", T.state[t.state]], ["{eta}", eta]]:
		r = r.replace(kv[0], kv[1])
	return r


# ------------------------------------------------------------------ tickets from the systems
func pos_of(anchor_id: String) -> Array:
	var p: Vector3 = main.anchor(anchor_id)
	return [p.x, float(L.meta.ground_y), p.z]


func open_ticket(source: String, object: String, action: String, reason: String, pri: int, at, opts := {}) -> Dictionary:
	var o := opts.duplicate()
	o.at = at
	if not o.has("zone") and at != null:
		o.zone = main.world_zone(Vector3(float(at[0]), float(at[1]) + 0.3, float(at[2])), true)
	return bus.open(source, object, action, reason, pri, now, o)


func fault(dev: String, action: String, pri: int, reason: String, opts := {}) -> Dictionary:
	var d: Dictionary = main.plant.devices.get(dev, {})
	var at = pos_of(d.confirm_at) if d.has("confirm_at") else null
	var esc: bool = bus.fault(dev, now)
	var o := opts.duplicate()
	o.device = dev
	var t := open_ticket("auto", dev, action, reason, pri, at, o)
	if esc:
		bus.escalate(t)
		first("spam", S.v2.systems.spam)
	return t


func first(key: String, steps: Array):
	if said.get(key, false) or main.free_mode:
		return
	said[key] = true
	main.runner.run(steps)


func board(item: String):
	var t: String = main.reef.C.hm(int(main.clock_minutes()))
	board_rows.append(S.v2.systems.public_board.row.replace("{time}", t).replace("{item}", S.v2.systems.public_board.items[item]))
	refresh_boards()
	first("board_own", S.v2.systems.public_board.first_own)


func refresh_boards():
	var rows := board_rows.slice(maxi(0, board_rows.size() - 9))
	var txt: String = S.v2.systems.public_board.title + "\n" + "\n".join(rows)
	for b in boards:
		b.text = txt


func refresh_gauges():
	var t: float = float(Y.cooling.base_c) + rise
	for g in gauges:
		g.text = S.v2.devices.status.rack_temp.replace("{t}", "%.1f" % t)
	if main.thermal == null:
		return
	for gi in hot_racks:
		if is_instance_valid(gi):
			main.thermal.set_temp(gi, t)


# ------------------------------------------------------------------ devices (interact.gd asks through plant.gd)
func device_kind(id: String) -> String:
	return str(main.plant.devices[id].kind) if main.plant.devices.has(id) else ""


func device_hold(id: String) -> float:
	match device_kind(id):
		"breaker":
			return float(Y.power.hold_s)
		"valve":
			return float(Y.steam.hold_s)
		"gate":
			return float(Y.water.gate_hold_s)
		"pump":
			return float(Y.cooling.hold_s)
		"trolley":
			return float(Y.trolley.hold_s)
		"sign_slot":
			return main.signs.hold_s(id)     # 6B2 lane A
	return 0.0


func device_prompt(id: String) -> String:
	var P: Dictionary = S.v2.devices.prompts
	var nm := device_name(id)
	match device_kind(id):
		"breaker":
			return nm + "  " + (P.breaker_open if is_closed_breaker(id) else P.breaker_close)
		"valve":
			return nm + "  " + (P.valve_close if valves[id].open else P.valve_open)
		"gate":
			var g: Dictionary = gates["intake" if id == "gate_intake" else "outfall"]
			return nm + "  " + (P.gate_open if g.closed else P.gate_close)
		"pump":
			return nm + "  " + (P.pump_start if not pumps[id] else P.pump_stop)
		"trolley":
			return nm + "  " + (P.trolley_back if trolleys[id].out else P.trolley_out)
		"terminal":
			return S.v2.terminal.prompt     # 6B2 lane A
		"sign_slot":
			return main.signs.prompt(id)     # 6B2 lane A
		"printer", "printer_dead":
			if main.predict != null and main.predict.printer_prompt(id) != "":     # lane E: a slip to tear off
				return main.predict.printer_prompt(id)
			return S.v2.tickets.slip_read if device_kind(id) == "printer" else S.ui.prompt_look % nm
	return S.ui.prompt_look % nm


func is_closed_breaker(id: String) -> bool:
	if id == "breaker_door":
		return doors_on
	return sections.has(id) and sections[id].on


func status_word(id: String) -> String:
	var St: Dictionary = S.v2.devices.status
	match device_kind(id):
		"breaker":
			return St.closed_breaker if is_closed_breaker(id) else St.open_breaker
		"breaker_locked":
			return St.locked
		"valve":
			return St.valve_open if valves[id].open else St.valve_closed
		"gate":
			return St.gate_closed if gates["intake" if id == "gate_intake" else "outfall"].closed else St.gate_open
		"pump":
			return St.pump_run if pumps[id] else St.pump_stop
	return ""


## A short E press: the status line, the look, or the printer's slips.
func device_tap(id: String) -> bool:
	var k := device_kind(id)
	if k == "terminal":
		return main.terminal.open(id)     # 6B2 lane A
	if k == "sign_slot":
		return main.signs.tap(id)     # 6B2 lane A
	var LK: Dictionary = S.v2.devices.looks
	var look_key := id if LK.has(id) else (k if LK.has(k) else "")
	if look_key != "":
		var l: Dictionary = LK[look_key]
		var steps := [["sys", l.text, 5], ["pause", 0.8], ["yao", l.yao]]
		for o in l.get("o3", []):
			steps.append(["o3", o])
		main.runner.now(steps)
		return true
	if k in ["printer", "printer_dead"] and main.predict != null and main.predict.printer_tap(id):     # lane E: slips
		return true
	if k == "printer":
		var d: Dictionary = main.plant.devices[id]
		var zid: String = str(d.zone)
		var rows := slips(zid)
		main.hud.screen(S.v2.tickets.slip_title.replace("{zone}", S.v2.zones.get(zid, zid)), rows if rows.size() > 0 else [S.v2.tickets.slip_empty])
		main.interact.screen_on = "printer"
		return true
	var w := status_word(id)
	if w != "":
		main.runner.now([["sys", device_name(id) + " · " + w, 3]])
		return true
	return false


func slips(zid: String) -> Array:
	var rows := []
	for t in bus.tickets:
		if t.zone == zid and t.state != "merged":
			rows.append(row(t))
	return rows.slice(maxi(0, rows.size() - 5))


## The hold finished: she acts on the system.
func device_act(id: String):
	if main.predict != null:
		main.predict.on_device(id)     # lane E: a device operated prepares a route
	match device_kind(id):
		"breaker":
			if id == "breaker_door":
				set_doors(not doors_on)
				board("door")
				if not doors_on:
					first("door_first", S.v2.systems.door_first)
					fault(id, Y.power.fault.action, int(Y.power.fault.priority), "dark")
			elif sections.has(id):
				var on: bool = not sections[id].on
				set_section(id, on)
				board("light")
				if not on:
					first("power_first", S.v2.systems.power_first)
					first("dark_ir", S.v2.systems.dark_ir)
					fault(id, Y.power.fault.action, int(Y.power.fault.priority), "dark")
		"valve":
			set_valve(id, not valves[id].open)
			board("steam")
		"gate":
			set_gate("intake" if id == "gate_intake" else "outfall", not gates["intake" if id == "gate_intake" else "outfall"].closed)
		"pump":
			set_pump(id, not pumps[id])
			board("cooling")
		"trolley":
			set_trolley(id, not trolleys[id].out)
			board("rail")
		"sign_slot":
			main.signs.erase(id)     # 6B2 lane A
	main.sfx.cue("read")


# ------------------------------------------------------------------ power
## The device shows its state: a breaker's handle drops and its green lamp goes out; a stopped pump's lamp goes out.
func device_visual(id: String, active: bool):
	var n: Node = main.world.find_child("dev_" + id, true, false)
	if n == null:
		return
	var kids := n.get_children()
	if kids.size() > 1 and device_kind(id) == "breaker":
		(kids[1] as Node3D).rotation.x = 0.0 if active else 1.0
	if kids.size() > 0:
		(kids[kids.size() - 1] as Node3D).visible = active


func set_section(id: String, on: bool):
	device_visual(id, on)
	var s: Dictionary = sections[id]
	s.on = on
	for l in s.lights:
		if is_instance_valid(l):
			l.visible = on
	for g in s.lamps:
		if is_instance_valid(g):
			g.visible = on
	for n in s.emerg:
		n.visible = not on


func set_doors(on: bool):
	device_visual("breaker_door", on)
	doors_on = on
	for D in doors:
		var lock: bool = not on and D.d["class"] == "fail_lock"
		D.leaf.visible = lock
		D.shape.disabled = not lock
	if not on and main.world.room_door != null:
		main.world.room_door.rotation.y = 0.0


func door_locked_at(p: Vector3) -> bool:
	for D in doors:
		if not D.shape.disabled and D.aabb.grow(0.4).has_point(Vector3(p.x, D.aabb.position.y + 0.5, p.z)):
			return true
	return false


## Does the walk a -> b cross a locked door?
func door_cut(a: Vector3, b: Vector3) -> bool:
	if doors_on:
		return false
	for D in doors:
		if D.shape.disabled:
			continue
		var bb: AABB = D.aabb.grow(0.3)
		var y := bb.position.y + 0.5
		if bb.intersects_segment(Vector3(a.x, y, a.z), Vector3(b.x, y, b.z)) != null:
			return true
	return false


func line_cut(r):
	main.bots.speak(r, "door_locked", {})
	open_ticket("robot", "line_" + r.rid, "inspect", "blocked", 3, [r.pos.x, r.floor_y, r.pos.z])


func is_dark(zid: String) -> bool:
	if zid in Y.power.never_lit:
		return true
	return zone_section.has(zid) and not sections[zone_section[zid]].on


# ------------------------------------------------------------------ steam
func set_valve(id: String, open: bool):
	var v: Dictionary = valves[id]
	if open == v.open:
		return
	v.open = open
	v.t = now
	v.blocked_t = -1.0
	if open:
		if v.node == null:
			v.node = cloud(v.center)
		v.node.emitting = true
		first("steam_first", S.v2.systems.steam_first)
		v.ticket = fault(id, Y.steam.fault.action, int(Y.steam.fault.priority), "leak")
	else:
		if v.node != null:
			v.node.emitting = false
		v.closed_at = now
		v.fade = float(Y.steam.cloud_fade_s)
		set_wet(id, true)
		first("steam_after", S.v2.systems.steam_after)
		var wt := open_ticket("auto", id + "_wet", Y.steam.wet_fault.action, "wet", int(Y.steam.wet_fault.priority),
			[v.center.x, float(L.meta.ground_y), v.center.z], {"device": id})
		v.wet_ticket = wt


func cloud(c: Vector3) -> GPUParticles3D:
	var vapor := GPUParticles3D.new()
	vapor.position = c
	vapor.amount = 220
	vapor.lifetime = 5.0
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vapor.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 16, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.0
	pm.direction = Vector3.UP
	pm.spread = 180
	pm.gravity = Vector3(0, 0.25, 0)
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.4
	pm.scale_min = 2.0
	pm.scale_max = 3.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	vapor.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.85, 0.86, 0.88)
	m.emission_enabled = true
	m.emission = Color(0.5, 0.5, 0.52)
	m.emission_energy_multiplier = 0.25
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
	add_child(vapor)
	return vapor


func set_wet(id: String, wet: bool):
	var v: Dictionary = valves[id]
	v.wet = wet
	if wet and v.wet_node == null:
		var r := float(Y.steam.wet_radius_m)
		var g := float(L.meta.ground_y)
		var floor_y := g if v.center.y > g - 0.5 else float(main.plant.floor_below(v.center))
		v.wet_node = main.world.mesh(self, main.world.cyl_mesh(r, r, 0.01, 24), main.world.mats.puddle, Vector3(v.center.x, floor_y + 0.012, v.center.z), 27.0)
		v.wet_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if v.wet_node != null:
		v.wet_node.visible = wet


## Clouds: [center, radius] of every cloud now.
func clouds() -> Array:
	var out := []
	for id in valves:
		var v: Dictionary = valves[id]
		if v.r > 0.3:
			out.append([v.center + Vector3(0, 0.6, 0), float(v.r)])
	return out


func in_steam(p: Vector3) -> bool:
	for c in clouds():
		if p.distance_to(c[0]) < float(c[1]):
			return true
	return false


static func seg_sphere(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (a + ab * t).distance_to(c) < r


## A confirming robot whose line to the valve crosses a cloud cannot confirm.
func view_blocked(r, t: Dictionary) -> bool:
	if not valves.has(t.device):
		return false
	var v: Dictionary = valves[t.device]
	var eye := Vector3(r.pos.x, r.floor_y + float(r.cfg.eye), r.pos.z)
	for c in clouds():
		if seg_sphere(eye, v.center, c[0], float(c[1]) * 0.85) and eye.distance_to(v.center) > 0.5:
			return true
	return false


func on_blocked(t: Dictionary, _r):
	if valves.has(t.device) and valves[t.device].blocked_t < 0.0:
		valves[t.device].blocked_t = now


# ------------------------------------------------------------------ water
func set_gate(which: String, closed: bool, quiet := false):
	var g: Dictionary = gates[which]
	if g.closed == closed:
		return
	g.closed = closed
	g.t = now
	g.low = false
	g.throttle = false
	if quiet:     # 6B2 lane A: the v7 crab reopens the intake gate and tells no one (no board row, no ticket closed)
		disturbed_until = 1e12
		return
	board("intake" if which == "intake" else "outfall")
	if which == "intake":
		if closed:
			first("gate_intake_first", S.v2.systems.gate_intake_first)
			g.ticket = open_ticket("auto", "gate_intake", "reset", "leak", int(Y.water.intake.fault.priority), main.plant.devices.gate_intake.pos,
				{"device": "gate_intake", "no_auto": true, "takers": []})
		else:
			if g.has("ticket") and bus.is_open(g.ticket):
				bus.close(g.ticket, "done", now)
	else:
		if closed:
			first("gate_outfall_first", S.v2.systems.gate_outfall_first)
			g.alarm = false
		elif g.has("ticket") and bus.is_open(g.ticket):
			bus.close(g.ticket, "done", now)
	disturbed_until = 1e12


func disturbed() -> bool:
	return now < disturbed_until


func water_tick(dt: float):
	var Wi: Dictionary = Y.water.intake
	var Wo: Dictionary = Y.water.outfall
	var gi: Dictionary = gates.intake
	var go: Dictionary = gates.outfall
	var want_i: float = float(Wi.level_closed_m) if gi.closed else float(Wi.level_open_m)
	var rate_i: float = absf(float(Wi.level_open_m) - float(Wi.level_closed_m)) / float(Wi.drain_s if gi.closed else Wi.refill_s)
	gi.level = move_toward(gi.level, want_i, rate_i * dt)
	var want_o: float = float(Wo.level_closed_m) if go.closed else float(Wo.level_open_m)
	var rate_o: float = absf(float(Wo.level_open_m) - float(Wo.level_closed_m)) / float(Wo.rise_s if go.closed else Wo.fall_s)
	go.level = move_toward(go.level, want_o, rate_o * dt)
	main.plant.set_water("intake_north", gi.level)
	main.plant.set_water("gallery", go.level)
	if gi.closed:
		if not gi.low and now - gi.t >= float(Wi.low_feed_after_s):
			gi.low = true
			var F: Dictionary = Wi.fault
			open_ticket("auto", "med_feed_header", F.action, "reading", int(F.priority), pos_of(F.at), {"robots": int(F.robots), "device": "gate_intake"})
			main.runner.run(S.v2.systems.low_feed)
		if not gi.throttle and now - gi.t >= float(Wi.throttle_after_s):
			gi.throttle = true
	if go.closed and not go.throttle and now - go.t >= float(Wo.throttle_after_s):
		go.throttle = true
	# the gallery's high-water alarm: when the water stands at the top, a care worker is sent to open the gate by hand
	if go.closed and not go.get("alarm", false) and go.level >= float(Wo.level_closed_m) - 0.005:
		go.alarm = true
		var F: Dictionary = Wo.fault
		go.ticket = fault("gate_outfall", F.action, int(F.priority), "leak", {"takers": [F.taker], "no_auto": true})
	# disturbed while either gate is shut or its water is still moving; settles settle_s after both are back
	var moving: bool = gi.closed or go.closed or absf(gi.level - float(Wi.level_open_m)) > 0.01 or absf(go.level - float(Wo.level_open_m)) > 0.01
	if moving:
		disturbed_until = 1e12
	elif disturbed_until > 1e11:
		disturbed_until = now + float(Y.water.settle_s)


# ------------------------------------------------------------------ cooling
func set_pump(id: String, run: bool):
	if pumps[id] == run:
		return
	pumps[id] = run
	device_visual(id, run)
	if not run:
		heat.pumps_stopped_count = int(heat.pumps_stopped_count) + 1
		first("pump_first", S.v2.systems.pump_first)
		var F: Dictionary = Y.cooling.fault
		fault(id, F.action, int(F.priority), "heat")
	result_dirty = true


func cooling_tick(dt: float):
	var stopped := 0
	for id in pumps:
		if not pumps[id]:
			stopped += 1
	var C: Dictionary = Y.cooling
	rise_t += dt
	if stopped > 0:
		if rise_t >= float(C.step_every_s):
			rise_t = 0.0
			var before := rise
			rise = minf(float(C.max_rise_c), rise + float(C.step_c) * stopped)
			if before < 2.0 and rise >= 2.0:
				main.runner.run(S.v2.systems.pump_plus2)
			if before < float(C.max_rise_c) and rise >= float(C.max_rise_c):
				main.runner.run(S.v2.systems.pump_max)
			refresh_gauges()
			result_dirty = true
	elif rise > 0.0:
		if rise_t >= float(C.recover_every_s):
			rise_t = 0.0
			rise = maxf(0.0, rise - float(C.recover_step_c))
			refresh_gauges()
			result_dirty = true
	else:
		rise_t = 0.0
	if rise > 0.0:
		heat.copies_heat_seconds = float(heat.copies_heat_seconds) + dt
	heat.copies_heat_peak_c = maxf(float(heat.copies_heat_peak_c), rise)


# ------------------------------------------------------------------ trolleys
func set_trolley(id: String, out: bool):
	var T: Dictionary = trolleys[id]
	T.out = out
	T.node.position = T.out_pos if out else T.pos


func trolley_ahead(r) -> String:
	var fwd := Vector3(sin(r.yaw), 0, cos(r.yaw))
	for id in trolleys:
		var T: Dictionary = trolleys[id]
		if not T.out:
			continue
		var d: Vector3 = T.out_pos - r.pos
		d.y = 0
		if d.length() < 4.0 and d.normalized().dot(fwd) > 0.5:
			return id
	return ""


# ------------------------------------------------------------------ the robots' work finished
func on_work_done(t: Dictionary, r):
	# a ticket for several robots closes when the last of them has finished its work
	if not t.has("worked"):
		t.worked = []
	if not (r.rid in t.worked):
		t.worked.append(r.rid)
	if int(t.robots) > 1 and t.worked.size() < mini(int(t.robots), t.assignee.size()):
		main.bots.speak(r, "arrive", {})
		return
	match t.action:
		"reset":
			remote_reset(t)
			bus.close(t, "done", now)
			main.bots.speak(r, "done_ok", {})
		"clean":
			if valves.has(t.device):
				set_wet(t.device, false)
			bus.close(t, "done", now)
		"clear":
			for id in trolleys:
				if t.object == id:
					set_trolley(id, false)
			main.bots.speak(r, "clear", {})
			bus.close(t, "done", now)
		"care_visit":
			main.bots.speak(r, "not_found", {})
			bus.close(t, "not_found", now)
		"patrol_line":
			main.bots.set_line(r, t.object)
			main.bots.speak(r, "line_change", {"line": S.v2.tickets.lines.get(t.object, t.object)})
			bus.close(t, "done", now)
		_:
			main.bots.speak(r, "done_ok", {})
			bus.close(t, "done", now)


func guide_job(t: Dictionary):
	if t.action == "verify_sign":
		main.signs.guide_take(t)     # 6B2 lane A: the guide walks to the sign
		return
	if t.action == "escort" and main.escort != null and main.escort.take(t):     # 6B2 lane C: the tour
		return
	bus.arrive(t, "guide")
	bus.close(t, "done", now)


func on_bus_event(_e: Dictionary):
	pass


## The system resets the device behind a ticket (after a robot confirmed it, or unconfirmed).
func remote_reset(t: Dictionary):
	var dev: String = t.device
	if sections.has(dev):
		if not sections[dev].on:
			set_section(dev, true)
	elif dev == "breaker_door":
		set_doors(true)
	elif valves.has(dev):
		set_valve(dev, false)
	elif pumps.has(dev):
		pumps[dev] = true
		device_visual(dev, true)
	elif dev == "gate_outfall":
		set_gate("outfall", false)


# ------------------------------------------------------------------ perception
func player_zone() -> String:
	return main.world.zone


## Where the system believes she is: her body, or the beacon's recorded spot while it replays (lane B, imitate.gd).
func sys_pos() -> Vector3:
	return main.imitate.beacon_pos() if main.imitate != null and main.imitate.replaying() else main.player.body.position


func sys_zone() -> String:
	return main.world_zone(sys_pos(), true) if main.imitate != null and main.imitate.replaying() else player_zone()


## Applied after a robot's range / angle / line-of-sight test passed.
func may_see(r) -> bool:
	var eye := Vector3(r.pos.x, r.floor_y + float(r.cfg.eye), r.pos.z)
	var chest: Vector3 = main.player.chest_pos()
	for c in clouds():
		if seg_sphere(eye, chest, c[0], float(c[1])):
			return false
	var z := player_zone()
	if not is_dark(z):
		return true
	if coat_wet:
		return false
	return background(eye, chest) < float(Y.perception.ir_warm_min_c)


## What the infrared sees behind her: the first surface past her along the robot's line, from the thermal view's data.
func background(eye: Vector3, chest: Vector3) -> float:
	var dir := (chest - eye).normalized()
	var from := chest + dir * 0.6
	var hit = main.thermal.first_hit(from, from + dir * 60.0)
	if hit == null:
		return float(Y.perception.rain_c)
	return float(hit.T)


func seen_registered(r):
	if return_cool > 0.0:
		return
	var z := sys_zone()
	if z in Y.perception.registered.visitor_zones or z == "":
		return
	if main.signs.visitor_ok(main.player.body.position):     # 6B2 lane A: a visitor sign
		return
	if main.escort != null and main.escort.covered():     # 6B2 lane C: on the tour beside the guide
		return
	return_visitor(r)


func return_visitor(r):
	if main.lead != null and main.lead.take(r):    # lane F: a care worker walks her back (lead.gd)
		return
	return_cool = 8.0
	returns += 1
	var O: Dictionary = Y.perception.registered.offzone_ticket
	var p: Vector3 = sys_pos()
	var t := open_ticket("robot", "visitor", O.action, "visitor", int(O.priority), [p.x, p.y, p.z], {"about": "player", "no_merge": true})
	bus.close(t, "done", now)
	if r != null:
		main.bots.speak(r, "offzone", {})
	main.clock_bonus_s += float(Y.tickets.actions.return_visitor.clock_cost_s)
	var C: Dictionary = S.v2.systems.return_card
	var q: Vector3 = main.anchor("guide_robot") + Vector3(-2.0, 0.05, 1.5)
	if main.testing:
		main.player.place(q, 0.0)
		main.hud.card([[C.title, 28]] + C.body.map(func(b): return [b, 17]) + [[C.time, 15]], true)
		main.hud.hide_card()
		return
	main.player.frozen = true
	await main.hud.fade_to(1.0, 0.4).finished
	main.player.place(q, 0.0)
	main.world.snap_mood(q)
	main.hud.card([[C.title, 28], ["", 6]] + C.body.map(func(b): return [b, 17]) + [["", 6], [C.time, 15, Color(0.4, 0.38, 0.35)]], true)
	await get_tree().create_timer(4.0).timeout
	main.hud.hide_card()
	await main.hud.fade_to(0.0, 0.5).finished
	main.player.frozen = false


func busy_seen(r):
	if r.busy_said:
		return
	r.busy_said = true
	main.bots.speak(r, "busy_see", {})
	var p: Vector3 = main.player.body.position
	var B: Dictionary = Y.perception.busy_see_ticket
	open_ticket("robot", "seen_" + r.rid, B.action, "visitor", int(B.priority), [p.x, r.floor_y, p.z], {"about": "player", "reserve": r.rid, "no_merge": true})
	first("busy_queue_first", S.v2.systems.busy_queue_first)


func report_seen(r):
	if main.flags.get("ch8_registered", false) or report_cool.get(r.rid, 0.0) > 0.0:
		return
	report_cool[r.rid] = 20.0
	var p: Vector3 = main.player.body.position
	var R: Dictionary = Y.perception.report_ticket
	open_ticket("robot", "seen_" + r.rid, R.action, "visitor", int(R.priority), [p.x, r.floor_y, p.z], {"about": "player", "robots": int(R.robots)})


# ------------------------------------------------------------------ per frame
func tick(dt: float):
	now += dt
	return_cool = maxf(0.0, return_cool - dt)
	push_cool = maxf(0.0, push_cool - dt)
	for k in report_cool.keys():
		report_cool[k] -= dt
	var p: Vector3 = main.player.body.position
	var z := player_zone()
	# the coat: wet outdoors in the rain, dries indoors
	if z in L.systems.outdoor:
		coat_wet = true
		dry_t = 0.0
	else:
		dry_t += dt
		if dry_t >= float(Y.perception.coat_dry_s):
			coat_wet = false
	# steam clouds grow and fade; the core pushes her out
	for id in valves:
		var v: Dictionary = valves[id]
		var R := float(Y.steam.cloud_radius_m)
		if v.open:
			v.r = minf(R, v.r + R / float(Y.steam.cloud_grow_s) * dt)
			if v.node:
				(v.node.process_material as ParticleProcessMaterial).emission_sphere_radius = maxf(0.5, v.r * 0.8)
			var flat := Vector3(p.x - v.center.x, 0, p.z - v.center.z)
			if flat.length() < float(Y.steam.core_radius_m) and absf(p.y - v.center.y) < 3.0 and not main.player.flying:
				var out := flat.normalized() if flat.length() > 0.05 else Vector3(1, 0, 0)
				main.player.body.position = Vector3(v.center.x, p.y, v.center.z) + out * (float(Y.steam.core_radius_m) + 0.1)
				if push_cool <= 0.0:
					push_cool = 3.0
					main.runner.now(S.v2.devices.steam_push)
			if v.blocked_t >= 0.0 and now - v.blocked_t >= float(Y.steam.blocked_remote_close_s):
				var t = v.get("ticket")
				set_valve(id, false)
				if t != null and bus.is_open(t):
					bus.close(t, "done", now)
		elif v.r > 0.0:
			v.r = maxf(0.0, v.r - R / maxf(float(v.fade), 0.1) * dt)
	main.thermal.saturate = in_steam(main.player.camera.global_position)
	water_tick(dt)
	cooling_tick(dt)
	# the camera: three seconds in a powered light pool opens an inspect where she stands
	var pool := lit_pool(p)
	if pool != "" and main.robots.escort == null and not main.player.flying and not (main.escort != null and main.escort.covered()) and not (main.flags.get("ch8_registered", false) and sys_zone() in Y.perception.registered.visitor_zones):
		if pool != dwell_pool:
			dwell_pool = pool
			dwell_t = 0.0
		dwell_t += dt
		if dwell_t >= float(Y.perception.camera_dwell_s) and dwell_done != pool:
			dwell_done = pool
			var CT: Dictionary = Y.perception.camera_ticket
			open_ticket("auto", "spot_" + pool, CT.action, "visitor", int(CT.priority), [p.x, p.y, p.z], {"about": "player"})
			first("camera_seen_first", S.v2.systems.camera_seen_first)
	else:
		dwell_pool = ""
		dwell_t = 0.0
		if pool == "":
			dwell_done = ""
	# unconfirmed resets
	for t in bus.overdue(now):
		remote_reset(t)
		bus.close(t, "unconfirmed", now)
		first("unconfirmed_reset", S.v2.systems.unconfirmed_reset)
	# carts stop for a trolley in the lane; robots stop at a locked door on their walk
	for id in main.bots.bots:
		var r = main.bots.bots[id]
		if r.kind == "cart":
			var tr := trolley_ahead(r)
			var was: bool = r.halt
			r.halt = tr != ""
			if r.halt and not was:
				var F: Dictionary = Y.trolley.fault
				open_ticket("robot", tr, F.action, "blocked", int(F.priority), [trolleys[tr].out_pos.x, float(L.meta.ground_y), trolleys[tr].out_pos.z])
		elif r.job == null and r.phase != "home" and r.path.size() > 0:
			var w = r.path[r.wp]
			var cut := door_cut(r.pos, Vector3(w.x, r.floor_y, w.z))
			if cut and not r.halt:
				r.halt = true
				line_cut(r)
			elif not cut:
				r.halt = false
	if queue_l.visible and Engine.get_physics_frames() % 15 == 0:
		refresh_queue()
	result_t -= dt
	if result_dirty and result_t <= 0.0 and not main.free_mode and main.reef.landed:
		result_t = 5.0
		result_dirty = false
		main.finale.result_extra = heat.duplicate()
		main.finale.write_result()


func lit_pool(p: Vector3) -> String:
	if is_dark(player_zone()):
		return ""
	for a in L.v2.lit_areas:
		if not sections.has(a.section) or not sections[a.section].on:
			continue
		if p.x >= a.min[0] and p.x <= a.max[0] and p.y >= a.min[1] and p.y <= a.max[1] and p.z >= a.min[2] and p.z <= a.max[2]:
			return a.id
	return ""


## Close every open ticket and send the robots back to their rounds (tests; a fresh start).
func clear_tickets():
	for t in bus.live():
		bus.close(t, "done", now)
	for id in main.bots.bots:
		var r = main.bots.bots[id]
		r.job = null
		r.phase = ""
		r.route = []
		r.halt = false


func toggle_queue():
	queue_l.visible = not queue_l.visible
	refresh_queue()


func refresh_queue():
	var rows := [S.v2.tickets.debug_queue]
	for t in bus.live():
		rows.append(row(t))
	queue_l.text = "\n".join(rows)
