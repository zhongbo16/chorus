extends Node
## The end of the chapter: Cheng Yao's lines that depend on the night, the console's numeric gate, the copies'
## lights, the exit phase (door signs, predictability readout, the care robot behind the committed door, thermal at
## the doors, walking through a door), the interlude, the end card and user://ch8_result.json.
## Words from story.json `dialogues.cheng`, `dialogues.console`, `exit`, `endcard`, `interface`.

const ReefText := preload("res://scripts/reef_text.gd")
const ScoreS := preload("res://scripts/interlude_score.gd")

var main
var S: Dictionary
var exit_on := false
var resolved = null           # resolve_exit result
var resolved_side := ""
var door_said := {}
var amber: Array = []         # instance indices turned amber
var amber_t := -1.0
var score = null
var result_path := "user://ch8_result.json"
var result_extra := {}         # 北岸 2.0: the cooling record (copies_heat_peak_c, copies_heat_seconds, pumps_stopped_count)
var result := {}


func setup(m):
	main = m
	S = m.S


func C():
	return main.reef.C


func sess() -> Dictionary:
	return main.reef.sess


## The night that reached the shore (the current one once she has landed).
func shore_night() -> int:
	var s: Dictionary = sess()
	for i in range(s.nights.size() - 1, -1, -1):
		if s.nights[i].status == "shore":
			return i
	return int(s.night.idx) if s.night != null else 0


# ------------------------------------------------------------------ Cheng Yao's variable lines
func dialogue_vars(id: String, node: String) -> Dictionary:
	var v := {"reg_time": main.flags.get("_reg_time", "")}
	if not S.dialogues.has(id) or not S.dialogues[id].nodes.has(node):
		return v
	var N: Dictionary = S.dialogues[id].nodes[node]
	if not N.has("vars"):
		return v
	for name in N.vars:
		var variants: Dictionary = N.vars[name]
		var pick := ""
		var n := 0
		match name:
			"open_line":
				var ni := shore_night()
				var delta: int = int(C().actual_minutes(sess(), ni)) - int(C().predicted_minutes(sess(), ni))
				pick = "late" if delta > 0 else ("early" if delta < 0 else "exact")
				n = absi(delta)
			"log_line":
				n = int(main.flags.get("ch8_mental_reads", 0))
				pick = "some_mental" if n > 0 else "all_logged"
		if variants.has(pick):
			v[name] = main.runner.fill(variants[pick], {"n": str(n)})
	return v


# ------------------------------------------------------------------ console gate
var gate_node := {}
var gate_vars := {}

func open_gate(N: Dictionary, vars: Dictionary):
	gate_node = N
	gate_vars = vars
	main.interact.input_ctx = {"kind": "gate", "id": "console", "title": S.dialogues.console.who, "lines": [N.input.prompt]}
	main.interact.open_input()


func gate_submit(v: float):
	var I: Dictionary = gate_node.input
	if main.interact.within(v, float(I.answer), float(I.tol_pct)):
		main.interact.input_ctx = null
		main.hud.input_hide()
		main.player.frozen = true
		main.runner.now(I.right, gate_vars, func(): main.dialogue.go(gate_node.get("next", "end")))
	else:
		main.interact.typed = ""
		main.interact.refresh_input(0, "")
		main.runner.now(I.wrong, gate_vars)


func gate_cancel():
	main.dialogue.abort()
	main.player.frozen = false


