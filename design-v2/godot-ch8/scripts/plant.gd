extends Node3D
## 北岸 2.0, step A: the plant's three layers at run time. Builds what moves or answers (ladders, hatches, tiles, the
## louvre, the loft door, water, the sand-table model, the mother's marks) from layout.json, and runs traversal
## (ladder mounting, hold-E openers, wading, fall rescue), zone entry (barks, codex, the compute commit, the safe room)
## and zone-based detail visibility. Every word comes from story.json (v2, v2x); every position from layout.json.

var main
var L: Dictionary
var S: Dictionary
var V: Dictionary
var layer_of := {}
var dist := {}                 # zone -> {zone: graph distance}
var ladders := {}              # id -> layout entry (+ ymax at run time)
var openers := {}              # id -> {d, pivot, shape, open, locked}
var waters: Array = []
var devices := {}              # id -> layout entry
var cur_zone := ""
var entered := {}
var layers_entered := {}
var marks := {}
var marks_done := false
var model_parts := {}          # button id -> [MeshInstance3D]
var model_lit := ""
var model_intro := false
var commits := 0               # how many times the compute commit actually wrote the last step (must stay 1)
var show_all := false
var hist: Array = []           # recent solid footing
var hist_t := 0.0
var rescuing := false
var rescues := 0
var wading := false
var wade_hinted := false
var splash_t := 0.0
var deep_cool := 0.0
var vis_zone := "?"
var splash: AudioStreamWAV
var placed_seen := -1
var water_nodes := {}          # water id -> MeshInstance3D (its surface)


func setup(m):
	main = m
	L = m.L
	S = m.S
	V = L.get("v2", {})
	layer_of = V.get("layer_of", {})
	var adj := {}
	for n in L.graph.nodes:
		adj[n.id] = []
	for e in L.graph.edges:
		adj[e.from].append(e.to)
		adj[e.to].append(e.from)
	for a in adj:
		var d := {a: 0}
		var q := [a]
		while q.size() > 0:
			var c: String = q.pop_front()
			for b in adj[c]:
				if not d.has(b):
					d[b] = d[c] + 1
					q.append(b)
		dist[a] = d
	for l in L.ladders:
		ladders[l.id] = l.duplicate()
		build_ladder(l)
	for o in L.openers:
		build_opener(o)
	for w in L.water:
		waters.append(w)
		var W: Dictionary = w
		var mi: MeshInstance3D = main.world.mesh(main.world.zone_node(W.zone), main.world.box_mesh(Vector3(float(W.x1) - float(W.x0), 0.02, float(W.z1) - float(W.z0))),
			main.world.mats.water_cold if float(W.temp) < 34.0 else main.world.mats.water_warm,
			Vector3((float(W.x0) + float(W.x1)) * 0.5, float(W.y) - 0.01, (float(W.z0) + float(W.z1)) * 0.5), float(W.temp))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "water_" + str(W.id)
		mi.visible = not W.get("hidden", false)
		water_nodes[W.id] = mi
	for d in L.devices:
		devices[d.id] = d
	build_model()
	build_marks()
	splash = make_splash()


func zname(z: String) -> String:
	return S.v2.zones.get(z, z)


# ------------------------------------------------------------------ building
func build_ladder(l: Dictionary):
	var W = main.world
	var yaw := float(l.yaw)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var base := Vector3(float(l.x), 0, float(l.z)) + f * 0.36
	var y0 := float(l.y0)
	var y1 := float(l.y1)
	var h := y1 - y0 + 1.0
	var xf := []
	for sx in [-0.22, 0.22]:
		xf.append(Transform3D(Basis().scaled(Vector3(0.05, h, 0.05)), base + side * sx + Vector3(0, y0 + h * 0.5, 0)))
	var y := y0 + 0.3
	while y < y1 + 0.9:
		xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.44, 0.035, 0.035)), base + Vector3(0, y, 0)))
		y += 0.3
	if l.get("cage", false):
		var yy := y0 + 2.4
		while yy < y1 + 0.9:
			for k in 5:
				var a := -PI * 0.5 + PI * k / 4.0
				var p := Vector3(float(l.x), yy, float(l.z)) + f * 0.36 + (side * sin(a) - f * cos(a)) * 0.42
				xf.append(Transform3D(Basis(Vector3.UP, yaw + a).scaled(Vector3(0.36, 0.04, 0.04)), p))
			yy += 1.0
		for a in [-PI * 0.4, 0.0, PI * 0.4]:
			var hh := y1 + 0.9 - (y0 + 2.4)
			var p2 := Vector3(float(l.x), y0 + 2.4 + hh * 0.5, float(l.z)) + f * 0.36 + (side * sin(a) - f * cos(a)) * 0.42
			xf.append(Transform3D(Basis().scaled(Vector3(0.04, hh, 0.04)), p2))
	var mmi = W.multimesh(W.zone_node(l.zones[1]), W.box_mesh(Vector3.ONE), W.mats.paint_yellow if l.get("cage", false) else W.mats.metal_dark, xf, 30.0)
	mmi.name = "ladder_" + str(l.id)


