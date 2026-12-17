extends Node
## North Shore 2.0, step B part 2, lane A: the marker on the blank sign plates ("write").
## E at a blank plate writes one of the texts that plate allows (layout v2 devices: texts). Works with the interface
## off; nothing is logged. Robots read the signs: detour / closed take the edge in front of the sign out of their
## walk (patrol: they turn back; on a job: they re-route on their graph, or stop and the bus opens a ticket when there
## is no other way). After one robot has obeyed unregistered signs `verify_after_detours` times, the bus opens
## verify_sign: the guide walks there and keeps the sign if one of her tickets matches it, otherwise wipes it.
## The v7 crab in the old pump house reads gate_open on the pump-house plate and reopens the intake gate, telling
## no one. Every number comes from systems.json `signs`.

var main
var S: Dictionary
var L: Dictionary
var Y: Dictionary
var slots := {}                # slot id -> {id, pos, anchor, yaw, texts, object, zone, text, kept, label}
var obeyed := {}               # robot id -> obediences of unregistered signs since the last verify
var last_obey := {}            # robot id -> [slot id, time]
var cool := {}                 # "rid|slot" -> seconds
var stopped := {}              # robot id -> slot id (no other path)
var said := {}
var log_obey: Array = []       # [{rid, slot, how, t}] (tests)
# the chooser
var panel: PanelContainer
var box: VBoxContainer
var choosing := ""
var cur := 0
# the guide's verify walk
var g_queue: Array = []
var g_job = null
var g_phase := ""
var g_route: Array = []
var g_ri := 0
var g_t := 0.0
var g_home := Vector3.ZERO
var g_yaw0 := 0.0
var verdicts: Array = []       # [{slot, kept, ticket}] (tests)
# the v7 crab
var crab: Node3D
var crab_path: Array = []
var crab_len := 0.0
var crab_state := "home"       # home / go / back
var crab_s := 0.0
var crab_t0 := 0.0
var crab_trips := 0


func setup(m):
	main = m
	S = m.S
	L = m.L
	Y = m.Y
	for d in L.devices:
		if str(d.kind) != "sign_slot":
			continue
		var a: Vector3 = main.anchor("dev_" + d.id)
		var yaw := float(d.yaw)
		var lb := Label3D.new()
		lb.text = ""
		lb.font_size = 64
		lb.pixel_size = 0.0035
		lb.modulate = Color(0.08, 0.09, 0.1)
		lb.outline_size = 0
		lb.double_sided = true
		lb.position = a + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.06)
		lb.rotation.y = yaw
		lb.width = 420
		lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		add_child(lb)
		slots[d.id] = {"id": d.id, "pos": main.world.v3(d.pos), "anchor": a, "yaw": yaw, "texts": d.get("texts", []), "object": str(d.get("object", d.zone)),
			"zone": str(d.zone), "text": "", "kept": false, "label": lb}
	panel = main.hud.panel(Color(0.93, 0.9, 0.82, 0.96), Color("b08a5a"))
	panel.size = Vector2(460, 10)
	main.hud.place(panel, Vector2(0.5, 0.5), Vector2(-230, -120))
	panel.visible = false
	main.hud.root.add_child(panel)
	box = panel.get_child(0)
	g_home = main.anchor("guide_robot")
	build_crab()


func SG() -> Dictionary:
	return Y.signs


func W() -> Dictionary:
	return S.v2.signs_write


func blocking(s: Dictionary) -> bool:
	return s.text in ["detour", "closed"]


func earshot(p: Vector3) -> bool:
	var q: Vector3 = main.player.body.position
	return main.bots.hd(p, q) <= float(Y.robots_speech.earshot_m) and absf(p.y - q.y) < 4.0


# ------------------------------------------------------------------ the plate (systems.gd asks)
func prompt(id: String) -> String:
	var s: Dictionary = slots[id]
	if s.text == "":
		return W().prompt
	return W().options[s.text] + "  " + W().erase


