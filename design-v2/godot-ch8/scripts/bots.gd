extends Node3D
## 北岸 2.0, step B: the plant's robots and how they serve the ticket bus. The roster is systems.json `roster`;
## perception numbers are Chapter 0's robot types (layout.json robots.types). Movement is path-following on the
## per-class nav graphs in layout.json `nav`: quadrupeds on their painted lines, care workers on floors, cleaners on
## flat floors inside their area, carts on the service loop. Nobody enters water, ladders, hatches or crawl spaces.

const RobotsS := preload("res://scripts/robots.gd")

var main
var L: Dictionary
var S: Dictionary
var Y: Dictionary              # systems.json
var bots: Dictionary = {}      # roster id -> Robot (dogs, care, cleaners, carts)
var graphs: Dictionary = {}    # graph key -> {nodes: Array[Vector3], adj: Array, segs: Array}
var guide_info := {}
var bus_t := 0.0
var events: Array = []         # recent bus events (tests read them)
var off_graph := 0             # frames where any robot stood off its graph (tests)
var off_note := ""


func setup(m):
	main = m
	L = m.L
	S = m.S
	Y = m.Y
	var N: Dictionary = L.nav
	var gy := float(L.meta.ground_y)
	# graphs
	for lid in N.dog_lines:
		var ln: Dictionary = N.dog_lines[lid]
		var pts: Array = ln.pts.map(func(p): return Vector3(float(p[0]), gy, float(p[1])))
		var segs := []
		for i in pts.size() - 1:
			segs.append([pts[i], pts[i + 1]])
		if ln.loop:
			segs.append([pts[pts.size() - 1], pts[0]])
		graphs["line:" + lid] = {"segs": segs, "pts": pts, "loop": ln.loop}
	for cls in ["care", "cleaner"]:
		var G: Dictionary = N[cls]
		var segs := []
		for e in G.edges:
			segs.append([v3(G.nodes[int(e[0])]), v3(G.nodes[int(e[1])])])
		graphs[cls] = {"segs": segs, "ids": G.ids, "nodes": G.nodes.map(func(a): return v3(a))}
	var loop: Array = N.cart.loop.map(func(a): return v3(a))
	var cs := []
	for i in loop.size():
		cs.append([loop[i], loop[(i + 1) % loop.size()]])
	graphs["cart"] = {"segs": cs, "pts": loop, "loop": true}
	# roster
	var R: Dictionary = Y.roster
	for id in R:
		if id.begins_with("_"):
			continue
		var e: Dictionary = R[id]
		match str(e.type):
			"dog":
				var r = main.robots.dog if id == "dog_turbine" else make_robot("dog")
				setup_dog(r, id, e)
			"care":
				setup_care(make_robot("care"), id, e)
			"cleaner":
				setup_cleaner(make_robot("cleaner"), id, e)
			"delivery":
				setup_cart(make_robot("delivery"), id, e)
			"guide":
				guide_info = {"id": id, "post": main.anchor("guide_robot"), "zones": [str(e.post)]}


func v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func make_robot(type: String):
	var r = RobotsS.Robot.new()
	r.sys = main.robots
	r.type = type
	r.cfg = L.robots.types[type].duplicate()
	r.floor_y = float(L.meta.ground_y)
	return r


func who(id: String) -> String:
	return S.v2.tickets.who.get(id, id)


func add(r, id: String, kind: String, path: Array, segs: Array):
	r.rid = id
	r.kind = kind
	r.rname = who(id)
	r.segs = segs
	r.path = path
	if r.get_parent() == null:
		main.robots.add_child(r)
		main.robots.list.append(r)
	r.reset()
	bots[id] = r


func line_path(lid: String) -> Array:
	var g: Dictionary = graphs["line:" + lid]
	var out := []
	for p in g.pts:
		out.append({"x": p.x, "z": p.z})
	if not g.loop:
		for i in range(g.pts.size() - 2, 0, -1):
			out.append({"x": g.pts[i].x, "z": g.pts[i].z})
	return out


func setup_dog(r, id: String, e: Dictionary):
	var segs := []
	for lid in e.lines:
		segs.append_array(graphs["line:" + lid].segs)
	if r != main.robots.dog:
		main.robots.build_dog(r)
		r.cfg = L.robots.dog.cfg.duplicate()
	var path: Array = line_path(str(e.home_line)) if id != "dog_turbine" else r.path
	if id == "dog_turbine":
		path = r.path
	add(r, id, "dog", path, segs)
	r.set_meta("lines", e.lines)
	r.set_meta("line", str(e.home_line))


