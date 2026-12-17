extends Node
## What is in front of her and what E does with it: reads (both modes, preconditions), looks, items, talk,
## the reef console, the probe at the sample port, barks by proximity, and the stack temperature lock in
## the wide thermal span. Data: story.json reads / looks / items / barks / dialogues / thermal.

var main
var S: Dictionary
var done := {}               # read id -> true
var logged := {}             # read id -> true when done with the interface on (the log Cheng reads)
var mental := {}             # read id -> true when done in the head
var needs_met := {}          # "stack.temperature" -> "thermal_wide" | "probe"; "headcount.nameplate" -> "look"
var counted := {}            # read id -> true once the count was answered
var looked := {}
var barked := {}
var last_read := ""
var all_fired := false
var hold_t := 0.0
var hold_id := ""
var e_was := false
var cool := {}
var lock_t := 0.0
var over_hinted := false
var wheel_hinted := false
var input_ctx = null         # {kind, id, prompt...}
var typed := ""
var target = null            # last pick (tests read it)
var screen_on := ""


func setup(m):
	main = m
	S = m.S
	for k in S.reads:
		done[k] = false


func anchor_list(at: String) -> Array:
	var out := []
	for k in main.L.anchors:
		if k == at or k.begins_with(at + "@"):
			out.append(main.anchor(k))
	return out


func required_done() -> bool:
	for k in S.reads:
		if S.reads[k].get("required", false) and not done[k]:
			return false
	return true


# ------------------------------------------------------------------ picking
func pick():
	var cam: Camera3D = main.player.camera
	var eye := cam.global_position
	var f := -cam.global_basis.z
	var cands := []
	var th = main.thermal
	var phase: String = main.phase
	var P = main.plant
	if P.on_ladder():
		return P.trav_pick()
	var tr = P.trav_pick()
	if tr != null and tr.dist < 1.0:
		return tr
	cands.append_array(P.extra_cands())
	if main.free_mode:
		# sightseeing: only the looks (E shows their text); no reads, items, talk or console
		for l in S.looks:
			if l.has("thermal_only") and not (th.on and th.span().id == l.thermal_only):
				continue
			for p in anchor_list(l.at):
				cands.append(["look", l.id, p, float(l.r)])
		var b0 = best_of(cands, eye, f)
		if tr != null and (b0 == null or f.angle_to(tr.pos - eye) <= f.angle_to(b0.pos - eye) + 0.05):
			return tr
		return b0
	for id in S.reads:
		var R: Dictionary = S.reads[id]
		cands.append(["read", id, main.anchor(R.at), 2.4])
		if R.has("probe") and main.flags.get("ch8_probe", false):
			for pp in anchor_list(R.probe.at):
				cands.append(["probe", id, pp, 2.0])
	for l in S.looks:
		if l.has("thermal_only") and not (th.on and th.span().id == l.thermal_only):
			continue
		for p in anchor_list(l.at):
			cands.append(["look", l.id, p, float(l.r)])
	for it in S.items:
		if not main.flags.get("ch8_" + it.id, false):
			cands.append(["item", it.id, main.anchor(it.at), 1.8])
	for id in S.dialogues:
		if not main.roof.offered(id):    # lane F: Cheng on the roof only before her first time in the hall
			continue
		var D: Dictionary = S.dialogues[id]
		var p: Vector3 = main.anchor(D.at)
		if p.y < float(main.L.meta.ground_y) + 0.1:
			p += Vector3(0, 1.3, 0)    # talk to the face, not the feet
		if id == "crab":
			p = main.robots.crab.global_position + Vector3(0, 0.3, 0)
		cands.append(["talk", id, p, float(D.r)])
	cands.append_array(main.listen.cands(eye, f) + main.imitate.cands())    # lane B: clamp points, the dispenser
	if main.L.anchors.has("reef_console") and main.reef.started:
		cands.append(["console", "reef", main.anchor("reef_console"), 2.4])
	var b1 = best_of(cands, eye, f)
	if tr != null and (b1 == null or (b1.kind != "read" and b1.kind != "talk" and f.angle_to(tr.pos - eye) <= f.angle_to(b1.pos - eye) + 0.05)):
		return tr
	return b1


func best_of(cands: Array, eye: Vector3, f: Vector3):
	var best = null
	var best_a := INF
	for c in cands:
		var p: Vector3 = c[2]
		var hd := Vector2(p.x - eye.x, p.z - eye.z).length()
		if hd > float(c[3]) or absf(p.y - eye.y) > 4.0 + float(c[3]):
			continue
		var a := f.angle_to(p - eye)
		if c[0] == "talk":
			a -= 0.05     # a person (or the console) before a thing at the same spot
		var lim := 1.0 if hd < 1.2 else (0.5 if hd < 4.0 else 0.32)
		if a < lim and a < best_a:
			best = {"kind": c[0], "id": c[1], "pos": p, "dist": hd}
			best_a = a
	return best


