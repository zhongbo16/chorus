extends Node
## North Shore 2.0, step B part 2, lane A: the ticket terminal ("write"). E at one of the four terminals opens a three-tab screen:
## the live queue, a composer, her own tickets. The composer's rules are scripts/ticket_form.gd; this file supplies
## what it needs for the chosen object (`reach` from the robots' nav graphs, `facts` from the world), draws the
## screen, previews the assignment with the bus's own tick on a copy of the queue, and submits through
## systems.open_ticket. Every submission is appended to main.ticket_log.

const Form := preload("res://scripts/ticket_form.gd")
const TicketsS := preload("res://scripts/tickets.gd")

const TABS := ["queue", "new", "mine"]
const STEPS := ["object", "action", "window", "reason", "submit"]
const ROWS := 11

var main
var S: Dictionary
var L: Dictionary
var Y: Dictionary
var F
var panel: PanelContainer
var box: VBoxContainer
var on := false
var term_id := ""
var tab := 1
var step := 0
var cur := 0
var objs: Array = []           # [{id, name, at, zone, device, line}]
var reach_of := {}             # object id -> reach
var pick := {}                 # object (dict), action, window, reason
var msg := ""
var refresh_t := 0.0
var said := {}


func setup(m):
	main = m
	S = m.S
	L = m.L
	Y = m.Y
	F = Form.new()
	panel = main.hud.panel(Color(0.01, 0.03, 0.04, 0.95), Color("52e3ff"))
	panel.size = Vector2(900, 10)
	main.hud.place(panel, Vector2(0.5, 0.5), Vector2(-450, -300))
	panel.visible = false
	main.hud.root.add_child(panel)
	box = panel.get_child(0)


func cfg() -> Dictionary:
	return Y.tickets


func T() -> Dictionary:
	return S.v2.tickets


func TM() -> Dictionary:
	return S.v2.terminal


# ------------------------------------------------------------------ objects, reach, facts
func gy() -> float:
	return float(L.meta.ground_y)


func build_objects():
	objs = []
	var W: Dictionary = L.v2.writing
	for d in L.devices:
		if not (str(d.kind) in W.object_kinds):
			continue
		var at: Array = main.systems.pos_of(d.confirm_at) if d.has("confirm_at") else [float(d.pos[0]), gy(), float(d.pos[2])]
		objs.append({"id": d.id, "name": main.systems.device_name(d.id), "at": at, "zone": str(d.zone), "device": d.id, "line": ""})
	for lid in L.nav.dog_lines:
		var p: Array = L.nav.dog_lines[lid].pts[0]
		var at := [float(p[0]), gy(), float(p[1])]
		objs.append({"id": lid, "name": T().lines.get(lid, lid), "at": at, "zone": zone_at(at), "device": "", "line": lid})
	for z in W.zones:
		objs.append({"id": z.id, "name": S.v2.zones.get(z.id, z.id), "at": [float(z.at[0]), float(z.at[1]), float(z.at[2])], "zone": z.id, "device": "", "line": ""})
	reach_of = {}
	var keep := []
	for o in objs:
		reach_of[o.id] = reach(o)
		if F.actions(cfg(), reach_of[o.id]).size() > 0:
			keep.append(o)
	objs = keep


func zone_at(at: Array) -> String:
	return main.world_zone(Vector3(float(at[0]), float(at[1]) + 0.3, float(at[2])), true)


func obj(id: String):
	for o in objs:
		if o.id == id:
			return o
	return null


## Which robot types can get to the object at all: any robot of that type the bus's travel function can route there
## for one of the player actions it takes.
func reach(o: Dictionary) -> Dictionary:
	var out := {}
	for r in main.bots.snapshot():
		var tp: String = r.type
		if out.get(tp, false):
			continue
		for a in cfg().player_actions:
			if tp in cfg().actions[a].takers and float(main.bots.travel(r.id, {"at": o.at, "action": a})) >= 0.0:
				out[tp] = true
				break
	return out


