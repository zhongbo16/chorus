extends Node3D
## 齐声 CHORUS · chapter host. Loads res://chapters/<id>/story.json and layout.json (default ch8, `-- --chapter=<id>`),
## builds the world and the modules, owns state (phase, flags, codex, checkpoint, clock), input and the loop.
## House style from the author's quay.gd: no class_name, preload consts, one node tree built in code.
## `-- --test` (headless) runs tests/test_ch8.gd; `-- --shots=<dir>` runs the screenshot tour (scripts/tour.gd).

const PlayerS := preload("res://scripts/player.gd")
const LayoutS := preload("res://scripts/layout.gd")
const HudS := preload("res://scripts/hud.gd")
const ThermalS := preload("res://scripts/thermal.gd")
const RunnerS := preload("res://scripts/script_runner.gd")
const DialogueS := preload("res://scripts/dialogue.gd")
const InteractS := preload("res://scripts/interact.gd")
const ReefS := preload("res://scripts/reef.gd")
const RobotsS := preload("res://scripts/robots.gd")
const SfxS := preload("res://scripts/sfx.gd")
const ReefText := preload("res://scripts/reef_text.gd")
const FinaleS := preload("res://scripts/finale.gd")
const CodexS := preload("res://scripts/codex.gd")
const JumpS := preload("res://scripts/jump.gd")
const MapS := preload("res://scripts/map.gd")
const PlantS := preload("res://scripts/plant.gd")
const BotsS := preload("res://scripts/bots.gd")
const SystemsS := preload("res://scripts/systems.gd")
const TerminalS := preload("res://scripts/terminal.gd")   # 6B2 lane A
const SignsS := preload("res://scripts/signs.gd")         # 6B2 lane A
const ListenS := preload("res://scripts/listen.gd")      # lane B: the clamp meter
const ImitateS := preload("res://scripts/imitate.gd")    # lane B: the beacon and the paper cup
const RoofS := preload("res://scripts/roof.gd")          # lane F: Cheng on the roof, the copies remember
const LeadS := preload("res://scripts/lead.gd")          # lane F: the care worker walks a visitor back
const GlowS := preload("res://scripts/glow.gd")          # lane F: steam white-out, self-lit things on the sections
const PredictS := preload("res://scripts/predict.gd")    # lane E: the plant predictor wired
const EscortS := preload("res://scripts/escort.gd")      # 6B2 lane C: the guide's tour
const CrabsS := preload("res://scripts/crabs.gd")        # 6B2 lane C: the new crabs in the intake channel

const PHASES := ["reef", "shore", "plant", "rehearsal", "console", "exit", "end"]

var chapter_id := "ch8"
var S: Dictionary
var L: Dictionary
var player
var world
var hud
var thermal
var runner
var dialogue
var interact
var reef
var robots
var sfx
var finale
var map
var plant
var bots
var systems
var terminal                  # 6B2 lane A: the ticket terminal
var signs                     # 6B2 lane A: the marker signs, verify_sign, the v7 crab
var ticket_log: Array = []    # 6B2 lane A: every ticket she submitted {t, clock, object, action, reason, window, id, priority, terminal}
var listen                      # lane B
var imitate                     # lane B
var roof                        # lane F
var lead                        # lane F
var glow                        # lane F
var predict                     # lane E
var escort                      # 6B2 lane C
var crabs                       # 6B2 lane C
var Y: Dictionary               # chapters/ch8/systems.json: every rule number of step B
var clock_bonus_s := 0.0        # time the care workers cost her (return_visitor)
var free_mode := false        # 创造模式 (sightseeing): no clock, no tide, no failure, nothing written
var codex_ui
var jump
var env: Environment

var game := {"state": "title", "iface": true, "brain": 0.0, "lockout": false, "t": 0.0}
var flags := {}
var phase := "reef"
var codex := {}               # id -> true
var items := {}
var read_log: Array = []      # logged reads [{id, at}]
var saved := {}               # checkpoint: flags, reads, position
var aim = null
var heating := false
var aim_frame := 0
var look_skip := 0
var show_fps := true
var best := true
var begun := false
var testing := false
var touring := false
var land_t := 0.0             # core minutes at landing
var plant_s := 0.0            # seconds since landing
var menu_mouse := false
var occluders: Array[AABB] = []


