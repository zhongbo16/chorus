extends Node
## Lane F repair: a registered visitor found outside the visitor zones is walked back, not moved back.
## systems.return_visitor asks take(r) first (one hook line). If a care worker can reach her (she is in its area, on its
## floor, within reach_m of its graph), it leaves its round, walks the care graph to her, says its `offzone` line and
## walks back to the visitor centre (systems.json perception.registered.walk_back.to_node); she follows on a lead:
## her movement is locked to following, the camera stays free. At the end systems.return_visitor runs as before (the
## ticket, the card, the clock cost). If the walk takes longer than fallback_s (a blocked path), the old instant return
## fires. Numbers: systems.json perception.registered.walk_back.

var main
var W: Dictionary
var care = null                 # the Robot walking her
var rid := ""
var phase := ""                 # "" / approach / lead / finishing
var t := 0.0
var trail: Array = []           # points she walks along: her spot, the robot's spot when it reached her, then its walk
var her_s := 0.0                # her distance along the trail
var stall_t := 0.0
var last_p := Vector3.ZERO
var done_walks := 0             # walks that ended at the visitor centre (tests)
var fallbacks := 0              # instant returns after fallback_s (tests)
var refused := 0                # returns with no care worker able to come (instant, as before)
var finishing := false


func setup(m):
	main = m
	W = m.Y.perception.registered.walk_back


func active() -> bool:
	return phase != ""


## Called by systems.return_visitor: true when the walk takes over (or is already under way).
func take(_seer) -> bool:
	if finishing:
		return false
	if phase != "":
		return true
	var p: Vector3 = main.player.body.position
	var best = null
	var best_d := INF
	for id in main.bots.bots:
		var r = main.bots.bots[id]
		if r.kind != "care":
			continue
		if r.has_meta("area") and not (main.world_zone(p, true) in r.get_meta("area")):
			continue
		if absf(p.y - r.floor_y) > 1.5:
			continue
		var near: Array = main.bots.nearest_on(main.bots.graph_of(r).segs, p)
		if near[1] < 0 or float(near[2]) > float(W.reach_m):
			continue
		var path: Array = main.bots.route_segs(main.bots.graph_of(r).segs, r.pos, p)
		if path.is_empty():
			continue
		var d: float = main.bots.length([r.pos] + path)
		if d < best_d:
			best_d = d
			best = r
	if best == null:
		refused += 1
		return false
	care = best
	rid = care.rid
	# off its round and off the bus while it walks her: the bus does not see it, nothing else drives it
	if care.job != null:
		main.bots.release(care)
	care.job = null
	care.phase = "lead"
	care.halt = true
	care.route = main.bots.route_segs(main.bots.graph_of(care).segs, care.pos, p)
	care.ri = 0
	main.bots.bots.erase(rid)
	phase = "approach"
	t = 0.0
	stall_t = 0.0
	last_p = care.pos
	main.player.frozen = true
	main.systems.return_cool = 1e9
	return true


## The robot walks its route; false while walking, true when it has walked it. A locked door across its way stops it;
## a point it cannot get closer to for skip_s (a corner it keeps sliding around) is passed.
var pt_best := INF
var pt_t := 0.0
func walk(dt: float) -> bool:
	if care.ri >= care.route.size():
		return true
	var q: Vector3 = care.route[care.ri]
	var nxt := Vector3(q.x, care.floor_y, q.z)
	if main.systems.door_cut(care.pos, nxt):
		return false
	var last: bool = care.ri == care.route.size() - 1
	var d := Vector2(nxt.x - care.pos.x, nxt.z - care.pos.z).length()
	if d < pt_best - 0.05:
		pt_best = d
		pt_t = 0.0
	else:
		pt_t += dt
	if care.move_to(nxt, float(care.cfg.speed), dt, float(W.arrive_m) if last else 0.25) or (pt_t > float(W.skip_s) and d < float(W.arrive_m)):
		care.ri += 1
		pt_best = INF
		pt_t = 0.0
	return false


func tick(dt: float):
	if phase == "" or phase == "finishing":
		return
	t += dt
	main.player.frozen = true
	care.halt = true
	if t >= float(W.fallback_s):
		fallbacks += 1
		finish(false)
		return
	match phase:
		"approach":
			var p: Vector3 = main.player.body.position
			if walk(dt) or Vector2(p.x - care.pos.x, p.z - care.pos.z).length() < float(W.follow_m) + 0.3:
				main.bots.speak(care, "offzone", {})
				var G: Dictionary = main.bots.graph_of(care)
				var home: Vector3 = G.nodes[G.ids.find(str(W.to_node))]
				trail = [Vector3(p.x, 0, p.z), Vector3(care.pos.x, 0, care.pos.z)]
				her_s = 0.0
				care.route = main.bots.route_segs(G.segs, care.pos, home)
				if care.route.is_empty() or Vector2(care.route[care.route.size() - 1].x - home.x, care.route[care.route.size() - 1].z - home.z).length() > 0.05:
					care.route.append(home)
				care.ri = 0
				phase = "lead"
		"lead":
			var there := walk(dt)
			var c := Vector3(care.pos.x, 0, care.pos.z)
			if c.distance_to(trail[trail.size() - 1]) > 0.25:
				trail.append(c)
			follow(dt)
			var p: Vector3 = main.player.body.position
			var G: Dictionary = main.bots.graph_of(care)
			var home: Vector3 = G.nodes[G.ids.find(str(W.to_node))]
			var at_home: bool = Vector2(home.x - care.pos.x, home.z - care.pos.z).length() <= float(W.arrive_m) + 0.05
			if there and at_home and Vector2(p.x - care.pos.x, p.z - care.pos.z).length() < float(W.follow_m) + 0.6:
				done_walks += 1
				finish(true)
				return
	# progress watch (tests and the fallback both see a stall; only the clock decides)
	if care.pos.distance_to(last_p) > 0.05:
		stall_t = 0.0
		last_p = care.pos
	else:
		stall_t += dt


func trail_len() -> float:
	var s := 0.0
	for i in trail.size() - 1:
		s += (trail[i + 1] - trail[i]).length()
	return s


func trail_at(s: float) -> Vector3:
	for i in trail.size() - 1:
		var l: float = (trail[i + 1] - trail[i]).length()
		if s <= l:
			return trail[i].lerp(trail[i + 1], s / maxf(l, 1e-4))
		s -= l
	return trail[trail.size() - 1]


## She walks the robot's trail, follow_m behind it, at walking pace; walls still hold her (move_and_collide).
func follow(dt: float):
	var body: CharacterBody3D = main.player.body
	var want := maxf(her_s, trail_len() - float(W.follow_m))
	her_s = minf(want, her_s + float(W.her_speed) * dt)
	var q := trail_at(her_s)
	var p := body.position
	var step := Vector3(q.x - p.x, 0, q.z - p.z)
	if step.length() > 1.2:
		body.position = Vector3(q.x, p.y, q.z)     # held back by something: the lead pulls her through
	elif step.length() > 0.001:
		body.move_and_collide(step)


func finish(walked: bool):
	phase = "finishing"
	var r = care
	main.bots.bots[rid] = r
	r.halt = false
	r.phase = ""
	main.bots.release(r)
	main.systems.return_cool = 0.0
	main.player.frozen = false
	finishing = true
	main.systems.return_visitor(null)
	finishing = false
	phase = ""
	care = null
	if not walked:
		print("lead: fallback after %.0f s (stalled %.1f s)" % [t, stall_t])