func line_near(lid: String, p: Vector3, r: float) -> bool:
	var pts: Array = L.nav.dog_lines[lid].pts
	for i in pts.size():
		var a := Vector3(float(pts[i][0]), 0, float(pts[i][1]))
		var b := Vector3(float(pts[(i + 1) % pts.size()][0]), 0, float(pts[(i + 1) % pts.size()][1]))
		if i == pts.size() - 1 and not L.nav.dog_lines[lid].loop:
			break
		if main.bots.hd(main.bots.project(Vector3(p.x, 0, p.z), a, b), p) < r:
			return true
	return false


## Is a point "there" for this object: the object itself, on its line, or in its zone.
func there(o: Dictionary, dev: String, p: Vector3, r: float) -> bool:
	if dev != "" and dev == o.device:
		return true
	if o.line != "":
		return line_near(o.line, p, r)
	return main.world_zone(p + Vector3(0, 0.3, 0), true) == o.zone or (main.plant.devices.has(dev) and str(main.plant.devices[dev].zone) == o.zone)


## What is true at the object right now (ticket_form's `facts`).
func facts(o: Dictionary) -> Dictionary:
	var sys = main.systems
	var f := {"reading": false, "wet": false, "leak": false, "dark": false, "heat": false, "visitor": false, "blocked": false}
	var R := float(Y.steam.cloud_radius_m)
	for vid in sys.valves:
		var v: Dictionary = sys.valves[vid]
		if not there(o, vid, v.center, R):
			continue
		f.leak = f.leak or bool(v.open)
		f.wet = f.wet or bool(v.wet)
	f.dark = sys.is_dark(o.zone) or (sys.sections.has(o.device) and not sys.sections[o.device].on)
	f.visitor = bool(main.flags.get("ch8_registered", false))
	for id in sys.trolleys:
		var tr: Dictionary = sys.trolleys[id]
		if tr.out and there(o, id, tr.out_pos, 2.0 * float(L.nav.radius.cart)):
			f.blocked = true
	if o.line != "":
		var pts: Array = L.nav.dog_lines[o.line].pts
		for i in pts.size() - 1:
			if sys.door_cut(Vector3(float(pts[i][0]), gy(), float(pts[i][1])), Vector3(float(pts[i + 1][0]), gy(), float(pts[i + 1][1]))):
				f.blocked = true
	if main.signs != null and main.signs.blocks_at(o):
		f.blocked = true
	# integration (lanes A + B): a paper cup that is still hot there makes the `heat` reason true
	if main.imitate != null:
		for c in main.imitate.cups:
			if main.imitate.temp_of(c.born) > float(Y.imitate.cup.hot_above_c) and there(o, "", c.pos, R):
				f.heat = true
	# a reading she has locked there: a logged read or a written mark in that zone
	for id in main.interact.done:
		if main.interact.done[id] and there(o, "", main.anchor(S.reads[id].at), R):
			f.reading = true
	for mk in S.v2.marks.items:
		if main.plant.marks.get(mk.id, false) and there(o, "", main.anchor(mk.at), R):
			f.reading = true
	return f


func my_open() -> int:
	var n := 0
	for t in main.systems.bus.tickets:
		if t.source == "player" and main.systems.bus.is_open(t):
			n += 1
	return n


func mine() -> Array:
	return main.systems.bus.tickets.filter(func(t): return t.source == "player")


# ------------------------------------------------------------------ preview: the bus's own assignment, on a copy
func opts_for(o: Dictionary, base: Dictionary) -> Dictionary:
	var op := base.duplicate()
	if o.device != "":
		op.device = o.device
	return op


## {who: robot id or "", eta: seconds from now or -1}.
func preview(o: Dictionary, action: String, window: String, reason: String) -> Dictionary:
	var c: Dictionary = cfg()
	var fx := facts(o)
	var r: Dictionary = F.compose(c, action, window, reason, fx, reach_of.get(o.id, {}), 0)
	if not r.ok:
		return {"who": "", "eta": -1.0}
	var sys = main.systems
	var B = TicketsS.new(c)
	B.tickets = sys.bus.tickets.filter(func(t): return sys.bus.is_open(t)).map(func(t): return t.duplicate(true))
	B.next_id = sys.bus.next_id
	var op := opts_for(o, r.opts)
	op.at = o.at
	op.zone = zone_at(o.at)
	var t: Dictionary = B.open("player", o.id, action, reason, int(r.priority), sys.now, op)
	var start := maxf(sys.now, float(t.window[0]))
	if t.assignee.size() > 0:
		return {"who": str(t.assignee[0]), "eta": maxf(0.0, float(t.eta))}
	B.tick(start, main.bots.snapshot(), main.bots.travel)
	if t.assignee.size() > 0:
		return {"who": str(t.assignee[0]), "eta": (start - sys.now) + float(t.eta)}
	return {"who": "", "eta": -1.0}