func setup_care(r, id: String, e: Dictionary):
	var h: Dictionary = main.robots.humanoid(true)
	r.add_child(h.node)
	r.eye_light.free()
	r.head.free()
	r.head = h.node
	r.eye_mat = h.eye
	r.eye_light = h.light
	r.hot.append([h.module, 37.0])
	var home: String = L.nav.homes[id]
	var G: Dictionary = graphs.care
	# patrol: the area's nodes in a loop, walked on the graph
	var stops: Array = []
	for i in G.ids.size():
		var zid: String = main.world_zone(G.nodes[i])
		if zid in e.area:
			stops.append(G.nodes[i])
	var path := []
	var start: Vector3 = G.nodes[G.ids.find(home)]
	var cur := start
	for k in [0, 3, 6, 9]:
		if stops.is_empty():
			break
		var q: Vector3 = stops[k % stops.size()]
		for p in route("care", cur, q):
			path.append({"x": p.x, "z": p.z})
		cur = q
	for p in route("care", cur, start):
		path.append({"x": p.x, "z": p.z})
	if path.is_empty():
		path = [{"x": start.x, "z": start.z}]
	add(r, id, "care", path, G.segs)
	r.set_meta("area", e.area)
	r.cfg["leash"] = 2.5


func setup_cleaner(r, id: String, e: Dictionary):
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(0.88, 0.9, 0.92)
	w.roughness = 0.4
	main.robots.part(r, main.robots.box(0.75, 0.32, 0.95), w, Vector3(0, 0.22, 0), 31)
	main.robots.part(r, main.robots.cyl(0.3, 0.3, 0.08), main.robots.mat(Color(0.1, 0.1, 0.11)), Vector3(0, 0.05, 0), 30)
	r.add_child(r.head)
	r.head.position = Vector3(0, 0.3, 0.47)
	r.eye_mat.emission_enabled = true
	r.eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	main.robots.part(r.head, main.robots.box(0.36, 0.03, 0.02), r.eye_mat, Vector3.ZERO, 32)
	r.eye_light.omni_range = 1.5
	r.head.add_child(r.eye_light)
	r.screen = main.world.label(r, "", Vector3(0, 0.4, 0), 0.0, 28, Color("ffb347"), 0.0035)
	r.screen.rotation.x = -PI / 2
	r.screen.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var G: Dictionary = graphs.cleaner
	var home: Vector3 = G.nodes[G.ids.find(L.nav.homes[id])]
	var path := [{"x": home.x, "z": home.z}]
	if str(e.get("starts", "docked")) == "active":
		path = []
		var stops := []
		for i in G.ids.size():
			if main.world_zone(G.nodes[i]) in e.area:
				stops.append(G.nodes[i])
		var cur := home
		for q in stops:
			for p in route("cleaner", cur, q):
				path.append({"x": p.x, "z": p.z})
			cur = q
		for p in route("cleaner", cur, home):
			path.append({"x": p.x, "z": p.z})
	add(r, id, "cleaner", path, G.segs)
	r.set_meta("area", e.area)
	r.cfg["leash"] = 0.6


func setup_cart(r, id: String, e: Dictionary):
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.82, 0.84, 0.86)
	main.robots.part(r, main.robots.box(1.3, 1.1, 2.4), body, Vector3(0, 0.75, 0), 30)
	main.robots.part(r, main.robots.box(1.36, 0.2, 2.46), main.robots.mat(Color(0.12, 0.12, 0.13)), Vector3(0, 0.2, 0), 30)
	r.add_child(r.head)
	r.head.position = Vector3(0, 0.85, 1.21)
	r.eye_mat.emission_enabled = true
	r.eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	main.robots.part(r.head, main.robots.box(0.9, 0.05, 0.02), r.eye_mat, Vector3.ZERO, 32)
	r.eye_light.omni_range = 1.5
	r.head.add_child(r.eye_light)
	r.screen = main.world.label(r, "", Vector3(0, 1.0, 1.22), 0.0, 30, Color("ffb347"), 0.004)
	var g: Dictionary = graphs.cart
	var pts: Array = g.pts
	var n: int = pts.size()
	var k0 := int(float(e.get("phase", 0.0)) * n) % n
	var path := []
	for i in n:
		var p: Vector3 = pts[(k0 + i) % n]
		path.append({"x": p.x, "z": p.z})
	add(r, id, "cart", path, g.segs)
	r.cfg["pause"] = 0.3
	r.cfg["leash"] = 0.6