func hold_s(id: String) -> float:
	return float(SG().erase_hold_s) if slots[id].text != "" else 0.0


## A short E: the chooser on a blank plate, her own handwriting on a written one.
func tap(id: String) -> bool:
	var s: Dictionary = slots[id]
	if s.text != "":
		var ol: Dictionary = W().own_look
		main.runner.now([["sys", ol.text, 3], ["yao", ol.yao]])
		return true
	choosing = id
	cur = 0
	main.player.frozen = true
	main.hud.prompt("")
	panel.visible = true
	draw()
	if not said.get("first", false) and not main.free_mode:
		said.first = true
		main.runner.run(W().first)
	return true


func draw():
	main.hud.clear(box)
	main.hud.lab(S.v2x.device_labels.sign_slot, 17, Color(0.2, 0.17, 0.13), box)
	var texts: Array = slots[choosing].texts
	for i in texts.size():
		main.hud.wrap_lab(("> " if i == cur else "   ") + W().options[texts[i]], 16, Color(0.1, 0.09, 0.08) if i == cur else Color(0.4, 0.37, 0.33), box, 420, false)
	main.hud.wrap_lab(S.v2.terminal.hint, 12, Color(0.45, 0.4, 0.35), box, 420, false)


func key(k: int) -> bool:
	if choosing == "":
		return false
	var texts: Array = slots[choosing].texts
	match k:
		KEY_Q, KEY_ESCAPE:
			close_chooser()
			return true
		KEY_W, KEY_UP:
			cur = maxi(0, cur - 1)
		KEY_S, KEY_DOWN:
			cur = mini(texts.size() - 1, cur + 1)
		KEY_E, KEY_ENTER, KEY_KP_ENTER:
			var id := choosing
			close_chooser()
			write(id, texts[cur])
			return true
	draw()
	return true


func close_chooser():
	main.interact.cool["device" + choosing] = 0.6
	choosing = ""
	panel.visible = false
	main.player.frozen = false


func write(id: String, text: String):
	var s: Dictionary = slots[id]
	if not (text in s.texts):
		return
	s.text = text
	s.kept = false
	s.label.text = W().options[text]
	main.sfx.cue("read")


func erase(id: String):
	var s: Dictionary = slots[id]
	s.text = ""
	s.kept = false
	s.label.text = ""
	for rid in stopped.keys():
		if stopped[rid] == id:
			var r = main.bots.bots.get(rid)
			if r != null:
				r.wait = 0.0
				if r.phase == "sign_stop":
					r.phase = "go"
			stopped.erase(rid)


## A written detour / closed sign stands at this terminal object (its zone or its line): the composer's `blocked`.
func blocks_at(o: Dictionary) -> bool:
	for id in slots:
		var s: Dictionary = slots[id]
		if not blocking(s):
			continue
		if s.zone == o.zone or (o.line != "" and main.terminal.line_near(o.line, s.pos, float(SG().edge_m))):
			return true
	return false


## A visitor sign makes the stretch around it count as tour route (systems.seen_registered asks).
func visitor_ok(p: Vector3) -> bool:
	for id in slots:
		var s: Dictionary = slots[id]
		if s.text == "visitor" and main.bots.hd(p, s.pos) <= float(SG().read_range_m) and absf(p.y - s.pos.y) < 2.0:
			return true
	return false


# ------------------------------------------------------------------ robots read the signs
static func seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return Vector2(p.x - a.x - ab.x * t, p.z - a.z - ab.y * t).length()