func build_opener(o: Dictionary):
	var W = main.world
	var p: Vector3 = W.v3(o.pos)
	var sz: Array = o.size
	var hinge: String = o.hinge
	var kind: String = o.kind
	var pivot := Node3D.new()
	pivot.name = "opener_" + str(o.id)
	W.add_child(pivot)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var lid_mat: Material = W.mats.grating if kind in ["hatch", "hatch_round"] else (W.mats.floor_white if kind == "tile" else (W.mats.grille if kind == "louvre" else W.mats.door_dark))
	if kind == "door":
		var w := float(sz[0])
		var h := float(sz[1])
		pivot.position = p + Vector3(-w * 0.5, 0, 0)
		W.mesh(pivot, W.box_mesh(Vector3(w, h, 0.06)), W.mats.door_dark, Vector3(w * 0.5, h * 0.5, 0), 27.0)
		W.mesh(pivot, W.box_mesh(Vector3(0.12, 0.04, 0.06)), W.mats.metal_dark, Vector3(w - 0.15, 1.05, -0.06), 27.0)
		bs.size = Vector3(w, h, 0.1)
		cs.position = Vector3(w * 0.5, h * 0.5, 0)
	else:
		var sx := float(sz[0])
		var sz2 := float(sz[1])
		var th := 0.06 if kind != "tile" else 0.1
		var off := Vector3.ZERO
		match hinge:
			"n":
				pivot.position = p + Vector3(0, 0, -sz2 * 0.5)
				off = Vector3(0, -th * 0.5, sz2 * 0.5)
			"s":
				pivot.position = p + Vector3(0, 0, sz2 * 0.5)
				off = Vector3(0, -th * 0.5, -sz2 * 0.5)
		if kind == "hatch_round":
			W.mesh(pivot, W.cyl_mesh(sx * 0.5, sx * 0.5, th, 24), W.mats.grating, off, 30.0)
			W.mesh(pivot, W.box_mesh(Vector3(0.3, 0.04, 0.05)), W.mats.metal_dark, off + Vector3(0, th * 0.5 + 0.02, 0), 30.0)
		else:
			W.mesh(pivot, W.box_mesh(Vector3(sx, th, sz2)), lid_mat, off, 24.0 if kind == "tile" else 30.0)
			W.mesh(pivot, W.box_mesh(Vector3(0.25, 0.03, 0.04)), W.mats.metal_dark, off + Vector3(0, th * 0.5 + 0.015, sz2 * 0.35 * (1.0 if hinge == "n" else -1.0)), 30.0)
		if kind == "louvre":
			for k in 6:
				W.mesh(pivot, W.box_mesh(Vector3(sx, 0.02, 0.08)), W.mats.louvre_glow, off + Vector3(0, -0.04, -sz2 * 0.5 + 0.1 + k * 0.2), 46.0)
		bs.size = Vector3(sx, maxf(th, 0.12), sz2)
		cs.position = off
	cs.shape = bs
	body.add_child(cs)
	pivot.add_child(body)
	openers[o.id] = {"d": o, "pivot": pivot, "shape": cs, "open": false, "locked": false}