func preview_text(p: Dictionary) -> String:
	if p.who == "":
		return TM().preview_none
	var eta: String = T().eta.replace("{s}", str(int(ceil(float(p.eta))))) if float(p.eta) >= 0.0 else ""
	return TM().preview.replace("{who}", T().who.get(p.who, p.who)).replace("{eta}", eta)


# ------------------------------------------------------------------ submit
## Returns the ticket (or {} with msg set).
func submit() -> Dictionary:
	var o: Dictionary = pick.object
	var r: Dictionary = F.compose(cfg(), pick.action, pick.window, pick.reason, facts(o), reach_of.get(o.id, {}), my_open())
	if not r.ok:
		msg = TM().full if r.why == "full" else (TM().no_reason if r.why == "reason" else TM().preview_none)
		return {}
	var t: Dictionary = main.systems.open_ticket("player", o.id, pick.action, pick.reason, int(r.priority), o.at, opts_for(o, r.opts))
	main.ticket_log.append({"t": main.systems.now, "clock": main.clock_minutes(), "object": o.id, "action": pick.action, "reason": pick.reason,
		"window": pick.window, "id": int(t.id), "priority": int(r.priority), "terminal": term_id})
	msg = TM().submitted.replace("{id}", main.systems.tid(t))
	main.sfx.cue("read")
	if not said.get("first_submit", false) and not main.free_mode:
		said.first_submit = true
		main.runner.run(TM().first_submit)
	return t


# ------------------------------------------------------------------ open / close / keys
## E at a terminal. Returns true (handled).
func open(id: String) -> bool:
	if not main.game.iface:
		main.runner.now([["sys", TM().off, 3]])
		return true
	term_id = id
	on = true
	tab = 1
	step = 0
	cur = 0
	msg = ""
	pick = {}
	build_objects()
	main.player.frozen = true
	main.hud.prompt("")
	panel.visible = true
	draw()
	if not said.get("first", false) and not main.free_mode:
		said.first = true
		main.runner.run(TM().first)
	return true


func close():
	on = false
	panel.visible = false
	main.player.frozen = false
	main.interact.cool["device" + term_id] = 0.6


func options() -> Array:
	match STEPS[step]:
		"object":
			return objs
		"action":
			return F.actions(cfg(), reach_of.get(pick.object.id, {}))
		"window":
			return F.windows(cfg())
		"reason":
			return F.reasons(cfg(), pick.action, facts(pick.object))
	return [TM().submit]


## Keys while the screen is open: everything is consumed.
func key(k: int) -> bool:
	if not on:
		return false
	if not main.game.iface:
		close()
		main.runner.now([["sys", TM().off, 3]])
		return true
	match k:
		KEY_Q, KEY_ESCAPE:
			close()
			return true
		KEY_A, KEY_LEFT:
			tab = (tab + TABS.size() - 1) % TABS.size()
			cur = 0
		KEY_D, KEY_RIGHT:
			tab = (tab + 1) % TABS.size()
			cur = 0
		KEY_W, KEY_UP:
			cur = maxi(0, cur - 1)
		KEY_S, KEY_DOWN:
			cur += 1
		KEY_BACKSPACE:
			if TABS[tab] == "new" and step > 0:
				step -= 1
				cur = 0
				msg = ""
		KEY_E, KEY_ENTER, KEY_KP_ENTER:
			if TABS[tab] == "new":
				choose()
	draw()
	return true


