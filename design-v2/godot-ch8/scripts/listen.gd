extends Node
## 北岸 2.0, step B part 2, lane B: 听 — the clamp meter. Nothing here is logged.
## Proximity: within `listen.em_range_m` of a robot (halved on roofs in the rain) a small waveform and a sound cue show
## its state: idle, infer, upload, download (story v2.listen.state). The infer cue is announced `spike_lead_s` before the
## robot's next decision (arriving at a waypoint, ending a pause, ending a job's work), predicted from the robot's own
## state frame by frame (scripts/robots.gd and scripts/bots.gd step it; this file only reads it). Upload: a robot opened
## a ticket about her. Download: a robot was handed a ticket. Works with the interface off.
## Clamp points (anchors listen_*, tools/gen_v2_listen.py): hold E with the look ray within `clamp_range_m` of the cable.
## The dock's charger cables show the next ticket that bay's robot will receive (a dry run of the bus on a copy); each
## terminal's feeder shows the queue's top row.

const TicketsS := preload("res://scripts/tickets.gd")
const REACH_M := 1.8            # how far her arm reaches along the look ray (a body measure, not a rule)
const SHOW_S := 1.2             # how long an upload / download stays on the waveform

var main
var S: Dictionary
var Y: Dictionary
var LS: Dictionary              # systems.json listen
var cues_log: Array = []             # every cue a robot emits: {t, frame, rid, state, heard}
var announced := {}             # rid -> the decision key already announced
var due := {}                   # rid -> time the announced decision acts
var last_job := {}              # rid -> ticket id it serves
var flash := {}                 # rid -> [state, until]
var seen_n := 0                 # tickets on the bus already looked at
var bays := {}                  # bay index -> robot id docked there
var heard_rid := ""             # the robot the meter shows now ("" none)
var heard_state := ""
var rain_out := false           # a robot in normal range but not in the roof-and-rain range
var last_clamp := {}            # {id, ticket (id or -1), row} (tests)
var clamp_said := false
var ui: Control
var label: Label
var wave


class Wave extends Control:
	var mode := "idle"
	var t := 0.0

	func _process(dt: float):
		t += dt
		queue_redraw()

	func _draw():
		var w := size.x
		var h := size.y
		var mid := h * 0.5
		var pts := PackedVector2Array()
		var col := Color("8fe6ff")
		for i in 65:
			var x := w * float(i) / 64.0
			var u := float(i) / 64.0
			var y := 0.0
			match mode:
				"idle":
					y = 0.08 * sin(u * 18.0 + t * 3.0)
				"infer":
					var c := fmod(t * 1.6, 1.0)
					y = 0.15 * sin(u * 30.0 + t * 9.0) + 0.85 * exp(-pow((u - c) * 14.0, 2.0)) * signf(sin(u * 80.0))
					col = Color("ffb347")
				"upload":
					y = 0.55 * sin(u * 90.0 - t * 30.0) * (0.6 + 0.4 * sin(u * 7.0 + t * 4.0))
					col = Color("ff8fc0")
				"download":
					y = 0.45 * sin(u * 60.0 + t * 26.0) * (1.0 - u)
					col = Color("9dffcf")
			pts.append(Vector2(x, mid - y * mid * 0.9))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		draw_polyline(pts, col, 1.5, true)


func setup(m):
	main = m
	S = m.S
	Y = m.Y
	LS = Y.listen
	# which robot sleeps at which charger: the cleaners' homes on their nav graph, nearest bay anchor
	var G: Dictionary = main.L.nav.cleaner
	for rid in main.L.nav.homes:
		var idx: int = G.ids.find(main.L.nav.homes[rid])
		if idx < 0:
			continue
		var hp := Vector3(float(G.nodes[idx][0]), float(G.nodes[idx][1]), float(G.nodes[idx][2]))
		var best := -1
		var bd := 3.0
		for k in main.L.anchors:
			if k.begins_with("listen_dock_"):
				var a: Vector3 = main.anchor(k)
				var d := Vector2(a.x - hp.x, a.z - hp.z).length()
				if d < bd:
					bd = d
					best = int(k.substr(12))
		if best >= 0:
			bays[best] = rid
	# the meter on the HUD (bottom left; stays when the interface is off)
	ui = Control.new()
	ui.position = Vector2(20, 560)
	ui.size = Vector2(190, 64)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.visible = false
	main.hud.add_child(ui)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("b4bec8"))
	label.position = Vector2(0, 0)
	ui.add_child(label)
	wave = Wave.new()
	wave.position = Vector2(0, 22)
	wave.size = Vector2(180, 36)
	wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(wave)
	var sx = main.sfx
	sx.cues["listen_infer"] = sx.notes([[2093.0, 0.03], [0.0, 0.03], [2637.0, 0.05]], 0.12)
	sx.cues["listen_upload"] = sx.notes([[880.0, 0.04], [1175.0, 0.04], [1568.0, 0.04], [2093.0, 0.08]], 0.12, true)
	sx.cues["listen_download"] = sx.notes([[1568.0, 0.05], [1175.0, 0.05], [880.0, 0.09]], 0.12, true)