# ------------------------------------------------------------------ graphs and routes
## Lines join where one line's end lies on another's middle: split segments there so routes can turn.
static func split_segs(segs: Array) -> Array:
	var pts := []
	for sg in segs:
		pts.append(sg[0])
		pts.append(sg[1])
	var out := []
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var cuts := []
		for p in pts:
			var q := project(p, a, b)
			if hd(p, q) < 0.05 and hd(p, a) > 0.05 and hd(p, b) > 0.05:
				cuts.append(hd(p, a))
		cuts.sort()
		var prev := a
		for c in cuts:
			var m: Vector3 = a + (b - a) * (c / hd(a, b))
			out.append([prev, m])
			prev = m
		out.append([prev, b])
	return out


func graph_of(r) -> Dictionary:
	match str(r.kind):
		"dog":
			if not r.has_meta("segs_split"):
				var segs := []
				for lid in r.get_meta("lines"):
					segs.append_array(graphs["line:" + lid].segs)
				r.set_meta("segs_split", split_segs(segs))
			return {"segs": r.get_meta("segs_split")}
		"care":
			return graphs.care
		"cleaner":
			return graphs.cleaner
	return graphs.cart


static func project(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(Vector2(ab.x, ab.z)) / maxf(Vector2(ab.x, ab.z).length_squared(), 1e-6), 0.0, 1.0)
	return a + ab * t


static func hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Nearest point on a set of segments: [point, segment index, distance].
func nearest_on(segs: Array, p: Vector3) -> Array:
	var best := [Vector3.ZERO, -1, INF]
	for i in segs.size():
		var q := project(p, segs[i][0], segs[i][1])
		var d := hd(p, q)
		if d < best[2]:
			best = [q, i, d]
	return best


## Shortest walk on a segment set from a to b (both projected onto it). Dijkstra over endpoints.
func route_segs(segs: Array, a: Vector3, b: Vector3) -> Array:
	var sa := nearest_on(segs, a)
	var sb := nearest_on(segs, b)
	if sa[1] < 0 or sb[1] < 0:
		return []
	var pts: Array = []
	var key := func(p: Vector3) -> int:
		for i in pts.size():
			if hd(pts[i], p) < 0.05:
				return i
		pts.append(p)
		return pts.size() - 1
	var adj := {}
	var link := func(i: int, j: int):
		var d := hd(pts[i], pts[j])
		if not adj.has(i):
			adj[i] = []
		if not adj.has(j):
			adj[j] = []
		adj[i].append([j, d])
		adj[j].append([i, d])
	for sg in segs:
		link.call(key.call(sg[0]), key.call(sg[1]))
	var s0: int = key.call(sa[0])
	var s1: int = key.call(sb[0])
	var A: Array = segs[sa[1]]
	var B: Array = segs[sb[1]]
	link.call(s0, key.call(A[0]))
	link.call(s0, key.call(A[1]))
	link.call(s1, key.call(B[0]))
	link.call(s1, key.call(B[1]))
	if sa[1] == sb[1]:
		link.call(s0, s1)
	var dist := {s0: 0.0}
	var prev := {}
	var todo := [s0]
	while todo.size() > 0:
		var bi := 0
		for i in todo.size():
			if dist[todo[i]] < dist[todo[bi]]:
				bi = i
		var u: int = todo.pop_at(bi)
		if u == s1:
			break
		for e in adj.get(u, []):
			var nd: float = dist[u] + e[1]
			if nd < dist.get(e[0], INF):
				dist[e[0]] = nd
				prev[e[0]] = u
				todo.append(e[0])
	if not dist.has(s1):
		return []
	var out := [pts[s1]]
	var c := s1
	while prev.has(c):
		c = prev[c]
		out.push_front(pts[c])
	return out


func route(cls: String, a: Vector3, b: Vector3) -> Array:
	return route_segs(graphs[cls].segs, a, b)


static func length(pts: Array) -> float:
	var s := 0.0
	for i in pts.size() - 1:
		s += hd(pts[i], pts[i + 1])
	return s


func reach_r(action: String) -> float:
	return 8.0 if action in ["inspect", "care_visit"] else 2.6