func build_model():
	var M: Dictionary = V.get("model", {})
	if M.is_empty():
		return
	var W = main.world
	var c: Vector3 = W.v3(M.pos)
	var sc := float(M.scale)
	var o: Array = M.origin
	var tb: Array = M.table
	var parent: Node3D = W.zone_node("visitor")
	W.mesh(parent, W.box_mesh(Vector3(float(tb[0]), c.y - float(L.meta.ground_y), float(tb[1]))), W.mats.cabinet, Vector3(c.x, (c.y + float(L.meta.ground_y)) * 0.5, c.z), 25.0)
	W.mesh(parent, W.box_mesh(Vector3(float(tb[0]) - 0.06, 0.012, float(tb[1]) - 0.06)), W.mats.model_grey, c + Vector3(0, 0.006, 0), 25.0)
	var glass = W.mesh(parent, W.box_mesh(Vector3(float(tb[0]), 0.42, float(tb[1]))), W.mats.glass, c + Vector3(0, 0.22, 0), 25.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.add_to_group("no_thermal")
	for part in M.parts:
		var px := c.x + (float(part.c[0]) - float(o[0])) * sc
		var pz := c.z + (float(part.c[1]) - float(o[1])) * sc
		var h := maxf(0.004, float(part.h) * sc)
		var mat: Material = W.mats.model_grey if part.kind == "blank" else W.mats.model_white
		if part.get("btn") != null:
			mat = W.mats.model_white.duplicate()
		var mi: MeshInstance3D
		if part.kind == "cyl":
			var r := maxf(0.003, float(part.r) * sc)
			mi = W.mesh(parent, W.cyl_mesh(r * (0.72 if part.id == "stack" else 1.0), r, h, 12), mat, Vector3(px, c.y + 0.012 + h * 0.5, pz), 25.0)
		else:
			mi = W.mesh(parent, W.box_mesh(Vector3(maxf(0.004, float(part.s[0]) * sc), h, maxf(0.004, float(part.s[1]) * sc))), mat, Vector3(px, c.y + 0.012 + h * 0.5, pz), 25.0)
		mi.name = "model_" + str(part.id)
		if part.get("btn") != null:
			if not model_parts.has(part.btn):
				model_parts[part.btn] = []
			model_parts[part.btn].append(mi)
	for b in S.v2.model.buttons:
		var a: Vector3 = main.anchor("model_" + b.id)
		var bn = W.mesh(parent, W.cyl_mesh(0.035, 0.04, 0.03, 12), W.mats.screen_amber, a, 26.0)
		bn.name = "button_" + b.id
		var l = W.label(parent, b.label, a + Vector3(0, 0.02, 0.07), 0.0, 24, Color(0.85, 0.85, 0.8), 0.0012)
		l.rotation.x = -PI / 2


func build_marks():
	var W = main.world
	for mk in S.v2.marks.items:
		var a: Vector3 = main.anchor(mk.at)
		var yaw := float(V.get("mark_yaw", {}).get(mk.id, 0.0))
		var txt: String = S.v2x.mark_written.get(mk.id, "")
		var l = W.label(W.zone_node(mark_zone(mk.id)), txt, a + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.03), yaw, 30 if mk.id != "mark_pump" else 56,
			Color(0.42, 0.3, 0.2, 0.95), 0.0024)
		l.name = "mark_" + str(mk.id)
		l.shaded = true


func mark_zone(id: String) -> String:
	return str(V.get("mark_zone", {}).get(id, "med"))


func make_splash() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.35)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var t := float(i) / rate
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		var v := lp * exp(-t * 9.0) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


# ------------------------------------------------------------------ interaction (interact.gd asks)
func on_ladder() -> bool:
	return main.player.ladder != null


