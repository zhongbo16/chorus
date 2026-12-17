extends Node
## 北岸 2.0, step C, lane E: the plant predictor wired into the game. The model is scripts/plant_core.gd and the
## words are built by scripts/plant_text.gd (both used as they are). This file:
##  - starts a session at landing from the crossing's record and keeps it across checkpoint retries;
##  - commits a prediction for every target she has not entered yet, at landing and each time she enters one;
##    the context (dist, lit, prepared, open) comes from the level (layout.json v2.predict) and the systems;
##  - resolves a target the first time she enters it in an attempt, with the kind of the edge she used;
##  - opens `wait` tickets (systems.json predict, tickets.actions.wait) for confident predictions: an ordinary robot
##    on an ordinary ticket waits at the route's wait_at anchor; a changed route stands the old ticket down;
##  - prints slips (预演页) at the zone-entrance printers; E tears one off into the notebook;
##  - the exit: the plant core's exit prediction, the door bonus for the reef core's commit, a second care worker
##    outside the loft door or behind the pit's tunnel door, and leaving by those two ways that are not doors;
##  - the interlude's plant staff, the room screen's added rows and the plant log in the result file.
## Every word is in story.json (v2.slips, v2.exit_more, v2.tickets_add, v2.robots_c, v2.interlude_add,
## v2.schedule_add, v2.codex_add_c); every number in systems.json `predict`; every position in layout.json.

const CoreS := preload("res://scripts/plant_core.gd")
const TextS := preload("res://scripts/plant_text.gd")

var main
var S: Dictionary
var L: Dictionary
var Y: Dictionary
var P: Dictionary              # systems.json predict
var D: Dictionary              # layout.json v2.predict
var SL: Dictionary             # story v2.slips
var core
var text
var PS = null                  # the session (plant_core)
var started := false
var entered := {}              # target -> kind ("skip" when she was put inside without walking in)
var tzone := {}                # target -> zone
var waits := {}                # target -> {t (ticket), kind, conf}
var slips: Array = []          # printed slips {serial, target, at, f, b, registered, ticket, rid}
var latest := {}               # target -> index into slips
var taken := {}                # serial -> true
var torn: Array = []           # torn slips' lines, oldest first
var serial := 0
var prep_log: Array = []       # {t, object, iface}
var log_seen := 0
var bus_seen := 0
var seen_pos = null            # where a robot or a camera last saw her
var seen_t := -1e9
var sync_pos = null            # a registered visitor's synced position
var sync_t := -1e9
var cur_zone := ""
var last_zone := ""
var last_p := Vector3.ZERO
var prev_state := ""
var said := {}
var portals: Array = []        # {p: Vector3, zones: [a, b]}
var paper: Dictionary = {}     # printer id -> {node, label}
var watch = preload("res://scripts/wait_watch.gd").new()     # lane G: waiting robots seen in thermal
var exit_started := false
var exit_done := false
var exit_bot := {}             # kind -> {node, module, eye, light}
var exit_waiting := ""         # over / under / ""
var door_bonus_on := false
var door_bonus_pending := false
var leave_log: Array = []      # tests: [{kind, waited, steps}]


