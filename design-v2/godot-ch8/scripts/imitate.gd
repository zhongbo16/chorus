extends Node
## 北岸 2.0, step B part 2, lane B: 仿 — the position beacon and the paper cup. Numbers: systems.json `imitate`; words:
## story v2.imitate (and v2x.imitate for the drop key).
## Beacon (registered visitors only): hold B and stay within stay_m for record_s to record her position beacon;
## press B later to replay it, at most replay_max_s, uses_per_night times. While it replays, systems.sys_pos() /
## sys_zone() answer the recorded spot (the visitor-zone check, the camera's visitor exemption, the return to the
## visitor centre). When it ends: v2.imitate.beacon.end and the end ticket at her true position. The only logged act here.
## Paper cup: E at the visitor centre's dispenser (anchor imitate_dispenser) gives one hot cup; the HUD shows it cooling
## (Newton: ambient + (start - ambient) * exp(-age / tau)); X puts it down. In the dark a robot within detect_range_m
## and line of sight of a cup above hot_above_c gets an inspect there. heat_at() is the `heat` fact for tickets.

const KEY_BEACON := KEY_B
const KEY_DROP := KEY_X         # G is the quality toggle (chapter.gd), so the cup goes down with X

var main
var S: Dictionary
var B: Dictionary               # systems.json imitate.beacon
var CU: Dictionary              # systems.json imitate.cup
# beacon
var rec_pos = null              # Vector3 once recorded
var rec_zone := ""
var rec_t := 0.0
var rec_from := Vector3.ZERO
var b_was := false
var replay_left := 0.0
var uses := 0
var end_ticket = null           # the ticket opened when the replay ended (tests)
var refused := ""               # the last refusal shown (tests): "unregistered" / "used"
# cup
var carrying := false
var carry_born := 0.0
var cold_said := false
var x_was := false
var cups: Array = []            # {pos, born, node, mi, ticket, by}
var scan_t := 0.0
var ui: Label


func setup(m):
	main = m
	S = m.S
	B = m.Y.imitate.beacon
	CU = m.Y.imitate.cup
	ui = Label.new()
	ui.position = Vector2(20, 520)
	ui.add_theme_font_size_override("font_size", 14)
	ui.add_theme_color_override("font_color", Color("ffd9a8"))
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.add_child(ui)
	var sx = main.sfx
	sx.cues["beacon_rec"] = sx.notes([[660.0, 0.06], [990.0, 0.12]], 0.15)
	sx.cues["beacon_end"] = sx.notes([[990.0, 0.08], [495.0, 0.25]], 0.18, true)


func now() -> float:
	return main.systems.now


func registered() -> bool:
	return main.flags.get("ch8_registered", false)


# ------------------------------------------------------------------ beacon
func replaying() -> bool:
	return replay_left > 0.0


## Where the beacon says she is (only while replaying).
func beacon_pos() -> Vector3:
	return rec_pos if rec_pos != null else main.player.body.position


func refuse(kind: String, text: String):
	refused = kind
	main.hud.say("", text, "sys", 2.5)


func beacon_tick(dt: float):
	var down: bool = Input.is_key_pressed(KEY_BEACON) and not main.player.frozen
	var pressed: bool = down and not b_was
	b_was = down
	var p: Vector3 = main.player.body.position
	if replaying():
		replay_left -= dt
		if replay_left <= 0.0:
			end_replay()
		return
	if pressed and not registered():
		refuse("unregistered", S.v2.imitate.beacon.unregistered)
		return
	if pressed and uses >= int(B.uses_per_night):
		refuse("used", S.v2.imitate.beacon.used)
		return
	if not registered() or uses >= int(B.uses_per_night):
		rec_t = 0.0
		return
	if rec_pos != null:
		if pressed:
			start_replay()
		return
	if not down:
		rec_t = 0.0
		return
	if rec_t == 0.0 or Vector2(p.x - rec_from.x, p.z - rec_from.z).length() > float(B.stay_m):
		rec_from = p
		rec_t = 0.0
	rec_t += dt
	if rec_t >= float(B.record_s):
		rec_pos = rec_from
		rec_zone = main.world_zone(rec_from, true)
		rec_t = 0.0
		main.sfx.cue("beacon_rec")


func start_replay():
	uses += 1
	replay_left = float(B.replay_max_s)
	main.systems.first("beacon_first", S.v2.imitate.beacon.first)


func end_replay():
	replay_left = 0.0
	main.sfx.cue("beacon_end")
	main.runner.now(S.v2.imitate.beacon.end)
	var E: Dictionary = B.end_ticket
	var p: Vector3 = main.player.body.position
	end_ticket = main.systems.open_ticket("auto", "beacon", E.action, "visitor", int(E.priority), [p.x, p.y, p.z],
		{"about": "player", "robots": int(E.robots), "no_merge": true})


