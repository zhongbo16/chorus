extends Node
## 6B2 lane C: the guide's tour. A new option in the guide's menu (story v2.escort.guide_option, added to the hub's
## options at run time; the dialogue key itself is untouched). Unregistered: she is told to register first. Registered:
## the bus opens an `escort` ticket for the guide; when the bus gives it to her (one ticket at a time: bots.snapshot asks
## guide_job(), so a verify_sign ticket waits for the tour and the tour waits for a verify walk) she walks the green line
## (layout v2.escort.line: visitor centre -> tower yard by the meter and the tap -> the window in the turbine hall's south
## wall -> apron -> back), stopping at each v2.escort.stops anchor to say its lines. She waits when the visitor falls
## behind. While the visitor is within near_m of her, no robot returns her and the cameras do not report her
## (systems.gd asks covered()); readings lock as usual. Off the line (farther than line_m from it, farther than near_m
## from the guide, not beside a visitor sign) for off_grace_s: off_line_1; the second time off_line_2, the tour ends and
## the care worker walks her back (systems.return_visitor -> lead.gd). Numbers: systems.json `escort`.

var main
var S: Dictionary
var Y: Dictionary
var E: Dictionary
var line: Array = []            # Vector3 points of the green line, post first and last
var stop_at := {}               # line index -> stop dict from story v2.escort.stops
var ticket = null
var phase := ""                 # "" / queued / start / walk / talk / home
var i := 0                      # the next line point the guide walks to
var talk_t := 0.0
var off_t := 0.0
var was_off := false
var offenses := 0
var home_route: Array = []
var yaw0 := 0.0
# tests
var laps := 0
var ended := 0
var stops_said: Array = []
var walked := 0.0


func setup(m):
	main = m
	S = m.S
	Y = m.Y
	E = Y.escort
	var D: Dictionary = m.L.v2.escort
	line = D.line.map(func(a): return Vector3(float(a[0]), float(a[1]), float(a[2])))
	for st in S.v2.escort.stops:
		if D.stops.has(st.at):
			stop_at[int(D.stops[st.at])] = st
	# the option, added to the guide's menu at run time (after the existing ones: their keys stay as they were)
	var O: Dictionary = S.v2.escort.guide_option
	var hub: Dictionary = S.dialogues.guide.nodes.hub
	var have := false
	for o in hub.options:
		have = have or o.id == O.id
	if not have:
		hub.options.append({"id": O.id, "text": O.text, "reply": [], "next": "register"})


func G() -> Node3D:
	return main.robots.guide


func hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func touring() -> bool:
	return phase in ["start", "walk", "talk"]


## Systems ask: she is with the guide on the tour (no returns, no camera reports).
func covered() -> bool:
	return touring() and hd(main.player.body.position, G().global_position) <= float(E.near_m)


## bots.snapshot asks what the guide is busy with: [ticket id, priority]; busy work is never preempted.
func guide_job() -> Array:
	if phase != "" and phase != "queued":
		return [int(ticket.id) if ticket != null else 0, int(Y.tickets.busy_priorities[0])]
	var sg = main.signs
	if sg.g_job != null:
		return [int(sg.g_job.id), int(Y.tickets.busy_priorities[0])]
	if not sg.g_queue.is_empty():
		return [int(sg.g_queue[0].id), int(Y.tickets.busy_priorities[0])]
	if sg.g_phase == "home":
		return [0, int(Y.tickets.busy_priorities[0])]
	return [-1, 99]


# ------------------------------------------------------------------ the menu option (chapter.on_option)
func on_option(dlg: String, o: Dictionary):
	if dlg != "guide" or o.id != S.v2.escort.guide_option.id:
		return
	if not main.flags.get("ch8_registered", false):
		o.reply = S.v2.escort.need_register
		return
	o.reply = S.v2.escort.accept
	request()


func request() -> Dictionary:
	if ticket != null and main.systems.bus.is_open(ticket):
		return ticket
	var T: Dictionary = E.ticket
	ticket = main.systems.open_ticket("guide", "tour", T.action, "visitor", int(T.priority), main.systems.pos_of("guide_robot"),
		{"about": "player", "no_merge": true})
	phase = "queued"
	offenses = 0
	return ticket