# ------------------------------------------------------------------ the copies' lights
## ["copies_amber", 2112]: exactly that many of the 5,000 lights turn amber, spread over every tier, in ~2 s.
func lights(args: Array):
	if args.is_empty() or args[0] != "copies_amber":
		return
	var n := int(args[1])
	var total: int = main.world.hall_light_count
	var idx := range(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2112
	for i in range(total - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = idx[i]
		idx[i] = idx[j]
		idx[j] = t
	amber = idx.slice(0, n)
	amber_t = 0.0
	main.sfx.cue("ledger")


var amber_done := 0

## How many lights have turned amber (tracked here: a headless run has no real MultiMesh colour buffer).
func amber_count() -> int:
	return amber_done


# ------------------------------------------------------------------ exit phase
func on_phase(p: String):
	if p == "exit" and not exit_on:
		start_exit()


func start_exit():
	exit_on = true
	var ex = sess().get("exit")
	if ex == null:
		# she reached the hall without passing the compute door trigger (a jump): write the last step now
		var bonus := 0.10 if main.flags.get("ch8_registered", false) else 0.0
		C().commit_exit(sess(), int(main.clock_minutes()), bonus)
		ex = sess().exit
	var E: Dictionary = S.exit
	main.world.exit_doors.L.sign.text = E.signs.left + "\n" + E.signs.station
	main.world.exit_doors.R.sign.text = E.signs.right + "\n" + E.signs.station
	for side in ["L", "R"]:
		var d: Dictionary = main.world.exit_doors[side]
		d.sign.visible = true
		var warm: bool = ex.robot and ex.side == side
		for g in d.gaps:
			g.set_meta("temp", 37.0 if warm else 27.0)
			main.thermal.set_temp(g, 37.0 if warm else 27.0)
	main.robots.care_at(ex.side if ex.robot else null, false)


func predict_text() -> String:
	return main.runner.fill(S.exit.hud, {"rate_text": main.predict.rate_text() if main.predict != null else ReefText.rate_text(C(), sess().log)})    # lane E: reef + plant


func update(dt: float):
	if amber_t >= 0.0:
		amber_t += dt
		var mm: MultiMesh = main.world.hall_lights.multimesh
		var k := clampf(amber_t / 2.0, 0.0, 1.0)
		var upto := int(amber.size() * k)
		for i in upto:
			mm.set_instance_color(amber[i], Color(1.0, 0.42, 0.04))
		amber_done = upto
		if k >= 1.0:
			amber_t = -1.0
	if not exit_on or resolved != null:
		return
	var p: Vector3 = main.player.body.position
	# doors open as she comes near; walking into a vestibule is walking through that door
	for side in ["L", "R"]:
		var d: Dictionary = main.world.exit_doors[side]
		var dp: Vector3 = d.pos
		main.world.set_exit_open(side, Vector2(p.x - dp.x, p.z - dp.z).length() < 2.6)
		var T: Dictionary = main.L.exits[side].trigger
		if p.x > T.min[0] and p.x < T.max[0] and p.z > T.min[2] and p.z < T.max[2]:
			resolve(side)
			return
	# thermal at a door, narrow span
	var a = main.aim
	if main.thermal.on and a != null and String(a.target).begins_with("exit_") and main.thermal.span().id == "narrow":
		var side: String = String(a.target).substr(5)
		if not door_said.has(side):
			door_said[side] = true
			var ex: Dictionary = sess().exit
			var warm: bool = ex.robot and ex.side == side
			main.runner.now([["sys", S.exit.thermal_robot if warm else S.exit.thermal_empty, 4]])
			if warm:
				main.codex_event("exit_robot_seen")


func resolve(side: String):
	var ex: Dictionary = sess().exit
	resolved = C().resolve_exit(sess(), side)
	resolved_side = side
	main.player.frozen = true
	main.hud.predict(predict_text())
	var steps: Array
	var vars := {}
	if resolved.caught:
		main.robots.care_at(side, true)
		main.codex_event("exit_caught")
		vars.basis_lines = "\n".join(ReefText.basis_lines(C(), sess(), ex))
		steps = []
		for st in S.exit.caught:
			if st[0] == "npc" and st[2] == "{basis_lines}":
				for l in ReefText.basis_lines(C(), sess(), ex):
					steps.append(["npc", st[1], l])
			else:
				steps.append(st)
	elif ex.robot:
		steps = S.exit.escaped.duplicate()
	else:
		steps = S.exit.escaped_unguarded.duplicate()
	if main.predict != null:
		steps.append_array(main.predict.on_exit_door())    # lane E
	steps.append_array(S.exit.then)
	main.runner.now(steps, vars)


# ------------------------------------------------------------------ interlude, end
func interlude():
	main.runner.blocked = true
	score = ScoreS.new()
	main.add_child(score)
	score.start(main, score_data(), func():
		score.queue_free()
		score = null
		main.runner.blocked = false)
	if main.predict != null:
		main.predict.add_staff(score)    # lane E: the plant staff


## The real record of the night that reached the shore, plus the exit step.
func score_data() -> Dictionary:
	var ni := shore_night()
	var entries := []
	for m in sess().log:
		if m.get("night") != null and int(m.night) == ni:
			entries.append(m)
	var N: Dictionary = sess().nights[ni]
	var r: Dictionary = C().match_rate(entries)
	return {"entries": entries, "night": N, "n": int(r.n), "k": int(r.k),
		"t_start": C().hm(int(entries[0].t0)) if entries.size() > 0 else "", "t_end": C().hm(int(N.t))}


func end_card():
	main.game.state = "end"
	main.set_phase("end")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var E: Dictionary = S.endcard
	var lines := [[E.sub, 16, Color("ffd9a8")], [E.title, 34], ["", 4]]
	for b in E.body:
		lines.append([b, 18])
	lines.append([E.dim, 15, Color(0.6, 0.64, 0.68)])
	lines.append(["", 10])
	lines.append([E.button, 18, Color("8fe6ff")])
	main.hud.card(lines)
	write_result()


func write_result():
	var s: Dictionary = sess()
	var r: Dictionary = C().match_rate(s.log)
	var ex = s.get("exit")
	var flags := {}
	for k in main.flags:
		if not String(k).begins_with("_"):
			flags[k] = main.flags[k]
	result = {
		"chapter": "ch8", "flags": flags,
		"nights": s.nights.map(func(n): return {"date": n.date, "status": n.status, "t": n.t, "catches": n.catches, "waves": n.waves, "seen": n.seen}),
		"match": {"n": r.n, "k": r.k},
		"pre_answers": {"n": main.dialogue.pre_n, "k": main.dialogue.pre_hits},
		"mental_reads": int(main.flags.get("ch8_mental_reads", 0)),
		"logged_reads": main.interact.logged.keys(),
		"exit": {"side": ex.side if ex != null else null, "conf": ex.conf if ex != null else null, "robot": ex.robot if ex != null else null,
			"walked": resolved_side, "caught": resolved.caught if resolved != null else null},
		"codex": main.codex.keys(),
	}
	for k in result_extra:
		result[k] = result_extra[k]
	if main.predict != null:
		main.predict.result_into(result)    # lane E: the plant log
	var f := FileAccess.open(result_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(result, "  "))
		f.close()
	print("Result written to ", ProjectSettings.globalize_path(result_path))