## Seconds for robot `rid` to reach the ticket's object, or -1.
func travel(rid: String, t: Dictionary) -> float:
	if rid == guide_info.get("id", "") and t.action == "verify_sign":
		return main.signs.guide_travel(t)     # 6B2 lane A
	if rid == guide_info.get("id", ""):
		var gp: Vector3 = guide_info.post
		var ap = t.at
		if ap == null:
			return -1.0
		var q := Vector3(float(ap[0]), float(ap[1]), float(ap[2]))
		return hd(q, gp) / 1.2 if main.world_zone(q) in guide_info.zones else -1.0
	var r = bots.get(rid)
	if r == null or t.at == null:
		return -1.0
	var tgt := Vector3(float(t.at[0]), float(t.at[1]), float(t.at[2]))
	if absf(tgt.y - r.floor_y) > 1.5:
		return -1.0
	if r.has_meta("area") and not (main.world_zone(tgt) in r.get_meta("area")):
		if not (t.action == "wait" and "wait_%s_%s" % [t.get("wait_target", ""), t.get("wait_kind", "")] in L.nav.get("wait_at", {}).get(rid, [])):     # lane G
			return -1.0
	var G := graph_of(r)
	var near := nearest_on(G.segs, tgt)
	if near[1] < 0 or float(near[2]) > reach_r(t.action):
		return -1.0
	if t.action == "wait" and (str(t.get("holder", rid)) != rid or not main.predict.watch.step_clear(near[0], tgt)):     # lane G
		return -1.0
	var path := route_segs(G.segs, r.pos, tgt)
	if path.is_empty():
		return -1.0
	return length([r.pos] + path) / (float(r.cfg.speed) * float(Y.tickets.travel_speed_mult))


# ------------------------------------------------------------------ the bus, every half second
func snapshot() -> Array:
	var out := []
	for id in bots:
		var r = bots[id]
		out.append({"id": id, "type": "dog" if r.kind == "dog" else ("delivery" if r.kind == "cart" else r.kind), "job": int(r.job.id) if r.job != null else -1,
			"job_pri": int(r.job.priority) if r.job != null else 99})
	if not guide_info.is_empty():
		var gj: Array = main.escort.guide_job() if main.escort != null else [-1, 99]     # 6B2 lane C: one ticket at a time
		out.append({"id": guide_info.id, "type": "guide", "job": gj[0], "job_pri": gj[1]})
	return out


func tick(dt: float):
	bus_t -= dt
	for id in bots:
		check_graph(bots[id])
	if bus_t > 0.0:
		return
	bus_t = 0.5
	var bus = main.systems.bus
	var now: float = main.systems.now
	var snap := snapshot()
	var ev: Array = bus.tick(now, snap, travel)
	for e in ev:
		events.append(e)
		match e.kind:
			"assign":
				if e.robot == guide_info.get("id", ""):
					main.systems.guide_job(e.ticket)
				else:
					take(bots[e.robot], e.ticket)
					if e.ticket.action == "wait" and not e.ticket.has("holder"):
						e.ticket.holder = e.robot     # lane G: called away, it comes back to its own wait
			"preempt":
				if bots.has(e.robot):
					bots[e.robot].job = null
			"unassigned", "expire":
				main.systems.on_bus_event(e)
	if events.size() > 400:
		events = events.slice(events.size() - 200)
	# a robot that was reset (a retry) no longer serves its ticket: the ticket goes back to the queue
	for t in bus.live():
		for rid in t.assignee.duplicate():
			if bots.has(rid) and bots[rid].job != t:
				t.assignee.erase(rid)
				t.arrived.erase(rid)
				if t.assignee.is_empty():
					t.state = "queued"
	# tickets closed by the system: let their robots go
	for id in bots:
		var r = bots[id]
		if r.job != null and not bus.is_open(r.job) and r.phase != "hold":
			release(r)


func take(r, t: Dictionary):
	r.job = t
	r.phase = "go"
	r.phase_t = 0.0
	r.busy_said = false
	var tgt := Vector3(float(t.at[0]), r.floor_y, float(t.at[2]))
	var path := route_segs(graph_of(r).segs, r.pos, tgt)
	r.route = path
	r.ri = 0
	r.state = "patrol"
	r.det = minf(r.det, 0.3)
	main.systems.bus.set_state(t, "enroute")
	speak(r, "accept", {"id": main.systems.tid(t), "action": main.systems.action_name(t.action), "object": main.systems.object_name(t)})


func release(r):
	r.job = null
	r.phase = "home"
	r.route = []
	# back to the nearest point of its patrol
	var best := 0
	var bd := INF
	for i in r.path.size():
		var d := hd(Vector3(r.path[i].x, 0, r.path[i].z), r.pos)
		if d < bd:
			bd = d
			best = i
	r.wp = best
	r.state = "patrol"
	r.route = route_segs(graph_of(r).segs, r.pos, Vector3(r.path[best].x, r.floor_y, r.path[best].z))
	r.ri = 0