## The traversal thing at hand: a ladder end she stands at, or a hatch/tile/louvre/door within reach. Angle-free.
func trav_pick():
	var P = main.player
	var feet: Vector3 = P.body.position
	if P.ladder != null:
		var op: String = P.ladder.get("opener", "")
		if op != "" and not openers[op].open:
			return {"kind": "opener", "id": op, "pos": W3(openers[op].d.pos), "dist": 0.5}
		return null
	var best = null
	var best_d := 99.0
	for id in ladders:
		var l: Dictionary = ladders[id]
		for end in ["bot", "top"]:
			var q: Array = l.bot_out if end == "bot" else l.top_out
			var lv := float(l.y0) if end == "bot" else float(l.y1)
			if absf(feet.y - lv) > 0.9:
				continue
			if end == "top" and l.opener != "" and not openers[l.opener].open:
				continue
			var hd := Vector2(feet.x - float(q[0]), feet.z - float(q[2])).length()
			var hd2 := Vector2(feet.x - float(l.x), feet.z - float(l.z)).length()
			var d := minf(hd, hd2)
			if d < 1.1 and d < best_d:
				best_d = d
				best = {"kind": "ladder", "id": id + "|" + end, "pos": Vector3(float(l.x), lv + 1.0, float(l.z)), "dist": d}
	for id in openers:
		var O: Dictionary = openers[id]
		if O.open and not O.locked:
			continue
		var p := W3(O.d.pos)
		var eye: Vector3 = P.eye_pos()
		var d3 := minf((p - eye).length(), (p - feet).length())
		if d3 < 2.2 and d3 < best_d + 0.6:
			best_d = d3
			best = {"kind": "opener", "id": id, "pos": p, "dist": d3}
	return best


func W3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func extra_cands() -> Array:
	var out := []
	for l in S.v2.looks:
		for p in main.interact.anchor_list(l.at):
			out.append(["look", l.id, p, float(l.r)])
	for mk in S.v2.marks.items:
		out.append(["mark", mk.id, main.anchor(mk.at), 1.6])
	for id in devices:
		out.append(["device", id, main.anchor("dev_" + id), 1.8])
	for b in S.v2.model.buttons:
		out.append(["model", b.id, main.anchor("model_" + b.id), 1.1])
	return out


func prompt(t: Dictionary) -> String:
	var U: Dictionary = S.v2.ui
	match t.kind:
		"ladder":
			return U.ladder
		"opener":
			var O: Dictionary = openers[t.id]
			if O.locked:
				return S.v2x.ui.locked
			return {"hatch": U.hatch_open, "hatch_round": U.hatch_open, "tile": U.tile_open, "louvre": U.louvre_open, "door": S.v2x.ui.door_open}[O.d.kind]
		"mark":
			return S.ui.prompt_look % S.v2.marks.label
		"device":
			if main.systems != null:
				return main.systems.device_prompt(t.id)
			return S.ui.prompt_look % device_label(t.id)
		"model":
			return U.model_button
	return ""


func device_label(id: String) -> String:
	var d: Dictionary = devices[id]
	var Lb: Dictionary = S.v2x.device_labels
	if Lb.has(id):
		return Lb[id]
	if Lb.has(str(d.kind)):
		return Lb[str(d.kind)]
	return Lb.get(id.rsplit("_", true, 1)[0], id)


func use(t: Dictionary):
	match t.kind:
		"ladder":
			var parts: PackedStringArray = str(t.id).split("|")
			mount(parts[0], parts[1] == "top")
		"mark":
			read_mark(t.id)
		"device":
			var d: Dictionary = devices[t.id]
			main.interact.cool["device" + t.id] = 3.0
			if main.systems != null and main.systems.device_tap(t.id):
				return
			main.runner.now([["sys", device_label(t.id), 3], ["sys", S.v2x.device_text.get(str(d.kind), ""), 4]])
		"model":
			press(t.id)


func mount(id: String, from_top: bool):
	var l: Dictionary = ladders[id]
	update_ladder(l)
	main.player.mount(l, from_top)
	main.sfx.cue("blip_data")


func update_ladder(l: Dictionary):
	var op: String = l.opener
	l["ymax"] = float(l.y1) - 1.95 if op != "" and not openers[op].open else float(l.y1)


func can_open(id: String) -> bool:
	return openers.has(id) and not openers[id].open and not openers[id].locked