func setup(m):
	main = m
	S = m.S
	L = m.L
	Y = m.Y
	P = Y.predict
	D = L.v2.predict
	SL = S.v2.slips
	core = CoreS.new()
	text = TextS.new()
	watch.setup(self)
	for tg in L.graph.targets:
		tzone[tg] = str(L.graph.targets[tg])
	# step C's ticket words, attached at run time (no existing key is edited)
	var TA: Dictionary = S.v2.tickets_add
	for k in TA.action:
		S.v2.tickets.action[k] = TA.action[k]
	for k in TA.state:
		S.v2.tickets.state[k] = TA.state[k]
	for set in S.v2.robots_c:
		for k in S.v2.robots_c[set]:
			S.v2.robots[set][k] = S.v2.robots_c[set][k]
	# the two looks of the ways out that are not doors
	for id in S.v2.exit_more.looks:
		var l: Dictionary = S.v2.exit_more.looks[id].duplicate()
		l.id = id
		S.v2.looks.append(l)
	# the portal graph: every graph edge is a point between two zones; the exit doors lead out of the hall
	for e in L.graph.edges:
		portals.append({"p": v3(e.pos), "zones": [str(e.from), str(e.to)]})
	for side in ["L", "R"]:
		portals.append({"p": v3(L.exits[side].door), "zones": ["hall", "out_" + side]})
	# a slip hanging out of each printer that prints
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.93, 0.92, 0.86)
	pm.emission_enabled = true
	pm.emission = Color(0.55, 0.54, 0.5)
	pm.emission_energy_multiplier = 0.35
	for d in L.devices:
		if not D.printers.has(d.id):
			continue
		var yaw := float(d.get("yaw", 0.0))
		var base: Vector3 = main.anchor("dev_" + d.id)
		var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		var n := Node3D.new()
		n.position = base + fwd * 0.22 + Vector3(0, -0.12, 0)
		n.rotation.y = yaw
		n.visible = false
		main.world.zone_node(str(d.zone)).add_child(n)
		main.world.mesh(n, main.world.box_mesh(Vector3(0.26, 0.36, 0.004)), pm, Vector3(0, -0.18, 0), 24.0)
		var lb: Label3D = main.world.label(n, "", Vector3(0, -0.04, 0.004), 0.0, 20, Color(0.08, 0.08, 0.09), 0.0012)
		lb.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.width = 200
		lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		lb.outline_size = 0
		paper[d.id] = {"node": n, "label": lb, "serial": -1}
	# the second care worker of the exit (outside the loft door / behind the pit's tunnel door), hidden until needed
	for kind in ["over", "under"]:
		var h: Dictionary = main.robots.humanoid(false)
		var at: Vector3 = main.anchor(str(D.exit["wait_" + kind]))
		h.node.position = at
		h.node.visible = false
		main.robots.add_child(h.node)
		exit_bot[kind] = h


static func v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func now() -> float:
	return main.systems.now


func minute() -> int:
	return int(main.clock_minutes())


func C():
	return main.reef.C


# ------------------------------------------------------------------ session
## The crossing's record: forks with a shorter side and how often she took it; the same for the darker side.
func reef_summary() -> Dictionary:
	var out := {"short": {"n": 0, "k": 0}, "dark": {"n": 0, "k": 0}}
	var sess: Dictionary = main.reef.sess
	var forks := int(C().P["FORKS"])
	for mv in sess.moves:
		var f := int(mv.fork)
		if f < 0 or f >= forks:
			continue
		var sh = C().shorter(f)
		if sh != null:
			out.short.n += 1
			if mv.side == sh:
				out.short.k += 1
		var dk = C().darker(f)
		if dk != null:
			out.dark.n += 1
			if mv.side == dk:
				out.dark.k += 1
	return out


func start():
	started = true
	PS = core.new_session(reef_summary())
	cur_zone = main.world.zone
	last_zone = cur_zone
	last_p = main.player.body.position
	log_seen = main.ticket_log.size()
	bus_seen = main.systems.bus.tickets.size()
	for tg in tzone:
		if cur_zone == tzone[tg]:
			entered[tg] = "skip"
	recommit()


# ------------------------------------------------------------------ per frame
func tick(dt: float):
	var st: String = main.game.state
	if not started:
		if st == "play" and (main.reef.landed or main.free_mode):
			start()
		prev_state = st
		return
	if prev_state == "fail" and st == "play" and main.reef.landed:
		on_retry()
	prev_state = st
	watch_prep()
	watch_seen()
	if main.flags.get("ch8_registered", false):
		var replay: bool = main.imitate != null and main.imitate.replaying()
		if replay or now() - sync_t >= 12.0:
			sync_t = now()
			sync_pos = main.systems.sys_pos()
	# zone steps
	var p: Vector3 = main.player.body.position
	var jumped := p.distance_to(last_p) > 6.0
	last_p = p
	var z: String = main.world.zone
	if jumped:
		last_zone = ""
	if z != cur_zone:
		var from := last_zone
		cur_zone = z
		if z != "":
			on_zone(z, from)
			last_zone = z
	elif z != "":
		last_zone = z
	waits_tick(dt)
	exit_tick()
	if door_bonus_pending and main.reef.sess.get("exit") != null and main.phase != "exit" and main.phase != "end":
		apply_door_bonus()
	if Engine.get_physics_frames() % 20 == 0:
		refresh_paper()