func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chapter="):
			chapter_id = a.substr(10)
	S = JSON.parse_string(FileAccess.get_file_as_string("res://chapters/%s/story.json" % chapter_id))
	L = JSON.parse_string(FileAccess.get_file_as_string("res://chapters/%s/layout.json" % chapter_id))
	Y = JSON.parse_string(FileAccess.get_file_as_string("res://chapters/%s/systems.json" % chapter_id))
	testing = "--test" in OS.get_cmdline_user_args()
	for k in S.flags:
		flags[k] = S.flags[k]
	player = PlayerS.new()
	add_child(player)
	sfx = SfxS.new()
	add_child(sfx)
	sfx.cues["commit"] = sfx.notes([[196.0, 0.5]], 0.25)
	sfx.ch8_setup()
	sfx.cues["wave"] = sfx.notes([[[110.0, 164.8], 1.4]], 0.2)
	var post := CanvasLayer.new()
	post.layer = 1
	var pr := ColorRect.new()
	pr.set_anchors_preset(Control.PRESET_FULL_RECT)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/post.gdshader")
	pr.material = pm
	post.add_child(pr)
	add_child(post)
	hud = HudS.new()
	add_child(hud)
	runner = RunnerS.new()
	add_child(runner)
	runner.setup(self)
	world = LayoutS.new()
	add_child(world)
	world.setup(self)
	env = world.env
	occluders = world.occluders
	plant = PlantS.new()
	add_child(plant)
	plant.setup(self)
	robots = RobotsS.new()
	add_child(robots)
	robots.setup(self)
	systems = SystemsS.new()
	bots = BotsS.new()
	add_child(bots)
	bots.setup(self)
	add_child(systems)
	systems.setup(self)
	terminal = TerminalS.new()     # 6B2 lane A
	add_child(terminal)
	terminal.setup(self)
	signs = SignsS.new()
	add_child(signs)
	signs.setup(self)
	listen = ListenS.new(); add_child(listen); listen.setup(self)        # lane B
	imitate = ImitateS.new(); add_child(imitate); imitate.setup(self)    # lane B
	predict = PredictS.new(); add_child(predict); predict.setup(self)    # lane E (before glow: its printed slips are self-lit things too)
	roof = RoofS.new(); add_child(roof); roof.setup(self)                # lane F
	lead = LeadS.new(); add_child(lead); lead.setup(self)
	glow = GlowS.new(); add_child(glow); glow.setup(self)
	escort = EscortS.new(); add_child(escort); escort.setup(self)      # 6B2 lane C
	crabs = CrabsS.new(); add_child(crabs); crabs.setup(self)
	thermal = ThermalS.new()       # after the world and robots, so every mesh gets its temperature
	add_child(thermal)
	thermal.setup(self)
	dialogue = DialogueS.new()
	add_child(dialogue)
	dialogue.setup(self)
	interact = InteractS.new()
	add_child(interact)
	interact.setup(self)
	reef = ReefS.new()
	add_child(reef)
	reef.setup(self)
	finale = FinaleS.new()
	add_child(finale)
	finale.setup(self)
	codex_ui = CodexS.new()
	add_child(codex_ui)
	codex_ui.setup(self)
	jump = JumpS.new()
	add_child(jump)
	jump.setup(self)
	map = MapS.new()
	add_child(map)
	map.setup(self)
	for c in S.codex.unlock_on_start:
		codex[c] = true
	var sp := anchor(S.spawn.at)
	player.place(sp, 0.0)
	world.snap_mood(sp)
	set_iface(true)
	refresh_objectives()
	quality(true)
	if DisplayServer.get_name() == "headless":
		if testing:
			var style_run := false
			var v2_run := false
			for a in OS.get_cmdline_user_args():
				style_run = style_run or a.begins_with("--style=")
				v2_run = v2_run or a.begins_with("--v2=")
			var lane := ""     # 6B2 lanes: --v2=<mode> runs tests/test_<mode>.gd when that file exists
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--v2=") and FileAccess.file_exists("res://tests/test_%s.gd" % a.substr(5)):
					lane = "res://tests/test_%s.gd" % a.substr(5)
			var TS = load(lane if lane != "" else "res://tests/test_v2.gd" if v2_run else ("res://tests/test_styles.gd" if style_run else "res://tests/test_ch8.gd"))
			if TS == null or not TS.can_instantiate():
				print("FAIL test_harness: tests/test_ch8.gd does not load")
				get_tree().quit(1)
				return
			var T = TS.new()
			add_child(T)
			T.run(self)
		return
	fit_window()
	title_card()
	if get_tree().has_meta("ch8_free"):
		get_tree().remove_meta("ch8_free")
		start_free()
	for a in OS.get_cmdline_user_args():
		if a == "--free":
			start_free()
		if a.begins_with("--goto="):
			if not free_mode:
				start_game()
			jump.go(a.substr(7))
		if a.begins_with("--shots="):
			var tour = load("res://scripts/tour.gd").new()
			add_child(tour)
			tour.run(self, a.substr(8))