func open(id: String, animate := true):
	var O: Dictionary = openers[id]
	if O.locked or O.open:
		return
	O.open = true
	O.shape.disabled = true
	var rot := Vector3.ZERO
	match str(O.d.hinge):
		"n": rot = Vector3(deg_to_rad(-100.0), 0, 0)
		"s": rot = Vector3(deg_to_rad(100.0), 0, 0)
		"w": rot = Vector3(0, deg_to_rad(100.0), 0)
	if animate and not main.testing:
		create_tween().tween_property(O.pivot, "rotation", rot, 0.6).set_trans(Tween.TRANS_SINE)
	else:
		O.pivot.rotation = rot
	main.sfx.cue("read")


func close(id: String):
	var O: Dictionary = openers[id]
	O.open = false
	O.shape.disabled = false
	O.pivot.rotation = Vector3.ZERO


# ------------------------------------------------------------------ looks, marks, model
func read_mark(id: String):
	var mk: Dictionary = {}
	for m in S.v2.marks.items:
		if m.id == id:
			mk = m
	main.interact.cool["mark" + id] = 4.0
	var steps := [["sys", mk.text, 5], ["pause", 1.0], ["yao", mk.yao]]
	if mk.has("yao2"):
		steps.append(["yao", mk.yao2])
	if main.free_mode:
		main.runner.now(steps)
		return
	marks[id] = true
	if marks.size() >= S.v2.marks.items.size() and not marks_done:
		marks_done = true
		steps.append_array(S.v2.marks.all)
		main.codex_unlock(S.v2.marks.codex.id)
	main.runner.now(steps)


func press(id: String):
	main.interact.cool["model" + id] = 2.0
	model_lit = id
	for b in model_parts:
		for mi in model_parts[b]:
			var m: StandardMaterial3D = mi.get_surface_override_material(0)
			m.emission_enabled = b == id
			m.emission = Color(1.0, 0.75, 0.4)
			m.emission_energy_multiplier = 1.6
	var steps := []
	if not model_intro:
		model_intro = true
		steps.append_array(S.v2.model.intro)
	for b in S.v2.model.buttons:
		if b.id == id:
			steps.append_array(b.say)
	main.sfx.cue("blip_npc")
	main.runner.now(steps)


## Extra lines a v2 look plays (the guide's north-blank line after the model's missing half).
func look_extra(id: String) -> Array:
	if id == "v2_model_missing":
		return S.v2.model.north_blank
	return []


func on_look(id: String):
	if main.free_mode:
		return
	for c in S.v2.codex_add:
		if c.unlock == "look:" + id:
			main.codex_unlock(c.id)


# ------------------------------------------------------------------ per frame
func tick(dt: float):
	var P = main.player
	for id in ladders:
		update_ladder(ladders[id])
	if P.ladder != null:
		update_ladder(P.ladder)
	if main.phase == "exit":
		for id in openers:
			var O: Dictionary = openers[id]
			if O.d.locks_exit and not O.locked and not (main.predict != null and main.predict.exit_way_open(id)):    # lane E
				O.locked = true
				if O.open:
					close(id)
	var z: String = main.world.zone
	if z != cur_zone:
		var was := cur_zone
		cur_zone = z
		if z != "":
			on_enter(z, was)
	visibility()
	wade(dt)
	fall_watch(dt)


func on_enter(z: String, _from: String):
	var first: bool = not entered.has(z)
	entered[z] = true
	if main.free_mode:
		return
	var lay := int(layer_of.get(z, 0))
	if first:
		for b in S.v2.barks:
			if b.trigger == "first_enter_zone" and b.zone == z:
				main.runner.run(b.steps)
		for c in S.v2.codex_add:
			if c.unlock == "enter:" + z:
				main.codex_unlock(c.id)
	# the gallery is in the water layer on paper but it is lit and at ground level: the "down here" line waits for a real basement
	if z != "gallery" and not layers_entered.has(lay):
		layers_entered[lay] = true
		for b in S.v2.barks:
			if b.trigger == "first_enter_layer" and int(b.layer) == lay:
				main.runner.run(b.steps)
	if z == str(V.get("commit_zone", "compute")):
		commit_compute()
	if z == str(V.get("safe_room", "pump_house")) and main.reef.landed:
		main.checkpoint_at(str(V.get("safe_spot", "pump_safe")))
		main.hud.say("", S.v2.ui.checkpoint, "sys", 2.5)