func on_retry():
	# a new attempt from the checkpoint: the session remembers the earlier attempt; the targets are walked again
	entered.clear()
	for tg in waits.keys():
		stand_down(tg, false)
	last_zone = ""
	cur_zone = main.world.zone
	for tg in tzone:
		if cur_zone == tzone[tg]:
			entered[tg] = "skip"
	recommit()


func watch_prep():
	while log_seen < main.ticket_log.size():
		var e: Dictionary = main.ticket_log[log_seen]
		log_seen += 1
		prep_log.append({"t": float(e.get("t", 0.0)), "object": str(e.get("object", "")), "iface": bool(main.game.iface)})


## systems.device_act: she operated a device.
func on_device(id: String):
	if started:
		prep_log.append({"t": now(), "object": id, "iface": bool(main.game.iface)})


func watch_seen():
	for r in main.robots.list:
		if r.seeing:
			seen_pos = main.player.body.position
			seen_t = now()
			break
	var tk: Array = main.systems.bus.tickets
	while bus_seen < tk.size():
		var t: Dictionary = tk[bus_seen]
		bus_seen += 1
		if t.about == "player" and t.action != "wait" and t.at != null:
			seen_pos = v3(t.at)
			seen_t = float(t.created)


## Where the system believes she is (or null).
func believed_pos():
	if main.flags.get("ch8_registered", false):
		return sync_pos if sync_pos != null else main.systems.sys_pos()
	if seen_pos != null and now() - seen_t <= float(P.position_fresh_s):
		return seen_pos
	return null


# ------------------------------------------------------------------ context
func route(target: String, kind: String) -> Dictionary:
	return D.routes[target][kind]


func ctx_for(target: String) -> Dictionary:
	var pos = believed_pos()
	var dist = null
	if pos != null:
		var z0: String = main.world_zone(pos, true)
		if z0 != "":
			dist = {}
			for k in core.KINDS:
				dist[k] = route_dist(pos, z0, target, k)
	var lit := {}
	var open := {}
	for k in core.KINDS:
		lit[k] = route_lit(route(target, k))
		open[k] = route_open(route(target, k))
	return {"target": target, "at": minute(), "dist": dist, "lit": lit, "prepared": prepared_kinds(target), "open": open}


## Path length on the zone graph from pos (in zone z0) to the route's entrance, never through the target itself.
func route_dist(pos: Vector3, z0: String, target: String, kind: String):
	var R := route(target, kind)
	var tz: String = tzone.get(target, "")
	var goals := []
	for e in R.entrance:
		var q := v3(e)
		for i in portals.size():
			if portals[i].p.distance_to(q) < 0.05:
				goals.append(i)
	if goals.is_empty():
		return null
	var n := portals.size()
	var dist := []
	dist.resize(n)
	dist.fill(INF)
	for i in n:
		if z0 in portals[i].zones:
			dist[i] = pos.distance_to(portals[i].p)
	var done := []
	done.resize(n)
	done.fill(false)
	while true:
		var u := -1
		for i in n:
			if not done[i] and dist[i] < INF and (u < 0 or dist[i] < dist[u]):
				u = i
		if u < 0:
			break
		done[u] = true
		if u in goals:
			continue
		for v in n:
			if done[v]:
				continue
			var share := ""
			for zz in portals[u].zones:
				if zz in portals[v].zones and zz != tz:
					share = zz
			if share == "":
				continue
			var d: float = dist[u] + portals[u].p.distance_to(portals[v].p)
			if d < dist[v]:
				dist[v] = d
	var best := INF
	for g in goals:
		best = minf(best, dist[g])
	if best == INF:
		return null
	return snappedf(best, 0.1)


func route_lit(R: Dictionary) -> bool:
	var sy = main.systems
	for q in R.portals:
		var p := v3(q)
		for a in L.v2.lit_areas:
			if not sy.sections.has(a.section) or not sy.sections[a.section].on:
				continue
			if p.x >= a.min[0] - 1.0 and p.x <= a.max[0] + 1.0 and p.y >= a.min[1] - 1.0 and p.y <= a.max[1] + 1.0 and p.z >= a.min[2] - 1.0 and p.z <= a.max[2] + 1.0:
				return true
	return false