## The sign a robot is about to pass on its next leg, read from within read_range_m and in front of it, or "".
func ahead(r) -> String:
	var tgt
	if r.job != null and r.phase == "go" and r.ri < r.route.size():
		tgt = r.route[r.ri]
	elif r.job == null and r.phase == "" and r.state == "patrol" and r.path.size() > 0:
		tgt = Vector3(float(r.path[r.wp].x), r.floor_y, float(r.path[r.wp].z))
	if tgt == null:
		return ""
	var leg := Vector2(tgt.x - r.pos.x, tgt.z - r.pos.z)
	if leg.length() < 0.05:
		return ""
	for id in slots:
		var s: Dictionary = slots[id]
		if not blocking(s) or cool.get(r.rid + "|" + id, 0.0) > 0.0 or absf(s.pos.y - r.floor_y) > 1.5:
			continue
		if main.bots.hd(r.pos, s.pos) > float(SG().read_range_m):
			continue
		if seg_dist(s.pos, r.pos, tgt) > float(SG().edge_m):
			continue
		if leg.normalized().dot(Vector2(s.pos.x - r.pos.x, s.pos.z - r.pos.z).normalized()) <= 0.0:
			continue
		return id
	return ""


func obey(r, id: String):
	var s: Dictionary = slots[id]
	var now: float = main.systems.now
	cool[r.rid + "|" + id] = float(SG().obey_cool_s)
	var how := "turn"
	var boxed := false
	var lo = last_obey.get(r.rid)
	if lo != null and lo[0] != id and now - float(lo[1]) <= float(SG().boxed_in_s):
		boxed = true
	last_obey[r.rid] = [id, now]
	if r.job != null:
		# on a job: the same walk on its graph without the signed edges
		var segs: Array = main.bots.graph_of(r).segs.filter(func(sg): return not signed(sg[0], sg[1]))
		var t: Dictionary = r.job
		var path: Array = main.bots.route_segs(segs, r.pos, Vector3(float(t.at[0]), r.floor_y, float(t.at[2])))
		if path.is_empty():
			boxed = true
		else:
			r.route = path
			r.ri = 0
			how = "reroute"
	if boxed:
		how = "stop"
		stopped[r.rid] = id
		if r.job != null:
			r.phase = "sign_stop"
		else:
			r.state = "think"
			r.wait = 1e9
		main.systems.open_ticket("robot", "sign_" + id, "inspect", "blocked", int(Y.tickets.reason_priority.blocked), [s.pos.x, r.floor_y, s.pos.z],
			{"device": id})
	elif r.job == null:
		# patrolling: turn back along its own path (the edge with the sign is out of its walk)
		var p: Array = r.path.duplicate()
		p.reverse()
		r.path = p
		r.wp = (p.size() - r.wp) % p.size()
	log_obey.append({"rid": r.rid, "slot": id, "how": how, "t": now})
	if earshot(r.pos) and not said.get("robot_read", false) and not main.free_mode:
		said.robot_read = true
		main.runner.run(W().robot_read)
	if s.kept:
		return
	obeyed[r.rid] = int(obeyed.get(r.rid, 0)) + 1
	if obeyed[r.rid] >= int(SG().verify_after_detours):
		obeyed[r.rid] = 0
		var V: Dictionary = SG().verify_ticket
		main.systems.open_ticket("auto", id, V.action, "sign", int(V.priority), [s.pos.x, s.pos.y, s.pos.z], {"device": id, "zone": s.zone})
		if not main.free_mode:
			main.runner.run(W().verify_called)


## Does a nav segment pass a written detour / closed sign?
func signed(a: Vector3, b: Vector3) -> bool:
	for id in slots:
		var s: Dictionary = slots[id]
		if blocking(s) and absf(s.pos.y - a.y) < 1.5 and seg_dist(s.pos, a, b) <= float(SG().edge_m):
			return true
	return false


func tick(dt: float):
	for k in cool.keys():
		cool[k] -= dt
		if cool[k] <= 0.0:
			cool.erase(k)
	for rid in main.bots.bots:
		var r = main.bots.bots[rid]
		if stopped.has(rid):
			continue
		var id := ahead(r)
		if id != "":
			obey(r, id)
	guide_tick(dt)
	crab_tick(dt)