## Entering the compute hall by any way does what its door did: the last step of the prediction is written, once.
func commit_compute():
	var I = main.interact
	var bid := str(V.get("commit_bark", "b_compute"))
	if I.barked.get(bid, false):
		return
	I.barked[bid] = true
	main.on_bark(bid)
	for b in S.barks:
		if b.id == bid:
			main.runner.run(b.steps)


func visibility():
	var P = main.player
	var all: bool = show_all or (main.free_mode and P.flying) or main.touring
	var key := ("*" if all else cur_zone)
	if key == vis_zone:
		return
	vis_zone = key
	var d: Dictionary = dist.get(cur_zone, {})
	for z in main.world.zone_nodes:
		var n: Node3D = main.world.zone_nodes[z]
		n.visible = all or cur_zone == "" or not dist.has(z) or int(d.get(z, 99)) <= 1


## Systems move a water surface: level = depth over the volume's floor (step B: the intake drains, the gallery floods).
func set_water(id: String, level: float):
	for w in waters:
		if w.id == id:
			var y: float = float(w.floor) + level
			if absf(float(w.y) - y) < 0.0005:
				return
			w.y = y
			var mi: MeshInstance3D = water_nodes.get(id)
			if mi != null:
				mi.position.y = y - 0.01
				if w.get("hidden", false):
					mi.visible = level > 0.02
			return


func floor_below(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -8, 0))
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else p.y


func water_at(p: Vector3):
	for w in waters:
		if p.x > float(w.x0) and p.x < float(w.x1) and p.z > float(w.z0) and p.z < float(w.z1) and p.y < float(w.y) and p.y > float(w.floor) - 1.0:
			return w
	return null


func wade(dt: float):
	var P = main.player
	var p: Vector3 = P.body.position
	var w = water_at(p)
	deep_cool = maxf(0.0, deep_cool - dt)
	var depth := 0.0 if w == null else float(w.y) - p.y
	if depth > 1.25 and not P.flying:
		P.speed_mul = 1.0
		if deep_cool <= 0.0:
			deep_cool = 4.0
			main.hud.say("", S.v2.ui.too_deep, "sys", 3.0)
		if hist.size() > 0:
			P.place(hist[hist.size() - 1], P.body.rotation.y)
		return
	var now := depth > float(main.Y.water.wade_above_m)
	P.speed_mul = float(main.Y.water.wade_speed) if now else 1.0
	if now and not wading and not wade_hinted and not main.free_mode:
		wade_hinted = true
		main.hud.say("", S.v2.ui.wade + "  " + (S.v2.ui.wade_cold if float(w.temp) < 34.0 else S.v2.ui.wade_warm), "sys", 4.0)
	wading = now
	if now:
		splash_t -= dt * Vector2(P.body.velocity.x, P.body.velocity.z).length()
		if splash_t <= 0.0:
			splash_t = 1.3
			main.sfx.cue_stream(splash)


## A fall off a catwalk, roof or ladder: fade, and she is back on the last solid footing. No other penalty.
func fall_watch(dt: float):
	var P = main.player
	if P.flying or P.ladder != null or rescuing:
		return
	var p: Vector3 = P.body.position
	if p.z > -186.0 or P.placed_n != placed_seen:
		placed_seen = P.placed_n
		hist.clear()
		return
	if P.body.is_on_floor():
		hist_t += dt
		if hist_t >= 0.25:
			hist_t = 0.0
			hist.append(p)
			if hist.size() > 16:
				hist.pop_front()
		return
	if p.y < P.last_floor.y - 3.0 or p.y < -40.0:
		rescue()


func rescue():
	rescuing = true
	rescues += 1
	var P = main.player
	var back: Vector3 = P.last_floor
	if hist.size() > 0:
		back = hist[maxi(0, hist.size() - 4)]
	if main.testing:
		P.place(back + Vector3(0, 0.05, 0), P.body.rotation.y)
		rescuing = false
		return
	P.frozen = true
	await main.hud.fade_to(1.0, 0.25).finished
	P.place(back + Vector3(0, 0.05, 0), P.body.rotation.y)
	main.world.snap_mood(P.body.position)
	await main.hud.fade_to(0.0, 0.4).finished
	P.frozen = false
	rescuing = false