func route_open(R: Dictionary) -> bool:
	var sy = main.systems
	for id in R.doors:
		for Dd in sy.doors:
			if Dd.d.id == id and not Dd.shape.disabled:
				return false
	for alts in R.gates:
		var any := false
		for id in alts:
			if main.plant.openers.has(id) and not main.plant.openers[id].locked:
				any = true
		if not any:
			return false
	return true


## Routes she prepared through the interface within prepared_window_s: a terminal ticket for an object on it, or a
## device on it operated with the interface on.
func prepared_kinds(target: String) -> Array:
	var out := []
	for k in core.KINDS:
		var objs: Array = route(target, k).objects
		for e in prep_log:
			if e.iface and now() - float(e.t) <= float(P.prepared_window_s) and e.object in objs:
				out.append(k)
				break
	return out


# ------------------------------------------------------------------ commit / resolve
func pending_targets() -> Array:
	var out := []
	for tg in core.TARGETS:
		if not entered.has(tg):
			out.append(tg)
	return out


func recommit():
	if PS == null:
		return
	for tg in pending_targets():
		var f: Dictionary = core.commit(PS, ctx_for(tg))
		print_slip(tg, f)
	sync_waits()
	var fx = PS.pending.get("exit")
	var want: bool = fx != null and fx.pick == "door" and bool(fx.robot) and not main.free_mode
	if want != door_bonus_on:
		door_bonus_pending = true
	main.update_schedule()


func on_zone(z: String, from: String):
	for tg in tzone:
		if z != tzone[tg] or entered.has(tg):
			continue
		var kind = entry_kind(tg, from, z)
		if kind == null:
			entered[tg] = "skip"
			PS.pending.erase(tg)
			if waits.has(tg):
				close_wait(tg)
			continue
		resolve(tg, kind)
	if main.phase == "exit" and not exit_done and not main.free_mode:
		for k in ["over", "under"]:
			if from == str(D.exit[k].from) and z == str(D.exit[k].to):
				leave(k)


func entry_kind(target: String, from: String, to: String):
	if from == "":
		return null
	for e in D.entries:
		if e.target == target and e.from == from and e.to == to:
			return str(e.kind)
	return null


func resolve(target: String, kind: String):
	entered[target] = kind
	var f = PS.pending.get(target)
	var res = core.resolve(PS, target, kind, minute())
	main.set_flag("ch8_entry_" + target, kind)
	if waits.has(target):
		close_wait(target)
	if res != null and f != null and not main.free_mode:
		if res.waited:
			first("walked_in", SL.first_walked_in)
		elif bool(f.robot) and f.pick != kind:
			first("miss", SL.first_miss)
	recommit()


# ------------------------------------------------------------------ waiting robots
func sync_waits():
	if main.free_mode or PS == null:
		return
	var cands := []
	for tg in PS.pending:
		if tg == "exit":
			continue
		var f: Dictionary = PS.pending[tg]
		if bool(f.robot) and f.pick != null:
			cands.append([float(f.conf), tg, str(f.pick)])
	cands.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and core.TARGETS.find(a[1]) < core.TARGETS.find(b[1])))
	cands = cands.slice(0, int(P.max_waits))
	var want := {}
	for c in cands:
		want[c[1]] = c
	for tg in waits.keys():
		if not want.has(tg) or want[tg][2] != waits[tg].kind:
			stand_down(tg, true)
	for tg in want:
		if waits.has(tg):
			waits[tg].conf = want[tg][0]
			continue
		var kind: String = want[tg][2]
		var at: Array = main.systems.pos_of(str(route(tg, kind).wait_at))
		var W: Dictionary = P.wait_ticket
		var t: Dictionary = main.systems.open_ticket("auto", "wait_" + tg, str(W.action), "visitor", int(W.priority), at, {"no_merge": true})
		t.wait_target = tg
		t.wait_kind = kind
		waits[tg] = {"t": t, "kind": kind, "conf": want[tg][0]}