# ======================================================================== lookups
## The zone at a point (the last zone box containing it, as world.update_zone does). probe: lift a floor point a little.
func world_zone(p: Vector3, probe := false) -> String:
	var q := p + (Vector3(0, 0.3, 0) if probe else Vector3.ZERO)
	var z := ""
	for zz in L.zones:
		if q.x >= zz.min[0] and q.x <= zz.max[0] and q.y >= zz.min[1] and q.y <= zz.max[1] and q.z >= zz.min[2] and q.z <= zz.max[2]:
			z = zz.id
	return z

## The top-left place line follows the body (flying, jumps, both modes): clock · the zone she is in · rain.
func place_clock(clock: String) -> String:
	var z: String = world.zone
	if z != "" and S.v2.zones.has(z):
		return S.v2x.ui.place_clock % [clock, S.v2.zones[z]]
	return (S.ui.reef_clock if not reef.landed else S.ui.plant_clock) % clock

func anchor(id: String) -> Vector3:
	var a = L.anchors.get(id)
	if a == null:
		push_error("no anchor " + id)
		return Vector3.ZERO
	return Vector3(a[0], a[1], a[2])

func path_data(f: int, side: String) -> Dictionary:
	return L.reef.paths[f * 2 + (0 if side == "L" else 1)]

func is_robot_name(who: String) -> bool:
	return who in [S.reef.intercept.who, S.dialogues.crab.who, S.dialogues.guide.who, robots.dog.rname, S.exit.caught[0][1]]

func phase_reached(p: String) -> bool:
	return PHASES.find(phase) >= PHASES.find(p)


# ======================================================================== window, quality
func fit_window():
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var w := int(usable.size.x * 0.9)
	var h := int(w * 9.0 / 16.0)
	if h > int(usable.size.y * 0.9):
		h = int(usable.size.y * 0.9)
		w = int(h * 16.0 / 9.0)
	if w > 0 and h > 0 and not touring:
		DisplayServer.window_set_size(Vector2i(w, h))
		DisplayServer.window_set_position(usable.position + (usable.size - Vector2i(w, h)) / 2)