# ------------------------------------------------------------------ the guide verifies
## bots.travel asks for the guide on a verify_sign ticket: its walk on the care graph, or -1.
func guide_travel(t: Dictionary) -> float:
	if t.at == null:
		return -1.0
	var G: Dictionary = main.bots.graphs.care
	var tgt := Vector3(float(t.at[0]), float(t.at[1]), float(t.at[2]))
	if absf(tgt.y - g_home.y) > 1.5:
		return -1.0
	var near: Array = main.bots.nearest_on(G.segs, tgt)
	if near[1] < 0 or float(near[2]) > main.bots.reach_r(t.action):
		return -1.0
	var from: Vector3 = main.robots.guide.global_position
	var path: Array = main.bots.route_segs(G.segs, from, tgt)
	if path.is_empty():
		return -1.0
	return main.bots.length([from] + path) / float(SG().guide_speed_mps)


## systems.guide_job hands a verify_sign ticket here.
func guide_take(t: Dictionary):
	main.systems.bus.set_state(t, "enroute")
	g_queue.append(t)


func guide_walk(to: Vector3):
	var from: Vector3 = main.robots.guide.global_position
	g_route = main.bots.route_segs(main.bots.graphs.care.segs, from, to)
	g_route.append(Vector3(to.x, g_home.y, to.z))
	g_ri = 0


## One step along g_route; true when there.
func guide_step(dt: float) -> bool:
	var g: Node3D = main.robots.guide
	if g_ri >= g_route.size():
		return true
	var q: Vector3 = g_route[g_ri]
	var d := Vector2(q.x - g.position.x, q.z - g.position.z)
	var step := float(SG().guide_speed_mps) * dt
	if d.length() <= step:
		g.position = Vector3(q.x, g_home.y, q.z)
		g_ri += 1
	else:
		var u := d.normalized() * step
		g.position += Vector3(u.x, 0, u.y)
		g.rotation.y = atan2(d.x, d.y)
	return g_ri >= g_route.size()


func guide_tick(dt: float):
	var bus = main.systems.bus
	if g_job == null:
		if g_phase == "home":
			if guide_step(dt):
				g_phase = ""
				main.robots.guide.rotation.y = g_yaw0
		if g_queue.is_empty():
			return
		g_job = g_queue.pop_front()
		if g_phase == "":
			g_yaw0 = main.robots.guide.rotation.y
		var at: Array = g_job.at
		var s: Dictionary = slots.get(g_job.object, {})
		var stand := Vector3(float(at[0]), g_home.y, float(at[2]))
		if not s.is_empty():
			stand += Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1.2)
		guide_walk(stand)
		g_phase = "go"
		g_t = 0.0
	if not bus.is_open(g_job):
		g_job = null
		go_home()
		return
	match g_phase:
		"go":
			if guide_step(dt):
				bus.arrive(g_job, "guide")
				g_phase = "work"
				g_t = 0.0
				var s: Dictionary = slots.get(g_job.object, {})
				if not s.is_empty():
					var g: Node3D = main.robots.guide
					g.rotation.y = atan2(s.pos.x - g.position.x, s.pos.z - g.position.z)
		"work":
			g_t += dt
			if g_t >= bus.work_s(g_job.action):
				verdict(g_job)
				bus.close(g_job, "done", main.systems.now)
				g_job = null
				go_home()


func go_home():
	guide_walk(g_home)
	g_phase = "home"


## A ticket of hers that matches the sign: same object, a reason that fits the text, open or completed.
func matching(s: Dictionary):
	var bus = main.systems.bus
	for t in bus.tickets:
		if t.source != "player" or t.object != s.object:
			continue
		if not (bus.is_open(t) or t.state == "done" or (t.state == "merged" and bus.get_t(int(t.merged_into)) != null)):
			continue
		match s.text:
			"detour":
				if t.reason == "wet":
					return t
			"closed":
				if t.action == "inspect" and t.reason in ["routine", "reading"]:
					return t
			"visitor":
				if t.reason == "visitor":
					return t
	return null