func stand_down(tg: String, speak: bool):
	var w: Dictionary = waits[tg]
	var t: Dictionary = w.t
	waits.erase(tg)
	if not main.systems.bus.is_open(t):
		return
	if speak:
		for rid in t.assignee:
			if main.bots.bots.has(rid):
				main.bots.speak(main.bots.bots[rid], "stood_down", {})
	t.state = "stood_down"
	t.result = "stood_down"
	t.closed = now()


## She entered the target: the wait is over.
func close_wait(tg: String):
	var t: Dictionary = waits[tg].t
	waits.erase(tg)
	for rid in t.assignee:     # where its robot stood when she came in (tests, the codex's thermal line)
		if main.bots.bots.has(rid):
			var r = main.bots.bots[rid]
			t.closed_dist = Vector2(r.pos.x - float(t.at[0]), r.pos.z - float(t.at[2])).length()
			t.closed_phase = r.phase
	if main.systems.bus.is_open(t):
		main.systems.bus.close(t, "done", now())


## bots.job_step, phase work, action wait: stand at the wait point facing the entrance it waits for.
func wait_step(r, t: Dictionary, dt: float):
	var at := Vector3(float(t.at[0]), r.floor_y, float(t.at[2]))
	if Vector2(r.pos.x - at.x, r.pos.z - at.z).length() > 0.9:
		r.move_to(at, float(r.cfg.speed), dt, 0.3)
		return
	var ent: Array = route(str(t.wait_target), str(t.wait_kind)).entrance[0]
	r.turn_to(atan2(float(ent[0]) - r.pos.x, float(ent[2]) - r.pos.z), dt, 2.0)
	if not t.get("greeted", false):
		t.greeted = true
		main.bots.speak(r, "wait_accept", {"id": main.systems.tid(t)})
	r.phase_t += dt


## The waiting robot's compute module in the mid and wide thermal spans; the codex entry when she comes near one;
## the thermal line the first time she sees one (lane G: scripts/wait_watch.gd).
func waits_tick(dt: float):
	watch.tick(dt)


# ------------------------------------------------------------------ slips
func print_slip(tg: String, f: Dictionary):
	serial += 1
	var s := {"serial": serial, "target": tg, "at": int(f.at) if f.at != null else minute(), "f": f.duplicate(true), "b": core.basis(PS, f),
		"registered": bool(main.flags.get("ch8_registered", false))}
	slips.append(s)
	latest[tg] = slips.size() - 1


func wait_of(s: Dictionary):
	var w = waits.get(s.target)
	if w != null and w.kind == s.f.pick:
		return w.t
	return null


func slip_lines(s: Dictionary) -> Array:
	var info := {"time": C().hm(int(s.at)), "registered": s.registered, "robot": "", "ticket": "", "unit_free": true}
	if bool(s.f.robot):
		if main.free_mode:
			info.unit_free = false
		elif s.target == "exit":
			info.robot = str(S.exit.caught[0][1])
			info.ticket = str(S.v2.tickets.who.none)
		else:
			var t = s.get("ticket_ref")
			if t == null:
				t = wait_of(s)
				if t != null:
					s.ticket_ref = t
			if t == null or t.state == "unassigned":
				info.unit_free = false
			else:
				var rid: String = t.assignee[0] if t.assignee.size() > 0 else str(t.get("last_rid", ""))
				info.robot = main.bots.who(rid) if rid != "" else ""
				info.ticket = main.systems.tid(t)
				if rid == "":
					info.unit_free = false
	return text.slip_lines(SL, s.f, s.b, info)


## The printed slip a printer holds now (its first target she has not entered), or null.
func printer_slip(id: String):
	if not started or not D.printers.has(id):
		return null
	for tg in D.printers[id]:
		if entered.has(tg):
			continue
		if not latest.has(tg):
			return null
		var s: Dictionary = slips[latest[tg]]
		return null if taken.has(s.serial) else s
	return null


func printer_prompt(id: String) -> String:
	return str(SL.prompt) if printer_slip(id) != null else ""