# ------------------------------------------------------------------ per frame
func update(dt: float):
	for k in cool.keys():
		cool[k] -= dt
	if not main.free_mode:
		barks()
	stack_lock(dt)
	var e_down := Input.is_key_pressed(KEY_E)
	var e_pressed := e_down and not e_was
	e_was = e_down
	var U: Dictionary = S.ui
	if input_ctx != null or main.dialogue.busy() or main.reef.busy or main.player.frozen:
		main.hud.prompt("")
		if not input_ctx:
			main.hud.progress(-1.0)
		return
	if screen_on != "":
		var t0 = pick()
		if t0 == null or t0.kind != ("console" if screen_on == "reef" else "look") or e_pressed:
			main.hud.screen_hide()
			screen_on = ""
			if e_pressed:
				return
	var t = pick()
	target = t
	var holding := false
	if t == null:
		main.hud.prompt(U.prompt_wave % S.reef.wave.prompt if main.reef.can_wave() else "")
	elif t.kind == "read":
		var R: Dictionary = S.reads[t.id]
		if done[t.id]:
			main.hud.prompt(U.prompt_read_done % R.name)
		elif main.game.iface:
			main.hud.prompt(U.prompt_read % R.name)
			holding = e_down
		elif t.dist > 1.6:
			main.hud.prompt(U.prompt_read_close % R.name)
		else:
			main.hud.prompt(U.prompt_read_mental % R.name)
			holding = e_down
	elif t.kind == "probe":
		var P: Dictionary = S.reads[t.id].probe
		if needs_met.has(t.id + ".temperature") or done[t.id]:
			main.hud.prompt("")
		else:
			main.hud.prompt(U.prompt_take % P.name)
			holding = e_down
	elif t.kind == "item":
		main.hud.prompt(U.prompt_take % item(t.id).prompt)
		holding = e_down
	elif t.kind == "talk":
		main.hud.prompt(U.prompt_talk % S.dialogues[t.id].who)
	elif t.kind == "console":
		main.hud.prompt(U.prompt_console % S.reef.console.name)
	elif t.kind in ["ladder", "opener", "mark", "device", "model"]:
		main.hud.prompt(main.plant.prompt(t))
		if t.kind == "opener" and main.plant.can_open(t.id):
			holding = e_down
		if t.kind == "device" and main.systems != null and main.systems.device_hold(t.id) > 0.0:
			holding = e_down
	elif t.kind in ["clamp", "dispenser"]:    # lane B
		main.hud.prompt(main.listen.prompt(t) if t.kind == "clamp" else main.imitate.prompt(t))
		holding = e_down and t.kind == "clamp"
	else:
		main.hud.prompt(U.prompt_look % look(t.id).label)
	if holding:
		var key := "%s:%s" % [t.kind, t.id]
		if hold_id != key:
			hold_id = key
			hold_t = 0.0
			if t.kind == "read" and not check_pre(t.id):
				hold_id = "blocked"
				return
		if hold_id == "blocked":
			return
		var need := hold_len(t)
		hold_t += dt
		if t.kind == "read" and main.game.iface:
			var R: Dictionary = S.reads[t.id]
			main.game.brain += float(R.heat) / float(R.hold) * dt
			main.heating = true
		main.hud.progress(hold_t / need, Color("8fe6ff") if main.game.iface else Color("ffd9a8"))
		main.sfx.hold_tone(hold_t / need)
		if hold_t >= need:
			hold_t = 0.0
			hold_id = "spent"
			main.sfx.hold_tone(-1.0)
			main.hud.progress(-1.0)
			finish_hold(t)
	else:
		if hold_id != "":
			main.sfx.hold_tone(-1.0)
			main.hud.progress(-1.0)
		hold_id = ""
		hold_t = 0.0
	if t != null and e_pressed and not (cool.get(t.kind + t.id, 0.0) > 0.0):
		match t.kind:
			"look":
				do_look(t.id)
			"talk":
				main.talk(t.id)
			"console":
				main.reef.open_console()
				screen_on = "reef"
			"ladder", "mark", "device", "model":
				main.plant.use(t)
			"dispenser":    # lane B
				main.imitate.take_cup()