func quality(high: bool):
	if thermal and thermal.on:
		return
	best = high
	world.quality(high)
	var vw := maxf(1.0, get_viewport().get_visible_rect().size.x)
	var win_w := float(DisplayServer.window_get_size().x) if DisplayServer.get_name() != "headless" else vw
	var base := clampf(1700.0 / maxf(win_w, 1.0), 0.5, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if base < 0.99 or not high else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = base if high else base * 0.75

func set_weather_visible(v: bool):
	world.rain.visible = v and world.cur_mood.get("rain", true)
	for s in world.steams:
		s.visible = v


# ======================================================================== states
func title_card():
	game.state = "title"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var T: Dictionary = S.title
	var lines := [["%s  %s" % [T.logo, T.logo_en], 52, Color("f1efe6")], [T.sub, 18, Color("ffd9a8")], ["", 6]]
	for b in T.body:
		lines.append([b, 18])
	lines.append(["", 10])
	lines.append([T.start, 22, Color("8fe6ff")])
	lines.append([T.controls, 13, Color(0.7, 0.74, 0.78)])
	lines.append([S.ui.free_hint, 14, Color(0.62, 0.78, 0.7)])
	hud.card(lines)

func capture():
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not menu_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		look_skip = 3

func start_game():
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()
	if not begun:
		begun = true
		reef.start_night()
		hud.reef_show(true)
		runner.run(S.intro)

## 创造模式 (sightseeing): walk or fly around the world. The reef is fully exposed and never sinks, nobody stops her, robots
## are passive, all doors open; nothing is written (flags, checkpoint, result). Leaving goes back to the title card.
func start_free():
	free_mode = true
	begun = true
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()
	hud.reef_show(false)
	hud.banner(S.ui.free_tag)
	robots.sightseeing()
	for side in ["L", "R"]:
		world.set_exit_open(side, true)
	world.set_tide(0, false)
	world.set_work_light(true)

func leave_free():
	get_tree().reload_current_scene()

func pause():
	game.state = "paused"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sfx.suspend()
	hud.card([[S.ui.pause_title, 40], [S.ui.pause_hint, 17, Color("8fe6ff")], ["", 20], [S.ui.debug_title, 13, Color(0.55, 0.6, 0.65)]])
	var fb := Button.new()
	fb.text = S.ui.free_leave if free_mode else S.ui.free_button
	fb.focus_mode = Control.FOCUS_NONE
	fb.add_theme_font_size_override("font_size", int(14 * hud.UI))
	fb.pressed.connect(func():
		if free_mode:
			leave_free()
		else:
			start_free_from_play())
	hud.card_box.add_child(fb)
	if free_mode:
		for lay in [1, 0, -1]:
			var lrow := HBoxContainer.new()
			lrow.alignment = BoxContainer.ALIGNMENT_CENTER
			lrow.add_theme_constant_override("separation", 6)
			hud.card_box.add_child(lrow)
			var lab := Label.new()
			lab.text = S.v2.layers[str(lay)]
			lab.add_theme_font_size_override("font_size", int(13 * hud.UI))
			lab.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
			lrow.add_child(lab)
			for n in L.graph.nodes:
				if int(n.layer) != lay or n.id in ["seawall", "reef"]:
					continue
				var zb := Button.new()
				zb.text = S.v2.zones[n.id]
				zb.focus_mode = Control.FOCUS_NONE
				zb.add_theme_font_size_override("font_size", int(12 * hud.UI))
				var zid: String = n.id
				zb.pressed.connect(func():
					resume()
					jump.go_zone(zid))
				lrow.add_child(zb)
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	hud.card_box.add_child(row)
	for z in jump.ZONES:
		var b := Button.new()
		b.text = S.ui.jumps[z]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", int(14 * hud.UI))
		var zone: String = z
		b.pressed.connect(func():
			resume()
			jump.go(zone))
		row.add_child(b)

## From the pause menu in a running game: the chapter is abandoned and the same scene restarts in sightseeing mode.
func start_free_from_play():
	get_tree().set_meta("ch8_free", true)
	get_tree().reload_current_scene()

func resume():
	hud.hide_card()
	game.state = "play"
	capture()
	sfx.start()

## Failure: the warm card. Reef failures start another night; the plant's starts from the last read.
var fail_kind := ""
func fail(kind: String):
	game.state = "fail"
	fail_kind = kind
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.prompt("")
	hud.progress(-1.0)
	hud.menu_hide()
	dialogue.abort()
	runner.clear()
	sfx.hold_tone(-1.0)
	sfx.cue("fail")
	set_thermal(false)
	var F: Dictionary = S.fail[kind]
	var lines := [[F.title, 40], ["", 4]]
	for b in F.body:
		lines.append([b, 19])
	if F.quote != "":
		lines.append(["", 4])
		lines.append([F.quote, 17, Color(0.4, 0.38, 0.35)])
	lines.append(["", 14])
	lines.append([F.retry + S.ui.click_suffix, 17, Color(0.25, 0.45, 0.55)])
	hud.card(lines, true)

func retry():
	hud.hide_card()
	hud.clear_subs()
	game.brain = 0.0
	game.lockout = false
	set_thermal(false)
	set_iface(true)
	if fail_kind in ["tide", "seen", "predicted"]:
		reef.retry()
	else:
		restore_checkpoint()
	game.state = "play"
	capture()
	sfx.start()

func end_chapter():
	finale.end_card()

func interlude():
	finale.interlude()

func roam():
	hud.hide_card()
	game.state = "play"
	player.frozen = false
	capture()


# ======================================================================== interface, thermal, brain
func set_iface(on: bool):
	game.iface = on
	hud.set_online(on)
	if not on:
		set_thermal(false)

func toggle_iface():
	if game.iface:
		set_iface(false)
		sfx.cue("off")
	elif game.lockout:
		pass
	else:
		set_iface(true)
		sfx.cue("on")

func set_thermal(on: bool):
	if on == thermal.on:
		return
	if on:
		thermal.enable()
	else:
		thermal.disable()
		world.snap_mood(player.body.position)
	aim = null
	for n in get_tree().get_nodes_in_group("thermal_only"):
		n.visible = on
	hud.set_thermal(on, S.ui.thermal_tag % thermal.span().name)
	reef.on_thermal(on)

func cycle_span(d: int):
	thermal.cycle(d)
	hud.set_thermal(true, S.ui.thermal_tag % thermal.span().name)
	if not interact.wheel_hinted:
		interact.wheel_hinted = true

func overheat():
	game.lockout = true
	set_iface(false)
	sfx.cue("overheat")
	hud.overheat_flash()
	hud.say("", S.ui.overheat, "sys", 6.0)


# ======================================================================== story callbacks
func runtime_vars() -> Dictionary:
	var C = reef.C
	var sess: Dictionary = reef.sess
	var v := {"rate_text": C.rate_text(C.match_rate(sess.log)), "reg_time": flags.get("_reg_time", "")}
	if sess.night != null:
		v.night_date = sess.night.date
	if sess.get("exit") != null:
		v.exit_side = ReefText.side_name(sess.exit.side) if sess.exit.side != null else ""
		v.exit_conf = "%.2f" % float(sess.exit.conf)
	v.n = flags.get("_n", "")
	return v

func set_phase(p: String):
	if PHASES.find(p) < 0:
		push_warning("unknown phase " + p)
	phase = p
	refresh_objectives()
	checkpoint()
	finale.on_phase(p)

func set_flag(k: String, v):
	if free_mode:
		return
	flags[k] = v

## The codex list: the chapter's entries, then 北岸 2.0's (v2.codex_add and the mother's marks).
func codex_entries() -> Array:
	var out: Array = S.codex.entries.duplicate()
	out.append_array(S.v2.codex_add)
	out.append_array(S.v2.get("codex_add_c", []))    # lane E (step C entries)
	var mc: Dictionary = S.v2.marks.codex.duplicate()
	out.append(mc)
	return out

func codex_unlock(id: String):
	if not codex.has(id):
		codex[id] = true
		if codex_ui:
			codex_ui.on_unlock(id)

func codex_event(ev: String):
	for c in S.codex.events.get(ev, []):
		codex_unlock(c)

func give_item(id: String):
	items[id] = true
	if id == "probe":
		var n: Node = world.find_child("probe", true, false)
		if n:
			n.visible = false

func lights_cmd(args: Array):
	finale.lights(args)

func show_ledger():
	var extra := []
	if interact.done.get("water", false):
		extra.append(S.reads.water.ledger_row)
	hud.ledger(S.ledger, extra)

func refresh_objectives():
	var list := []
	match phase:
		"reef":
			list.append([S.objectives.reef, false])
		"shore":
			list.append([S.objectives.shore, false])
		"plant", "rehearsal", "console", "exit", "end":
			for k in S.reads:
				list.append([S.reads[k].objective, interact.done[k]])
			if phase_reached("rehearsal"):
				list.append([S.objectives.rehearsal, phase_reached("exit")])
			if phase_reached("exit"):
				list.append([S.objectives.exit, phase == "end"])
	hud.objectives(S.objectives.plant if phase_reached("plant") else S.title.sub, list)

func clock_minutes() -> float:
	if not reef.landed:
		return reef.disp_t
	return land_t + (plant_s + clock_bonus_s) / 60.0

func on_landed():
	land_t = float(reef.sess.night.t)
	plant_s = 0.0
	checkpoint()

func on_bark(id: String):
	if id == "b_compute" and reef.sess.get("exit") == null:
		var bonus := 0.10 if flags.get("ch8_registered", false) else 0.0
		reef.C.commit_exit(reef.sess, int(clock_minutes()), bonus)
		plant.commits += 1
		update_schedule()

func on_schedule_seen():
	update_schedule()

func update_schedule():
	var l: Dictionary = {}
	for x in S.looks:
		if x.id == "room_screen":
			l = x
	var rows := []
	for r in l.lines:
		rows.append(runner.fill(r, look_vars("room_screen")))
	rows = predict.schedule_rows(rows)    # lane E
	world.set_schedule(roof.schedule_rows(rows))    # lane F

func look_vars(id: String) -> Dictionary:
	var v := {}
	if id == "tide_gauge":
		v.n = str(maxi(0, reef.tide_level))
	if id == "room_screen":
		var l: Dictionary = {}
		for x in S.looks:
			if x.id == "room_screen":
				l = x
		var ex = reef.sess.get("exit")
		var key := "none"
		if ex != null and ex.side != null:
			key = "robot" if ex.robot else "no_robot"
		v.exit_line = runner.fill(l.exit_line[key], runtime_vars())
	return v

func dialogue_vars(id: String, node: String) -> Dictionary:
	var v: Dictionary = finale.dialogue_vars(id, node)
	v.merge(roof.vars())    # lane F: heat, tickets, signs, slips, rack temperature
	return v

func on_dialogue_start(_id: String):
	player.frozen = true

func on_dialogue_end(id: String):
	player.frozen = false
	if id == "crab":
		robots.crab_follow(flags.ch8_crab == "v7")
		if flags.ch8_crab == "human":
			robots.crab_mode = "hold"

func on_option(id: String, _node: String, o: Dictionary):
	if id == "guide" and o.id == "yes":
		flags["_reg_time"] = reef.C.hm(int(clock_minutes()))
	escort.on_option(id, o)    # 6B2 lane C: the tour option

func talk(id: String):
	if dialogue.busy():
		return
	dialogue.start(id)

func open_input_gate(_id: String, N: Dictionary, vars: Dictionary):
	finale.open_gate(N, vars)

func gate_submit(v: float):
	finale.gate_submit(v)

func release_mouse_for_menu(on: bool):
	menu_mouse = on
	if DisplayServer.get_name() == "headless":
		return
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif game.state == "play":
		capture()


# ======================================================================== checkpoints
func checkpoint():
	if free_mode:
		return
	if phase == "reef":
		return
	saved = {"flags": flags.duplicate(true), "last": interact.last_read, "phase": phase, "spot": ""}
	if DisplayServer.get_name() != "headless" or testing:
		var f := FileAccess.open("user://ch8_save.json", FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(saved))

## The v7 pump house: entering it saves; a retry after a later failure puts her back there while it is the latest save.
func checkpoint_at(spot: String):
	checkpoint()
	if not saved.is_empty():
		saved.spot = spot

func restore_checkpoint():
	robots.reset()
	if str(saved.get("spot", "")) != "":
		var q: Vector3 = anchor(saved.spot)
		player.place(q, 0.0)
		player.face(q + Vector3(0, 1.5, -5))
		world.snap_mood(player.body.position)
		robots.grace = 3.0
		return
	var id: String = interact.last_read
	var p: Vector3 = anchor((id + "_stand") if id != "" else "plant_entry")
	var look_at: Vector3 = anchor(S.reads[id].at) if id != "" else p + Vector3(0, 1.6, -5)
	player.place(p, 0.0)
	player.face(look_at)
	world.snap_mood(player.body.position)
	robots.grace = 3.0

## A free spot about 2 m in front of a read anchor (toward open floor).
func respawn_near(a: Vector3) -> Vector3:
	for d in [Vector3(0, 0, 2), Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, -2)]:
		var q: Vector3 = Vector3(a.x, float(L.meta.ground_y) + 0.9, a.z) + d
		var blocked := false
		for b in world.colliders:
			if b.grow(0.35).has_point(q):
				blocked = true
				break
		if not blocked:
			return q
	return a + Vector3(0, 0, 2)