# ------------------------------------------------------------------ predicting a robot's next decision
## Frames until the robot acts on its next decision, and a key for that decision; [INF, ""] when not predictable.
## Mirrors Robot.tick / Bots.job_step: the act is the frame after the decision (the first frame it turns or moves).
func next_act(r, dt: float) -> Array:
	if r.state != "patrol" and r.state != "think":
		return [INF, ""]
	if r.halt:
		return [INF, ""]
	var bus = main.systems.bus
	if r.job != null:
		match r.phase:
			"go":
				if r.ri < r.route.size():
					var q: Vector3 = r.route[r.ri]
					return [walk_frames(r, q, float(r.cfg.speed) * float(Y.tickets.travel_speed_mult), 0.25, dt), "go:%d:%d" % [int(r.job.id), r.ri]]
				return [1.0, "go:%d:end" % int(r.job.id)]
			"work":
				var left: float = bus.work_s(r.job.action) - r.phase_t
				return [count_down(left, dt) + 1.0, "work:%d" % int(r.job.id)]
		return [INF, ""]
	if r.phase == "home":
		if r.ri < r.route.size():
			var q2: Vector3 = r.route[r.ri]
			return [walk_frames(r, q2, float(r.cfg.speed), 0.25, dt), "home:%d" % r.ri]
		return [INF, ""]
	if r.path.size() < 2:
		return [INF, ""]
	if r.state == "think":
		return [count_down(r.wait, dt) + 1.0, "think:%d" % r.wp]
	var w = r.path[r.wp]
	return [walk_frames(r, Vector3(w.x, r.floor_y, w.z), float(r.cfg.speed), 0.4, dt), "arrive:%d" % r.wp]


## Frames until `x -= dt` first reaches <= 0 (the same float steps the robot takes).
static func count_down(x: float, dt: float) -> float:
	var n := 0
	while x > 0.0 and n < 100000:
		x -= dt
		n += 1
	return float(n)


## Frames until it stops at q (move_to's `dist < stop`), plus one: the frame after, when it turns or waits. Only while it faces q.
func walk_frames(r, q: Vector3, speed: float, stop: float, dt: float) -> float:
	var d := Vector2(q.x - r.pos.x, q.z - r.pos.z).length()
	var want := atan2(q.x - r.pos.x, q.z - r.pos.z)
	if absf(wrapf(want - r.yaw, -PI, PI)) >= 0.5 or r.detour > 0.0:
		return INF
	var n := 2
	while d >= stop and n < 100000:
		d -= minf(d, speed * dt)
		n += 1
	return float(n)


# ------------------------------------------------------------------ per frame
func range_now() -> float:
	var rr := float(LS.em_range_m)
	if on_roof_in_rain():
		rr *= float(LS.rain_roof_range_mult)
	return rr


func on_roof_in_rain() -> bool:
	var z: String = main.world.zone
	return z in main.L.systems.outdoor and int(main.L.v2.layer_of.get(z, 0)) == 1 and main.world.cur_mood.get("rain", true)


func audible(r, rr: float) -> bool:
	var p: Vector3 = main.player.body.position
	return Vector2(p.x - r.pos.x, p.z - r.pos.z).length() <= rr and absf(p.y - r.floor_y) < 2.5


func emit(r, state: String, key := ""):
	var h := audible(r, range_now())
	cues_log.append({"t": main.systems.now, "frame": Engine.get_physics_frames(), "rid": r.rid, "state": state, "heard": h, "key": key})
	if cues_log.size() > 4000:
		cues_log = cues_log.slice(2000)
	if state != "infer":
		flash[r.rid] = [state, main.systems.now + SHOW_S]
	if h:
		main.sfx.cue("listen_" + state)
		if state == "infer" and r.kind == "dog":
			main.systems.first("listen_spike_first", S.v2.listen.spike_first)
		if state == "upload":
			main.systems.first("listen_upload_first", S.v2.listen.upload_first)