func hold_len(t: Dictionary) -> float:
	match t.kind:
		"read":
			var h := float(S.reads[t.id].hold)
			return h if main.game.iface else h * 1.5
		"probe":
			return 1.5
		"opener":
			return 0.9
		"device":
			return main.systems.device_hold(t.id)
		_:
			return 1.0


func item(id: String) -> Dictionary:
	for it in S.items:
		if it.id == id:
			return it
	return {}


func look(id: String) -> Dictionary:
	for l in S.looks:
		if l.id == id:
			return l
	for l in S.v2.looks:
		if l.id == id:
			return l
	return {}


# ------------------------------------------------------------------ reads
## Preconditions. Plays the hint and returns false when not met.
func check_pre(id: String) -> bool:
	var R: Dictionary = S.reads[id]
	if main.systems != null and id in main.Y.water.disturbed_reads and main.systems.disturbed():
		if cool.get("disturbed", 0.0) <= 0.0:
			cool["disturbed"] = 6.0
			main.hud.prompt(main.S.v2.devices.status.gauge_moving)
			main.runner.now(main.S.v2.systems.disturbed)
		return false
	for r in R.get("requires_reads", []):
		if not done[r]:
			hint(id + ":req", R.requires_hint)
			return false
	for k in R.get("needs", {}):
		if not needs_met.has(id + "." + k):
			hint(id + ":need", R.needs_hint)
			return false
	if R.has("count") and not counted.get(id, false):
		open_count(id)
		return false
	return true


func hint(key: String, steps: Array):
	if cool.get(key, 0.0) > 0.0:
		return
	cool[key] = 6.0
	main.runner.now(steps)


func finish_hold(t: Dictionary):
	match t.kind:
		"read":
			if main.game.iface:
				complete(t.id, false)
			else:
				open_mental(t.id)
		"probe":
			needs_met[t.id + ".temperature"] = "probe"
			main.sfx.cue("read")
			main.runner.now(S.reads[t.id].probe.result)
		"item":
			take(t.id)
		"opener":
			main.plant.open(t.id)
		"device":
			main.systems.device_act(t.id)
		"clamp":    # lane B
			main.listen.clamp(t.id)


func open_mental(id: String):
	var R: Dictionary = S.reads[id]
	var U: Dictionary = S.ui
	var lines := []
	for d in R.analog:
		lines.append(U.input_dials % [d.dial, str(d.value) if float(d.value) != int(d.value) else str(int(d.value)), d.unit])
	if R.has("needs") and R.needs.has("temperature"):
		var n: Dictionary = R.needs.temperature
		lines.append(U.input_dials % [R.name, str(int(n.value)), n.unit])
	lines.append(R.mental.prompt)
	lines.append(R.mental.raw + " = ? " + R.mental.unit)
	input_ctx = {"kind": "mental", "id": id, "title": S.interface.mental_title, "lines": lines}
	open_input()


func open_count(id: String):
	var Cn: Dictionary = S.reads[id].count
	input_ctx = {"kind": "count", "id": id, "title": S.ui.count_title, "lines": [Cn.prompt]}
	main.runner.now(Cn.hint)
	open_input()


func open_input():
	typed = ""
	main.player.frozen = true
	refresh_input(-1, S.ui.input_hint)


func refresh_input(ok: int, hint_text: String):
	main.hud.input_show(input_ctx.title, input_ctx.lines, typed, hint_text, ok)


## Keys while the numeric input is open. Returns true if consumed.
func input_key(k: int, unicode: int) -> bool:
	if input_ctx == null:
		return false
	if k == KEY_ESCAPE:
		close_input()
		return true
	if k == KEY_BACKSPACE:
		typed = typed.substr(0, maxi(0, typed.length() - 1))
		refresh_input(-1, S.ui.input_hint)
		return true
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		submit(typed)
		return true
	var ch := String.chr(unicode) if unicode > 0 else ""
	if ch in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "."] and typed.length() < 10:
		typed += ch
		refresh_input(-1, S.ui.input_hint)
		return true
	return true


func close_input():
	if input_ctx != null and input_ctx.kind == "gate":
		input_ctx = null
		main.hud.input_hide()
		main.finale.gate_cancel()
		return
	input_ctx = null
	main.hud.input_hide()
	main.player.frozen = false


func within(v: float, answer: float, tol_pct: float) -> bool:
	return absf(v - answer) <= absf(answer) * tol_pct / 100.0


