extends RefCounted
## 北岸 2.0, lane G: a waiting robot is visible to her before she walks into it. While a robot stands on a `wait`
## ticket, its compute module runs at systems.json predict.wait_module_c in the mid and wide thermal spans (its usual
## temperature in the narrow span). The module's base temperature is changed (robots.gd applies it every frame), so
## nothing else overwrites it. The first time she sees one with thermal on in the mid or wide span - in view, within
## sight_m, nothing solid between her eye and the module except see-through gratings and open doorways - the
## v2.slips.thermal_wait line plays (once). Coming near one still unlocks the codex entry, as before.

var PR                      # the predictor (scripts/predict.gd)
var main
var base := {}              # rid -> the module's usual temperature while it waits
var see_through: Array = [] # AABBs of the see-through gratings (layout.json entities with mat grating_see)
var seen_log: Array = []    # tests: [{rid, at, span}]
const SIGHT_M := 60.0


func setup(pr):
	PR = pr
	main = pr.main
	for e in main.L.entities:
		if str(e.get("mat", "")) != "grating_see":
			continue
		var items: Array = []
		if e.type == "box":
			items.append(e.pos + e.size)
		elif e.type == "boxes":
			items = e.items
		for it in items:
			var s := Vector3(float(it[3]), float(it[4]), float(it[5]))
			see_through.append(AABB(Vector3(float(it[0]), float(it[1]), float(it[2])) - s * 0.5, s).grow(0.05))


## The robots standing at their wait points now: rid -> robot.
func waiting() -> Dictionary:
	var out := {}
	for tg in PR.waits:
		var t: Dictionary = PR.waits[tg].t
		for rid in t.assignee:
			if not main.bots.bots.has(rid):
				continue
			var r = main.bots.bots[rid]
			t.last_rid = rid
			if r.phase == "work" and r.job == t:
				out[rid] = r
	return out


func tick(_dt: float):
	var th = main.thermal
	var keep := waiting()
	var hot_c: bool = th.span().id != "narrow"
	for rid in keep:
		var r = keep[rid]
		if r.hot.is_empty():
			continue
		if not base.has(rid):
			base[rid] = float(r.hot[0][1])
		r.hot[0][1] = float(PR.P.wait_module_c) if hot_c else float(base[rid])
	for rid in base.keys():
		if not keep.has(rid):
			if main.bots.bots.has(rid) and main.bots.bots[rid].hot.size() > 0:
				main.bots.bots[rid].hot[0][1] = float(base[rid])
			base.erase(rid)
	if main.free_mode:
		return
	var p: Vector3 = main.player.body.position
	for rid in keep:
		var r = keep[rid]
		if not PR.said.has("wait_seen") and Vector2(p.x - r.pos.x, p.z - r.pos.z).length() < 14.0 and absf(p.y - r.floor_y) < 3.0:
			PR.said["wait_seen"] = true
			main.codex_unlock("v2_wait")
		if not PR.said.has("wait_seen_thermal") and th.on and hot_c and r.hot.size() > 0 and sees(r.hot[0][0].global_position):
			PR.said["wait_seen_thermal"] = true
			seen_log.append({"rid": rid, "at": r.pos, "span": th.span().id})
			main.codex_unlock("v2_wait")
			main.runner.now([["sys", PR.SL.thermal_wait, 5]])


## Her eye sees the point: in the camera's view, within SIGHT_M, and the first solid thing on the line is not in the
## way (gratings one can see through are passed; an open door has no collider).
func sees(q: Vector3) -> bool:
	var cam: Camera3D = main.player.camera
	var from := cam.global_position
	if from.distance_to(q) > SIGHT_M or not cam.is_position_in_frustum(q):
		return false
	var space: PhysicsDirectSpaceState3D = main.player.body.get_world_3d().direct_space_state
	var ex: Array[RID] = [main.player.body.get_rid()]
	for i in 12:
		var rq := PhysicsRayQueryParameters3D.create(from, q)
		rq.exclude = ex
		var hit := space.intersect_ray(rq)
		if hit.is_empty() or (hit.position as Vector3).distance_to(q) < 0.3:
			return true
		if not grating_at(hit.position):
			return false
		ex.append(hit.rid)
	return false


func grating_at(p: Vector3) -> bool:
	for b in see_through:
		if b.has_point(p):
			return true
	return false


## bots.travel for `wait`: the robot leaves its graph at `a` and walks straight to `b`; nothing solid may stand on that
## step (a quadruped's line can run within reach of a wait point on the other side of a wall).
func step_clear(a: Vector3, b: Vector3, r := 0.3) -> bool:
	for c in main.robots.blockers:
		var box: AABB = c
		var x0 := box.position.x - r
		var x1 := box.end.x + r
		var z0 := box.position.z - r
		var z1 := box.end.z + r
		var t0 := 0.0
		var t1 := 1.0
		var hit := true
		for ax in [[a.x, b.x - a.x, x0, x1], [a.z, b.z - a.z, z0, z1]]:
			if absf(ax[1]) < 1e-9:
				if ax[0] < ax[2] or ax[0] > ax[3]:
					hit = false
				continue
			var u0: float = (ax[2] - ax[0]) / ax[1]
			var u1: float = (ax[3] - ax[0]) / ax[1]
			t0 = maxf(t0, minf(u0, u1))
			t1 = minf(t1, maxf(u0, u1))
		if hit and t0 <= t1:
			return false
	return true