## One frame of a robot serving its ticket (called from Robot.tick while it is not chasing).
func job_step(r, dt: float):
	if r.job == null:
		# walking home along the graph after a job
		if r.ri < r.route.size():
			var q: Vector3 = r.route[r.ri]
			var nxt := Vector3(q.x, r.floor_y, q.z)
			if main.systems.door_cut(r.pos, nxt):
				r.halt = true
				return
			r.halt = false
			if r.move_to(nxt, float(r.cfg.speed), dt, 0.25):
				r.ri += 1
		else:
			r.phase = ""
		return
	var t: Dictionary = r.job
	var bus = main.systems.bus
	if not bus.is_open(t) and r.phase != "hold":
		release(r)
		return
	match r.phase:
		"go":
			if r.ri < r.route.size():
				var q: Vector3 = r.route[r.ri]
				var nxt := Vector3(q.x, r.floor_y, q.z)
				if main.systems.door_cut(r.pos, nxt):
					if not r.halt:
						r.halt = true
						main.systems.line_cut(r)
					return
				r.halt = false
				if r.move_to(nxt, float(r.cfg.speed) * float(Y.tickets.travel_speed_mult), dt, 0.25):
					r.ri += 1
				return
			bus.arrive(t, r.rid)
			r.phase = "work"
			r.phase_t = 0.0
			speak(r, "arrive", {})
			if t.at != null:
				r.turn_to(atan2(float(t.at[0]) - r.pos.x, float(t.at[2]) - r.pos.z), 1.0, 10.0)
			if main.systems.view_blocked(r, t):
				bus.set_state(t, "blocked")
				r.phase = "blocked"
				speak(r, "blocked", {})
				main.systems.on_blocked(t, r)
		"blocked":
			r.phase_t += dt
			if not main.systems.view_blocked(r, t):
				r.phase = "work"
				r.phase_t = 0.0
				bus.set_state(t, "working")
		"work":
			if t.action == "wait":
				main.predict.wait_step(r, t, dt)     # lane E: a waiting robot stays
				return
			r.phase_t += dt
			if t.action == "care_visit":
				r.yaw += dt * 1.2 * sin(r.phase_t * 0.9 + 1.0)
				if r.seeing and not main.flags.get("ch8_registered", false):
					speak(r, "visit", {})
					bus.close(t, "done", main.systems.now)
					release(r)
					r.det = 1.0
					r.on_full(main)
					return
			if r.phase_t >= bus.work_s(t.action):
				main.systems.on_work_done(t, r)
				if t.hold_s > 0.0:
					r.phase = "hold"
					r.phase_t = 0.0
				elif not bus.is_open(t):
					release(r)
		"hold":
			r.phase_t += dt
			if r.phase_t >= float(t.hold_s):
				release(r)


func speak(r, key: String, vars: Dictionary):
	var set: String = "care" if r.kind == "care" else ("dog" if r.kind == "dog" else "")
	if set == "" or not S.v2.robots[set].has(key):
		return
	var p: Vector3 = main.player.body.position
	if hd(p, r.pos) > float(Y.robots_speech.earshot_m) or absf(p.y - r.floor_y) > 4.0:
		return
	var txt: String = S.v2.robots[set][key]
	for k in vars:
		txt = txt.replace("{" + k + "}", str(vars[k]))
	main.runner.line("npc", r.rname, txt, "robot")


func screen_text(r) -> String:
	var key := "cleaner_screen" if r.kind == "cleaner" else "cart_screen"
	var SC: Dictionary = S.v2.robots[key]
	if r.kind == "cart":
		if r.halt:
			return SC.blocked
		return SC.move
	if r.job != null:
		var tid: String = main.systems.tid(r.job)
		return (SC.work if r.phase in ["work", "hold", "blocked"] else SC.move).replace("{id}", tid)
	return SC.idle


## Test 11: every robot on its nav graph (dogs within their leash while chasing), never in water.
func check_graph(r):
	var G := graph_of(r)
	var near := nearest_on(G.segs, r.pos)
	var tol: float = float(r.cfg.get("leash", 0.6)) + 0.5
	if float(near[2]) > tol or main.plant.water_at(Vector3(r.pos.x, r.floor_y + 0.05, r.pos.z)) != null:
		off_graph += 1
		off_note = "%s at %s (%.2f m off)" % [r.rid, str(r.pos), float(near[2])]


## Send a dog to another of its lines (patrol_line).
func set_line(r, lid: String):
	r.set_meta("line", lid)
	r.path = line_path(lid)
	var best := 0
	var bd := INF
	for i in r.path.size():
		var d := hd(Vector3(r.path[i].x, 0, r.path[i].z), r.pos)
		if d < bd:
			bd = d
			best = i
	r.wp = best