# ======================================================================== robot callbacks
func robot_line(r, k: String):
	var Ln = S.robots.lines.get(r.type)
	if Ln == null or not Ln.has(k):
		return
	runner.line("npc", r.rname, Ln[k], "robot")
	r.line_t = 3.0
	if k == "engage":
		sfx.cue("engage")

func on_robot_seen(r):
	if r.type == "dog":
		codex_event("dog_visitor" if flags.get("ch8_registered", false) else "dog_seen")

func segment_blocked(a: Vector3, b: Vector3) -> bool:
	for box in occluders:
		if box.intersects_segment(a, b) != null:
			return true
	return false


# ======================================================================== input
func _input(e):
	if e is InputEventMouseMotion and game.state == "play" and player.mantle_t < 0.0 and not menu_mouse:
		if (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0) and look_skip <= 0 and e.relative.length() < 250.0:
			player.look(e.relative)
	if e is InputEventMouseButton and e.pressed:
		if game.state == "play" and thermal.on and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			cycle_span(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and not menu_mouse:
			if game.state == "paused" and get_viewport().gui_get_hovered_control() is Button:
				return
			match game.state:
				"title": start_game()
				"paused": resume()
				"play": capture()
				"fail": retry()
				"end": roam()
	if e is InputEventKey and e.pressed and not e.echo:
		key(e.keycode, e.unicode)

func key(k: int, unicode := 0):
	match game.state:
		"play":
			if codex_ui.key(k):
				return
			if terminal.key(k) or signs.key(k):     # 6B2 lane A
				return
			if interact.input_key(k, unicode):
				return
			if dialogue.key(k):
				return
			if k == KEY_TAB:
				codex_ui.toggle()
				return
			match k:
				KEY_ESCAPE:
					if hud.note_p.visible:
						hud.notebook_hide()
					else:
						pause()
				KEY_Q: toggle_iface()
				KEY_T:
					if game.iface:
						set_thermal(not thermal.on)
						sfx.cue("thermal")
					else:
						hud.say("", S.ui.need_online, "sys", 2.5)
				KEY_N: toggle_notebook()
				KEY_SPACE:
					if not player.flying:
						player.jump()
				KEY_M: map.toggle()
				KEY_J:
					if free_mode:
						systems.toggle_queue()
				KEY_PAGEUP, KEY_PAGEDOWN:
					if map.open:
						map.shift_layer(1 if k == KEY_PAGEUP else -1)
				KEY_F:
					if free_mode:
						player.set_flying(not player.flying)
				KEY_L:
					if free_mode and not thermal.on:
						world.set_work_light(not world.work_light)
						hud.say("", S.ui.free_light_on if world.work_light else S.ui.free_light_off, "sys", 3.0)
				KEY_G: quality(not best)
				KEY_P: snap()
				KEY_F3: show_fps = not show_fps
				KEY_F11:
					var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		"title":
			if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				start_game()
			elif k == KEY_F:
				start_free()
		"paused":
			if k in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
				resume()
		"fail":
			if k == KEY_R:
				retry()
		"end":
			if k in [KEY_ENTER, KEY_KP_ENTER]:
				roam()

func toggle_notebook():
	if hud.note_p.visible:
		hud.notebook_hide()
		return
	var blocks: Array = reef.notebook_blocks()
	blocks.append_array(predict.notebook_blocks())    # lane E: 预演页
	blocks.append([S.ui.notebook_close, Color(0.5, 0.45, 0.4)])
	hud.notebook(S.reef.notebook.title, blocks)

## Quit after the audio server has let go of every playback (avoids leaked AudioStreamPlayback objects).
func quit_clean(code := 0):
	sfx.shutdown()
	for i in 3:
		await get_tree().process_frame
	get_tree().quit(code)

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		sfx.shutdown()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game.state == "play" and DisplayServer.get_name() != "headless" and not touring:
		pause()


# ======================================================================== loop
func _physics_process(dt: float):
	if look_skip > 0:
		look_skip -= 1
	world.tick(game.t)
	if game.state != "play":
		return
	var B: Dictionary = S.brain
	game.t += dt
	heating = false
	player.move(dt)
	world.update_zone(player.body.position, dt)
	world.tick_door(player.body.position, dt)
	if reef.landed:
		world.tick_pillow(dt)
	var sp: Vector3 = anchor("stack_top")
	sfx.ambience(world.zone, Vector2(player.body.position.x - sp.x, player.body.position.z - sp.z).length(), dt)
	sfx.blip_cool = maxf(0.0, sfx.blip_cool - dt)
	world.rain.position = player.body.position + Vector3.UP * 10
	if reef.landed:
		plant_s += dt
	robots.tick(dt, not dialogue.busy() and robots.grace <= 0.0 and not free_mode)
	map.tick()
	plant.tick(dt)
	systems.tick(dt)
	bots.tick(dt)
	terminal.tick(dt)     # 6B2 lane A
	signs.tick(dt)
	listen.tick(dt); imitate.tick(dt)    # lane B
	roof.tick(dt); lead.tick(dt); glow.tick(dt)    # lane F
	predict.tick(dt)    # lane E
	escort.tick(dt); crabs.tick(dt)    # 6B2 lane C
	robots.grace = maxf(0.0, robots.grace - dt)
	if thermal.on:
		aim_frame += 1
		if aim_frame % 4 == 0 or testing:
			aim = thermal.aim(player.camera)
			hud.t_read(thermal.readout(aim.T) if aim != null else "")
		game.brain += float(B.thermal_per_s) * dt
		heating = true
	runner.update(dt)
	dialogue.update(dt)
	finale.update(dt)
	codex_ui.update(dt)
	reef.update(dt)
	interact.update(dt)
	hud.update(dt)
	if not heating:
		game.brain = maxf(0.0, game.brain - dt * (float(B.cool_on) if game.iface else float(B.cool_off)))
	if game.iface and game.brain >= float(B.trip):
		overheat()
	if game.lockout and game.brain < float(B.rearm):
		game.lockout = false
		hud.say("", S.ui.rearmed, "sys", 4.0)

func _process(_dt: float):
	var playing: bool = game.state == "play"
	if reef.started and not reef.landed:
		reef.hud()
	var U: Dictionary = S.ui
	var esc := ""
	if robots.escort != null:
		esc = U.escort_bar % ceili(robots.escort.t)
	var txt: String = U.iface_on if game.iface else (U.lockout if game.lockout else U.iface_off)
	var col := Color("8fe6ff") if game.iface else (Color("ffb347") if game.lockout else Color(0.72, 0.74, 0.78))
	var clock: String = reef.clock_text() if not reef.landed else reef.C.hm(int(clock_minutes()))
	var sync: String = ("● " + S.interface.sync) if flags.get("ch8_registered", false) else ""
	if phase_reached("exit") and Engine.get_process_frames() % 20 == 0:
		hud.predict(finale.predict_text())
	hud.status(txt, col, U.brain, game.brain, game.lockout, robots.max_det() if playing else 0.0, esc,
		place_clock(clock), Engine.get_frames_per_second() if show_fps else 0, U.keys, sync)


func snap():
	var file := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("CHORUS_ch8_%s.png" % Time.get_ticks_msec())
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(file)
	print("Capture ", file, " status ", err)