## systems.device_tap: E at a printer. Returns true when handled here.
func printer_tap(id: String) -> bool:
	if id == str(D.v7_printer):
		var V: Dictionary = SL.v7_printer
		main.runner.now([["sys", V.text, 5], ["pause", 0.8], ["yao", V.yao]])
		return true
	var s = printer_slip(id)
	if s == null:
		return false
	var lines := slip_lines(s)
	taken[s.serial] = true
	torn.append(lines)
	main.hud.screen(str(SL.label), lines)
	main.interact.screen_on = "printer"
	main.sfx.cue("read")
	if not main.free_mode:
		main.set_flag("ch8_slips_taken", int(main.flags.get("ch8_slips_taken", 0)) + 1)
		main.codex_unlock("v2_slips")
		first("first", SL.first)
		var f: Dictionary = s.f
		if f.pick != null and not bool(f.robot):
			first("low", SL.first_low)
		if bool(f.robot) and lines.size() > 2 and lines[2] != str(SL.no_unit):
			first("arranged", SL.first_arranged)
		if f.top == "clear":
			first("clear", SL.first_clear)
			main.codex_unlock("v2_clear")
	refresh_paper()
	return true


func refresh_paper():
	for id in paper:
		var P2: Dictionary = paper[id]
		var s = printer_slip(id)
		P2.node.visible = s != null
		if s != null and int(P2.serial) != int(s.serial):
			P2.serial = s.serial
			P2.label.text = "\n".join(slip_lines(s))


func notebook_blocks() -> Array:
	if torn.is_empty():
		return []
	var out := [[str(SL.collected).replace("{n}", str(torn.size())), Color(0.35, 0.22, 0.12)]]
	for lines in torn.slice(maxi(0, torn.size() - 4)):
		out.append(["\n".join(lines), Color(0.25, 0.25, 0.28)])
	return out


func first(key: String, steps: Array):
	if said.get(key, false) or main.free_mode:
		return
	said[key] = true
	main.runner.run(steps)


# ------------------------------------------------------------------ the HUD's predictability
func rate_text() -> String:
	var r1: Dictionary = C().match_rate(main.reef.sess.log)
	var n := int(r1.n)
	var k := int(r1.k)
	if PS != null:
		var r2: Dictionary = core.match_rate(PS.log)
		n += int(r2.n)
		k += int(r2.k)
	return C().rate_text({"n": n, "k": k})


# ------------------------------------------------------------------ the exit
## The ladder behind the screen and the podium hatch stay open in the exit phase (plant.gd asks).
func exit_way_open(id: String) -> bool:
	return id in D.exit_ways


func apply_door_bonus():
	door_bonus_pending = false
	var fx = PS.pending.get("exit")
	var want: bool = fx != null and fx.pick == "door" and bool(fx.robot) and not main.free_mode
	var bonus := 0.10 if main.flags.get("ch8_registered", false) else 0.0
	if want:
		bonus += float(P.exit_door_bonus)
	C().commit_exit(main.reef.sess, minute(), bonus)
	door_bonus_on = want
	main.update_schedule()


func exit_tick():
	if main.phase != "exit" or main.free_mode or PS == null:
		return
	if not exit_started:
		exit_started = true
		var fx = PS.pending.get("exit")
		exit_waiting = ""
		if fx != null and bool(fx.robot) and fx.pick in ["over", "under"]:
			exit_waiting = str(fx.pick)
		for kind in exit_bot:
			var h: Dictionary = exit_bot[kind]
			h.node.visible = kind == exit_waiting
			var face: Vector3 = v3(D.routes.exit[kind].entrance[0])
			h.node.rotation.y = atan2(face.x - h.node.position.x, face.z - h.node.position.z)
			h.module.set_meta("temp", float(P.exit_wait_c) if kind == exit_waiting else 27.0)
			main.thermal.set_temp(h.module, float(P.exit_wait_c) if kind == exit_waiting else 27.0)
		main.thermal.rescan()
	# thermal at the loft door / the pit's tunnel door
	if exit_done or not main.thermal.on:
		return
	var cam: Camera3D = main.player.camera
	for kind in ["over", "under"]:
		if said.has("exit_th_" + kind):
			continue
		var door: Vector3 = v3(D.routes.exit[kind].entrance[0])
		var to := door - cam.global_position
		if to.length() < 12.0 and (-cam.global_basis.z).dot(to.normalized()) > 0.85:
			said["exit_th_" + kind] = true
			var T: Dictionary = S.v2.exit_more.thermal
			main.runner.now([["sys", T[kind + ("_robot" if exit_waiting == kind else "_empty")], 4]])