func tick(dt: float):
	var now: float = main.systems.now
	var lead := float(LS.spike_lead_s)
	var bots: Dictionary = main.bots.bots
	for rid in bots:
		var r = bots[rid]
		# infer: announce the next decision spike_lead_s before it acts
		var na := next_act(r, dt)
		var key: String = na[1]
		if key != "" and announced.get(rid, "") != key and float(na[0]) * dt <= lead + 1e-6:
			announced[rid] = key
			due[rid] = now + float(na[0]) * dt
			emit(r, "infer", key)
		# download: handed a ticket
		var jid := int(r.job.id) if r.job != null else -1
		if jid != int(last_job.get(rid, -1)) and jid >= 0:
			emit(r, "download")
		last_job[rid] = jid
	# upload: a robot opened a ticket about her
	var T: Array = main.systems.bus.tickets
	while seen_n < T.size():
		var t: Dictionary = T[seen_n]
		seen_n += 1
		if t.about != "player" or t.source != "robot":
			continue
		var rid := ""
		if str(t.object).begins_with("seen_") and bots.has(str(t.object).substr(5)):
			rid = str(t.object).substr(5)
		elif t.reserve != "" and bots.has(t.reserve):
			rid = t.reserve
		else:
			var bd := INF
			for id in bots:
				var r2 = bots[id]
				var d: float = r2.pos.distance_to(main.player.body.position)
				if r2.seeing and d < bd:
					bd = d
					rid = id
		if rid != "":
			emit(bots[rid], "upload")
	refresh_meter(now)


func state_of(rid: String, now: float) -> String:
	var f = flash.get(rid)
	if f != null and now <= float(f[1]):
		return f[0]
	if due.has(rid) and now <= float(due[rid]) + 0.15 and now >= float(due[rid]) - float(LS.spike_lead_s) - 0.02:
		return "infer"
	return "idle"


func refresh_meter(now: float):
	var rr := range_now()
	var best = null
	var bd := INF
	rain_out = false
	for rid in main.bots.bots:
		var r = main.bots.bots[rid]
		var p: Vector3 = main.player.body.position
		var d := Vector2(p.x - r.pos.x, p.z - r.pos.z).length()
		if absf(p.y - r.floor_y) >= 2.5:
			continue
		if d <= rr and d < bd:
			bd = d
			best = r
		elif d <= float(LS.em_range_m):
			rain_out = true
	if best == null:
		heard_rid = ""
		heard_state = ""
		if rain_out and main.game.state == "play":
			ui.visible = true
			label.text = S.v2.listen.rain
			wave.mode = "idle"
			wave.visible = false
		else:
			ui.visible = false
		return
	if heard_rid == "":
		main.systems.first("listen_tutorial", S.v2.listen.tutorial)
	heard_rid = best.rid
	heard_state = state_of(best.rid, now)
	ui.visible = true
	wave.visible = true
	wave.mode = heard_state
	label.text = S.v2.listen.hud.replace("{state}", S.v2.listen.state[heard_state])


# ------------------------------------------------------------------ clamp points
## Interact candidates: clamp points whose cable her look ray passes within clamp_range_m of.
func cands(eye: Vector3, f: Vector3) -> Array:
	var out := []
	for k in main.L.anchors:
		if not k.begins_with("listen_"):
			continue
		var a: Vector3 = main.anchor(k)
		var s := (a - eye).dot(f)
		if s <= 0.0 or s > REACH_M:
			continue
		if (eye + f * s).distance_to(a) <= float(LS.clamp_range_m):
			out.append(["clamp", k, a, REACH_M + 0.2])
	return out


func prompt(_t: Dictionary) -> String:
	return S.v2.listen.prompt


## The ticket the bus will hand robot `rid` next: the bus's own assignment run on a copy, now and at each later window.
func predict_next(rid: String):
	var bus = main.systems.bus
	var B = TicketsS.new(bus.cfg)
	B.tickets = bus.tickets.duplicate(true)
	B.next_id = bus.next_id
	B.faults = bus.faults.duplicate(true)
	var snap: Array = main.bots.snapshot()
	var now: float = main.systems.now
	var times := [now]
	for t in bus.live():
		var w0 := float(t.window[0])
		if w0 > now and not (w0 in times):
			times.append(w0)
	times.sort()
	for T in times.slice(0, 8):
		for e in B.tick(float(T), snap, main.bots.travel):
			if e.kind == "assign" and e.robot == rid:
				return bus.get_t(int(e.ticket.id))
	return null


func clamp(id: String):
	var L2: Dictionary = S.v2.listen
	var X: Dictionary = S.v2x.listen
	main.sfx.cue("thermal")
	if id.begins_with("listen_dock_"):
		var rid: String = bays.get(int(id.substr(12)), "")
		var t = predict_next(rid) if rid != "" else null
		if t == null:
			last_clamp = {"id": id, "ticket": -1, "row": ""}
			main.runner.now(L2.dock_none)
			return
		var row: String = main.systems.row(t)
		last_clamp = {"id": id, "ticket": int(t.id), "row": row}
		main.runner.now(L2.dock_next if not clamp_said else L2.dock_next.slice(0, 1), {"row": row})
		clamp_said = true
		return
	var live: Array = main.systems.bus.live()
	if live.is_empty():
		last_clamp = {"id": id, "ticket": -1, "row": ""}
		main.runner.now(X.feeder_none)
		return
	var row2: String = main.systems.row(live[0])
	last_clamp = {"id": id, "ticket": int(live[0].id), "row": row2}
	main.runner.now(X.feeder, {"row": row2})