func verdict(t: Dictionary):
	var s: Dictionary = slots.get(t.object, {})
	if s.is_empty() or s.text == "":
		verdicts.append({"slot": t.object, "kept": false, "ticket": -1, "gone": true})
		return
	var m = matching(s)
	var hear := earshot(main.robots.guide.global_position)
	if m != null:
		s.kept = true
		verdicts.append({"slot": s.id, "kept": true, "ticket": int(m.id)})
		if hear:
			var steps: Array = S.v2.escort.verify_yes.duplicate(true)
			for st in steps:
				st[st.size() - 1] = str(st[st.size() - 1]).replace("{id}", main.systems.tid(m))
			main.runner.run(steps + W().kept)
	else:
		verdicts.append({"slot": s.id, "kept": false, "ticket": -1})
		erase(s.id)
		if hear:
			main.runner.run(S.v2.escort.verify_no + W().removed)


# ------------------------------------------------------------------ R-09 v7
func build_crab():
	var C: Dictionary = L.v2.writing.crab_v7
	var R = main.robots
	crab = Node3D.new()
	crab.name = "crab_v7"
	add_child(crab)
	var shell: StandardMaterial3D = R.mat(Color(0.42, 0.42, 0.39), 0.8, 0.1)
	var body: MeshInstance3D = R.part(crab, R.sphere(0.16), shell, Vector3(0, 0.1, 0), 31.0)
	body.scale = Vector3(1.3, 0.5, 1.0)
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		var z := (float(i % 3) - 1.0) * 0.1
		R.part(crab, R.box(0.16, 0.025, 0.025), shell, Vector3(side * 0.24, 0.05, z), 30.0, Vector3(0, 0, side * 0.5))
	var eye: StandardMaterial3D = R.eye_material(R.EYE_CYAN)
	R.part(crab, R.sphere(0.018), eye, Vector3(-0.05, 0.17, 0.13), 33.0)
	R.part(crab, R.sphere(0.018), eye, Vector3(0.05, 0.17, 0.13), 33.0)
	crab_path = C.path.map(func(p): return Vector3(float(p[0]), float(p[1]), float(p[2])))
	crab_len = 0.0
	for i in crab_path.size() - 1:
		crab_len += crab_path[i].distance_to(crab_path[i + 1])
	crab.position = crab_path[0]
	crab.rotation.y = float(C.yaw)


func crab_at(s: float) -> Array:
	var left := s
	for i in crab_path.size() - 1:
		var a: Vector3 = crab_path[i]
		var b: Vector3 = crab_path[i + 1]
		var l := a.distance_to(b)
		if left <= l or i == crab_path.size() - 2:
			return [a.lerp(b, clampf(left / maxf(l, 1e-6), 0.0, 1.0)), b - a]
		left -= l
	return [crab_path[crab_path.size() - 1], Vector3.FORWARD]


func pump_plate():
	for id in slots:
		if "gate_open" in slots[id].texts:
			return slots[id]
	return null


func crab_tick(dt: float):
	var sys = main.systems
	var speed := crab_len / float(SG().v7_crab_gate_s)
	match crab_state:
		"home":
			var s = pump_plate()
			if s != null and s.text == "gate_open" and sys.gates.intake.closed:
				crab_state = "go"
				crab_s = 0.0
				crab_t0 = sys.now
				if earshot(crab.global_position):
					main.runner.run(S.v2.crabs.v7.read_sign)
		"go":
			crab_s = minf(crab_len, crab_s + speed * dt)
			if crab_s >= crab_len - 1e-4:
				crab_s = crab_len
				crab_state = "back"
				crab_trips += 1
				if sys.gates.intake.closed:
					sys.set_gate("intake", false, true)
				if earshot(crab.global_position):
					main.runner.run(S.v2.crabs.v7.done)
		"back":
			crab_s = maxf(0.0, crab_s - speed * dt)
			if crab_s <= 0.0:
				crab_state = "home"
	var at := crab_at(crab_s)
	crab.position = at[0]
	var d: Vector3 = at[1] if crab_state != "back" else -at[1]
	if Vector2(d.x, d.z).length() > 0.01 and crab_state != "home":
		crab.rotation.y = atan2(d.x, d.z)