## She left by the loft (over) or the pit (under).
func leave(kind: String):
	exit_done = true
	var fx = PS.pending.get("exit")
	var waited: bool = exit_waiting == kind
	var res = core.resolve(PS, "exit", kind, minute()) if fx != null else null
	entered["exit"] = kind
	main.set_flag("ch8_exit_kind", kind)
	main.codex_unlock("v2_exits")
	var F = main.finale
	F.resolved = {"caught": waited, "kind": kind}
	F.resolved_side = kind
	main.player.frozen = true
	main.hud.predict(F.predict_text())
	var EM: Dictionary = S.v2.exit_more
	var steps := []
	var vars := {}
	if waited:
		var h: Dictionary = exit_bot[kind]
		h.eye.emission_energy_multiplier = 1.8
		h.light.visible = true
		var m: Dictionary = PS.log[PS.log.size() - 1]
		vars.plant_basis_say = text.say_line(SL, core.basis(PS, m))
		steps.append_array(EM.caught)
	else:
		if fx != null and fx.pick == kind and not bool(fx.robot):
			steps.append_array(EM.written_but_empty)
		var ex = main.reef.sess.get("exit")
		steps.append_array(EM.escaped_frame if ex != null and bool(ex.robot) else EM.escaped_frame_unguarded)
	steps.append_array(S.exit.then)
	leave_log.append({"kind": kind, "waited": waited, "steps": steps.duplicate(), "res": res})
	main.runner.now(steps, vars)


## finale.resolve: she walked through a door. Resolves the plant core's exit; returns the lines that follow.
func on_exit_door() -> Array:
	if PS == null or exit_done:
		return []
	exit_done = true
	var fx = PS.pending.get("exit")
	if fx != null:
		core.resolve(PS, "exit", "door", minute())
	entered["exit"] = "door"
	main.set_flag("ch8_exit_kind", "door")
	if exit_waiting != "":
		leave_log.append({"kind": "door", "waited": false, "steps": S.v2.exit_more.other_waiting.duplicate()})
		return S.v2.exit_more.other_waiting.duplicate()
	leave_log.append({"kind": "door", "waited": false, "steps": []})
	return []


# ------------------------------------------------------------------ the room screen
## chapter.update_schedule: the sea row before the reception row, the exit frame after the exit row.
func schedule_rows(rows: Array) -> Array:
	var SA: Dictionary = S.v2.schedule_add
	var out := rows.duplicate()
	var ex_line: String = str(main.look_vars("room_screen").get("exit_line", ""))
	var ei := out.find(ex_line)
	if ei < 0:
		ei = mini(2, out.size())
	var fx = PS.pending.get("exit") if PS != null else null
	if fx != null and fx.pick in ["over", "under"]:
		var tpl: String = SA.exit_frame.robot if bool(fx.robot) else SA.exit_frame.no_robot
		out.insert(ei + 1, tpl.replace("{entry}", text.entry_name(SL, "exit", fx.pick)).replace("{conf}", text.conf_text(fx.conf)))
	# the 03:50 sea row is added by roof.schedule_rows (integration: one place only)
	return out


# ------------------------------------------------------------------ interlude and result
## finale.interlude: a second staff for the plant under the reef's.
func add_staff(score):
	if PS == null:
		return
	var st := PlantStaff.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.entries = PS.log.duplicate()
	st.font = score.font
	st.A = S.v2.interlude_add
	st.score = score
	st.host = self
	st.step_t = 0.05 if main.testing else 0.55
	score.add_child(st)
	score.set_meta("plant_staff", st)


func interlude_lines() -> Array:
	var A: Dictionary = S.v2.interlude_add
	var r: Dictionary = core.match_rate(PS.log)
	var out := []
	if int(r.k) > 0:
		out.append(str(A.line).replace("{pn}", str(int(r.n))).replace("{pk}", str(int(r.k))))
	else:
		out.append(str(A.line_none))
	out.append(str(A.slips).replace("{s}", str(int(main.flags.get("ch8_slips_taken", 0)))))
	return out