## Submit an answer (keys or tests).
func submit(text: String):
	if input_ctx == null:
		return
	var v := text.to_float() if text.is_valid_float() else -1e9
	var ctx: Dictionary = input_ctx
	match ctx.kind:
		"count":
			var Cn: Dictionary = S.reads[ctx.id].count
			if text.is_valid_float() and int(round(v)) == int(Cn.answer):
				counted[ctx.id] = true
				close_input()
				main.sfx.cue("read")
			else:
				typed = ""
				refresh_input(0, S.interface.mental_wrong)
		"mental":
			var M: Dictionary = S.reads[ctx.id].mental
			if within(v, float(M.answer), float(M.tol_pct)):
				close_input()
				main.runner.now([["sys", S.interface.mental_right, 3]])
				complete(ctx.id, true)
			else:
				typed = ""
				refresh_input(0, S.interface.mental_wrong)
		"gate":
			main.gate_submit(v)


func complete(id: String, in_head: bool):
	if done[id]:
		return
	done[id] = true
	last_read = id
	if in_head:
		mental[id] = true
		main.set_flag("ch8_mental_reads", int(main.flags.get("ch8_mental_reads", 0)) + 1)
	else:
		logged[id] = true
		main.read_log.append({"id": id, "at": main.clock_minutes()})
	main.sfx.cue("read")
	var R: Dictionary = S.reads[id]
	for c in R.get("codex", []):
		main.codex_unlock(c)
	var steps := []
	for s in R.result:
		if in_head and s[0] == "data":
			continue
		steps.append(s)
	if all_fired and id == "water":
		main.show_ledger()
	if not all_fired and required_done():
		all_fired = true
		steps.append_array(S.all_read)
	main.runner.now(steps)
	main.checkpoint()
	main.refresh_objectives()


# ------------------------------------------------------------------ stack temperature by thermal
func stack_lock(dt: float):
	var th = main.thermal
	var a = main.aim
	if not th.on or a == null or (a.target != "stack_flue" and a.target != "stack"):
		lock_t = 0.0
		return
	if not th.in_span(a.T):
		if not over_hinted:
			over_hinted = true
			main.runner.now([S.thermal.hint_over, S.thermal.hint_wheel])
		return
	if needs_met.has("stack.temperature"):
		return
	lock_t += dt
	main.game.brain += 0.05 * dt
	if lock_t >= 1.0:
		needs_met["stack.temperature"] = "thermal_wide"
		main.sfx.cue("read")


# ------------------------------------------------------------------ looks, items
func do_look(id: String):
	var l := look(id)
	cool["look" + id] = 4.0
	looked[id] = true
	var steps := []
	var vars: Dictionary = main.look_vars(id)
	if l.has("lines"):
		var rows: Array = l.lines.map(func(x): return main.runner.fill(x, vars))
		main.hud.screen(l.label, rows)
		screen_on = id
		if id == "room_screen":
			main.on_schedule_seen()
	if l.has("text"):
		var txt: String = l.text
		if main.thermal.on and l.has("thermal_text"):
			txt = l.thermal_text
		steps.append(["sys", txt, 5])
		steps.append(["pause", 1.2])
	if l.has("yao"):
		steps.append(["yao", l.yao])
	if l.has("yao2"):
		steps.append(["yao", l.yao2])
	for o in l.get("o3", []):
		steps.append(["o3", o])
	for f in l.get("sets", {}):
		main.set_flag(f, l.sets[f])
	steps.append_array(main.plant.look_extra(id))
	steps.append_array(preload("res://scripts/schedule_sea.gd").look_steps(main, id))     # lane G: the sea row
	main.plant.on_look(id)
	if main.free_mode:
		main.runner.now(steps, vars)
		return
	if id == "rack_nameplate":
		needs_met["headcount.nameplate"] = "look"
	for c in l.get("codex", []):
		main.codex_unlock(c)
	main.runner.now(steps, vars)


func take(id: String):
	var it := item(id)
	for f in it.get("sets", {}):
		main.set_flag(f, it.sets[f])
	for c in it.get("codex", []):
		main.codex_unlock(c)
	main.give_item(id)
	main.sfx.cue("read")
	main.runner.now(it.take)


# ------------------------------------------------------------------ barks
func barks():
	var p: Vector3 = main.player.body.position
	for b in S.barks:
		if barked.get(b.id, false) and b.get("once", true):
			continue
		if b.has("requires_phase") and not main.phase_reached(b.requires_phase):
			continue
		var a: Vector3 = main.anchor(b.at)
		if Vector2(a.x - p.x, a.z - p.z).length() < float(b.r) and absf(a.y - p.y) < 4.0:
			barked[b.id] = true
			main.on_bark(b.id)
			# a phase change takes effect at once; the lines queue behind whatever is being said
			var rest := []
			for st in b.steps:
				if st[0] == "phase":
					main.set_phase(st[1])
				else:
					rest.append(st)
			main.runner.run(rest)