func choose():
	var opts := options()
	if opts.is_empty():
		msg = TM().no_reason
		return
	cur = clampi(cur, 0, opts.size() - 1)
	msg = ""
	match STEPS[step]:
		"object":
			pick = {"object": opts[cur]}
		"action":
			pick.action = opts[cur]
		"window":
			pick.window = opts[cur]
		"reason":
			var rr: Dictionary = opts[cur]
			if not rr.ok:
				msg = T().reason[rr.id].need
				return
			pick.reason = rr.id
		"submit":
			var t := submit()
			if not t.is_empty():
				step = 0
				cur = 0
				pick = {}
			return
	step += 1
	cur = 0


func tick(dt: float):
	if not on:
		return
	refresh_t -= dt
	if refresh_t <= 0.0:
		refresh_t = 0.5
		draw()


# ------------------------------------------------------------------ drawing
func row_lab(text: String, col: Color, size := 14):
	main.hud.wrap_lab(text, size, col, box, 860)


func draw():
	main.hud.clear(box)
	var zid: String = str(main.plant.devices[term_id].zone) if main.plant.devices.has(term_id) else ""
	main.hud.lab(TM().title.replace("{zone}", S.v2.zones.get(zid, zid)), 17, Color("52e3ff"), box)
	var heads := []
	for i in TABS.size():
		var nm: String = TM().tabs[TABS[i]]
		heads.append(("[ %s ]" % nm) if i == tab else ("  %s  " % nm))
	row_lab("   ".join(heads) + "      " + TM().open_count.replace("{n}", str(my_open())), Color("ffe0a0"), 15)
	var CW := Color(0.78, 0.92, 0.95)
	var CG := Color(0.45, 0.5, 0.52)
	var CS := Color("6dff9e")
	match TABS[tab]:
		"queue":
			var live: Array = main.systems.bus.live()
			var first := clampi(cur, 0, maxi(0, live.size() - ROWS))
			for t in live.slice(first, first + ROWS):
				row_lab(main.systems.row(t), CW)
		"mine":
			var my := mine()
			var first := clampi(cur, 0, maxi(0, my.size() - ROWS))
			for t in my.slice(first, first + ROWS):
				row_lab(main.systems.row(t) + "  " + T().stamp, CS if main.systems.bus.is_open(t) else CW)
		"new":
			var Fd: Dictionary = T().fields
			var sel := [
				pick.object.name if pick.has("object") else "",
				T().action.get(pick.get("action", ""), ""),
				T().window.get(pick.get("window", ""), ""),
				T().reason[pick.reason].text if pick.has("reason") else ""]
			var keys := ["object", "action", "window", "reason"]
			for i in 4:
				row_lab(("▸ " if step == i else "  ") + Fd[keys[i]] + ": " + sel[i], Color("ffe0a0") if step == i else CW, 15)
			var opts := options()
			cur = clampi(cur, 0, maxi(0, opts.size() - 1))
			var first := clampi(cur - ROWS / 2, 0, maxi(0, opts.size() - ROWS))
			for i in range(first, mini(opts.size(), first + ROWS)):
				var mark := "▶ " if i == cur else "   "
				match STEPS[step]:
					"object":
						row_lab(mark + opts[i].name, CW)
					"action":
						row_lab(mark + T().action.get(opts[i], opts[i]), CW)
					"window":
						row_lab(mark + T().window.get(opts[i], opts[i]), CW)
					"reason":
						var rr: Dictionary = opts[i]
						var R: Dictionary = T().reason[rr.id]
						if rr.ok:
							row_lab(mark + R.text + "  " + T().priority[str(int(rr.priority))], CW)
						else:
							row_lab(mark + TM().greyed + R.text + "  " + R.need, CG)
					"submit":
						row_lab(mark + str(opts[i]), CS)
			if opts.is_empty():
				row_lab(TM().no_reason, CG)
			if STEPS[step] in ["reason", "submit"]:
				var rs: String = pick.get("reason", "")
				if STEPS[step] == "reason" and opts.size() > 0 and opts[cur].ok:
					rs = opts[cur].id
				if rs != "":
					row_lab(preview_text(preview(pick.object, pick.action, pick.window, rs)), Color("8fe6ff"))
	if msg != "":
		row_lab(msg, Color("ffe0a0"), 15)
	row_lab(TM().hint, Color(0.55, 0.6, 0.62), 13)


## What the screen shows now (tests).
func lines() -> Array:
	var out := []
	for c in box.get_children():
		out.append(c.text)
	return out