class PlantStaff extends Control:
	var entries: Array = []
	var shown := 0
	var font: Font
	var A: Dictionary
	var score
	var host
	var t := 0.0
	var step_t := 0.55
	var lines_added := false

	func _process(dt: float):
		t += dt
		if shown < entries.size() and t >= step_t:
			t = 0.0
			shown += 1
			queue_redraw()
		if not lines_added and score != null and str(score.phase) == "wait":
			lines_added = true
			var n0: int = score.text_box.get_child_count()
			for l in host.interlude_lines():
				score.line(l)
			# the plant lines go before the last line and the button
			var kids: Array = score.text_box.get_children()
			for i in range(n0, kids.size()):
				score.text_box.move_child(kids[i], maxi(0, n0 - 2) + (i - n0))
			queue_redraw()

	func pitch_y(kind, y0: float) -> float:
		return y0 - 14.0 if kind == "over" else (y0 + 14.0 if kind == "under" else y0)

	func _draw():
		var W := size.x
		var H := size.y
		var y0 := H * 0.47
		var n: int = maxi(1, entries.size())
		var x0 := W * 0.06
		var w := (W * 0.88) / maxf(float(n), 5.0)
		var ink := Color(0.86, 0.84, 0.78)
		var faint := Color(0.86, 0.84, 0.78, 0.35)
		for k in ["over", "door", "under"]:
			draw_line(Vector2(x0, pitch_y(k, y0)), Vector2(x0 + w * n, pitch_y(k, y0)), Color(0.86, 0.84, 0.78, 0.18 if k != "door" else 0.35), 1.0, true)
		if font:
			draw_string(font, Vector2(x0 - 56, y0 + 5), str(A.staff), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, faint)
			for k in ["over", "door", "under"]:
				draw_string(font, Vector2(x0 - 18, pitch_y(k, y0) + 4), str(A.pitch[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, faint)
		for i in mini(shown, entries.size()):
			var m: Dictionary = entries[i]
			var cx := x0 + i * w + w * 0.5
			draw_line(Vector2(x0 + i * w, y0 - 22), Vector2(x0 + i * w, y0 + 22), faint, 1.0, true)
			if m.get("pred") != null:
				draw_arc(Vector2(cx, pitch_y(m.pred, y0)), 7.5, 0.0, TAU, 28, ink, 1.4, true)
			draw_circle(Vector2(cx, pitch_y(m.kind, y0)), 4.5, ink)
			if bool(m.get("robot", false)):
				# a robot waited where it wrote: a small square above the staff
				draw_rect(Rect2(cx - 3.5, y0 - 34, 7, 7), ink, false, 1.4)
		if font and score != null and str(score.phase) == "wait":
			var lx := W * 0.06 + 560
			var ly := H * 0.9
			draw_rect(Rect2(lx + 4, ly - 10, 8, 8), ink, false, 1.4)
			draw_string(font, Vector2(lx + 22, ly), str(A.legend_wait), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, faint)


## finale.write_result: the plant log and the counts.
func result_into(result: Dictionary):
	var plog := []
	if PS != null:
		for m in PS.log:
			plog.append({"target": m.target, "kind": m.kind, "pred": m.pred, "conf": m.conf, "robot": m.robot, "top": m.top, "match": m.match})
	result["plant_log"] = plog
	var r: Dictionary = core.match_rate(PS.log if PS != null else [])
	result["plant_match"] = {"n": r.n, "k": r.k}
	result["ch8_exit_kind"] = main.flags.get("ch8_exit_kind", null)
	result["ch8_roof_met"] = main.flags.get("ch8_roof_met", false)
	result["ch8_cheng_measured"] = main.flags.get("ch8_cheng_measured", null)
	var signs_n := 0
	if main.signs != null:
		for id in main.signs.slots:
			if str(main.signs.slots[id].text) != "":
				signs_n += 1
	result["counts"] = {"slips": int(main.flags.get("ch8_slips_taken", 0)), "signs": signs_n, "tickets": main.ticket_log.size()}