## systems.guide_job: the bus gave the guide an escort ticket. Ours starts the tour; any other is answered as before.
func take(t: Dictionary) -> bool:
	if ticket == null or t.id != ticket.id:
		return false
	main.systems.bus.arrive(t, "guide")
	phase = "start"
	return true


# ------------------------------------------------------------------ walking
func step_to(q: Vector3, dt: float) -> bool:
	var g := G()
	var d := Vector2(q.x - g.position.x, q.z - g.position.z)
	var step := float(Y.signs.guide_speed_mps) * dt
	if d.length() <= step:
		walked += d.length()
		g.position = Vector3(q.x, g.position.y, q.z)
		return true
	var u := d.normalized() * step
	g.position += Vector3(u.x, 0, u.y)
	g.rotation.y = atan2(d.x, d.y)
	walked += step
	return false


func face_her():
	var g := G()
	var p: Vector3 = main.player.body.position
	g.rotation.y = lerp_angle(g.rotation.y, atan2(p.x - g.position.x, p.z - g.position.z), 0.2)


func line_dist(p: Vector3) -> float:
	var best := INF
	for k in line.size() - 1:
		best = minf(best, main.signs.seg_dist(p, line[k], line[k + 1]))
	return best


func off_line() -> bool:
	var p: Vector3 = main.player.body.position
	if hd(p, G().global_position) <= float(E.near_m):
		return false
	if main.signs.visitor_ok(p):     # a visitor sign she wrote: the stretch around it counts as the line
		return false
	return line_dist(p) > float(E.line_m)


func watch(dt: float) -> bool:
	if not off_line():
		off_t = 0.0
		was_off = false
		return false
	off_t += dt
	if was_off or off_t < float(E.off_grace_s):
		return false
	was_off = true
	offenses += 1
	if offenses == 1:
		main.runner.now(S.v2.escort.off_line_1)
		return false
	main.runner.now(S.v2.escort.off_line_2)
	end_tour()
	main.systems.return_visitor(null)     # the walked return (lead.gd), or the old one when no care worker can come
	return true


func end_tour():
	ended += 1
	if ticket != null and main.systems.bus.is_open(ticket):
		main.systems.bus.close(ticket, "done", main.systems.now)
	# back to her post along the line she came
	home_route = []
	for k in range(mini(i, line.size()) - 1, -1, -1):
		home_route.append(line[k])
	phase = "home"


func tick(dt: float):
	if phase == "":
		return
	if phase == "queued":
		if ticket == null or not main.systems.bus.is_open(ticket):
			phase = ""
		return
	var g := G()
	if phase == "home":
		if home_route.is_empty() or step_to(home_route[0], dt):
			if not home_route.is_empty():
				home_route.pop_front()
			if home_route.is_empty():
				phase = ""
				g.rotation.y = yaw0
		return
	if not main.systems.bus.is_open(ticket) or (main.lead != null and main.lead.active()):
		end_tour()
		return
	match phase:
		"start":
			if main.dialogue.busy():
				return
			yaw0 = g.rotation.y
			i = 1
			main.runner.run(S.v2.escort.sys)
			phase = "walk"
		"walk":
			if watch(dt):
				return
			if hd(main.player.body.position, g.global_position) > float(E.wait_m):
				face_her()
				return
			if step_to(line[i], dt):
				if stop_at.has(i):
					phase = "talk"
					talk_t = 0.0
					stops_said.append(str(stop_at[i].at))
					main.runner.run(stop_at[i].say)
				i += 1
				if i >= line.size() and phase == "walk":
					finish()
		"talk":
			if watch(dt):
				return
			face_her()
			talk_t += dt
			if talk_t > 0.6 and not main.runner.busy():
				if i >= line.size():
					finish()
				else:
					phase = "walk"


func finish():
	laps += 1
	main.systems.bus.close(ticket, "done", main.systems.now)
	phase = ""
	G().rotation.y = yaw0