# ------------------------------------------------------------------ cup
func temp_of(born: float) -> float:
	var a := float(CU.ambient_c)
	return a + (float(CU.start_c) - a) * exp(-(now() - born) / float(CU.tau_s))


## The `heat` fact for tickets: a cup above hot_above_c within heat_radius_m of the point.
func heat_at(p: Vector3) -> bool:
	for c in cups:
		if temp_of(c.born) > float(CU.hot_above_c) and Vector2(p.x - c.pos.x, p.z - c.pos.z).length() <= float(CU.heat_radius_m) \
				and absf(p.y - c.pos.y) < 2.5:
			return true
	return false


func cands() -> Array:
	if carrying:
		return []
	return [["dispenser", "hot_water", main.anchor("imitate_dispenser"), 1.6]]


func prompt(_t: Dictionary) -> String:
	return S.v2.imitate.cup.take


func take_cup():
	if carrying:
		return
	carrying = true
	carry_born = now()
	cold_said = false
	main.sfx.cue("read")
	main.systems.first("cup_first", S.v2.imitate.cup.first)


func drop_cup():
	var b: Vector3 = main.player.body.position
	var yaw: float = main.player.body.rotation.y
	var p := b + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 0.45
	p.y = b.y
	var n := Node3D.new()
	n.position = p
	main.add_child(n)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.92, 0.88)
	m.roughness = 0.8
	var mi: MeshInstance3D = main.world.mesh(n, main.world.cyl_mesh(0.04, 0.032, 0.1, 10), m, Vector3(0, 0.05, 0), temp_of(carry_born))
	mi.set_meta("dyn", true)
	var it := {"mi": mi, "temp": temp_of(carry_born), "sea": false, "dyn": true, "target": ""}
	main.thermal.items.append(it)
	if main.thermal.on:
		main.thermal.skin(it)
	cups.append({"pos": p, "born": carry_born, "node": n, "mi": mi, "ticket": null, "by": ""})
	carrying = false


func cup_tick(dt: float):
	var x: bool = Input.is_key_pressed(KEY_DROP) and not main.player.frozen
	if x and not x_was and carrying:
		drop_cup()
	x_was = x
	if carrying and not cold_said and temp_of(carry_born) <= float(CU.hot_above_c):
		cold_said = true
		main.hud.say("", S.v2.imitate.cup.cold, "yao", 2.5)
	for c in cups:
		main.thermal.set_temp(c.mi, temp_of(c.born))
	scan_t -= dt
	if scan_t > 0.0:
		return
	scan_t = 0.25
	for c in cups:
		if c.ticket != null or temp_of(c.born) <= float(CU.hot_above_c):
			continue
		if not main.systems.is_dark(main.world_zone(c.pos, true)):
			continue
		var r = spotter(c.pos)
		if r == null:
			continue
		var T: Dictionary = CU.ticket
		c.by = r.rid
		c.ticket = main.systems.open_ticket("robot", "cup_%d" % cups.find(c), T.action, "heat", int(T.priority), [c.pos.x, c.pos.y, c.pos.z])
		main.systems.first("cup_detected", S.v2.imitate.cup.detected)


## The first robot within detect_range_m with a clear line from its eye to the cup, or null.
func spotter(p: Vector3):
	var R := float(CU.detect_range_m)
	var top := p + Vector3(0, 0.1, 0)
	for rid in main.bots.bots:
		var r = main.bots.bots[rid]
		if absf(r.floor_y - p.y) > 2.5 or Vector2(r.pos.x - p.x, r.pos.z - p.z).length() > R:
			continue
		var eye := Vector3(r.pos.x, r.floor_y + float(r.cfg.eye), r.pos.z)
		if not main.segment_blocked(eye, top):
			return r
	return null


# ------------------------------------------------------------------ per frame and HUD
func tick(dt: float):
	beacon_tick(dt)
	cup_tick(dt)
	var lines := []
	var BS: Dictionary = S.v2.imitate.beacon
	if replaying():
		lines.append(BS.hud.replace("{zone}", S.v2.zones.get(rec_zone, rec_zone)).replace("{s}", str(int(ceil(replay_left)))))
	elif registered() and uses < int(B.uses_per_night):
		if rec_pos != null:
			lines.append(BS.replay)
		elif rec_t > 0.0:
			lines.append(BS.recording.replace("{s}", str(int(ceil(float(B.record_s) - rec_t)))))
		else:
			lines.append(BS.record)
	if carrying:
		lines.append(S.v2.imitate.cup.hud.replace("{t}", str(int(round(temp_of(carry_born))))) + "    " + S.v2x.imitate.cup.drop)
	ui.text = "\n".join(lines)
