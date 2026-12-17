extends Node
## 第0章「热账」 director: three readings → 热账 → the stack in 热读 → ending, plus NPC talk, environmental
## looks, objectives, markers and checkpoints. All words and numbers come from res://story/ch0.json
## (engine-agnostic; AGENTS.md §10). Port of src/story.js.

var main
var S: Dictionary
var done := {}
var phase := "read"          # read → stack → seq → ended → roam
var last := ""               # id of the last completed reading (checkpoint)
var queue: Array = []
var wait := 0.0
var hold_t := 0.0
var hold_id := ""
var dwell := 0.0
var stack_noted := false
var talk_idx := {}
var cool := {}
var roam_t := 10.0
var aim = null               # {T, dist, stack} while 热读 is on (set by main)
var heating := false         # a reading or the stack lock is focusing the patch: no cooling (合理性日志 #9)
var e_was := false


func setup(m, data: Dictionary):
	main = m
	S = data
	for k in S.reads:
		done[k] = false


static func v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func in_seq() -> bool:
	return phase == "seq"

func all_read() -> bool:
	for k in done:
		if not done[k]:
			return false
	return true


# ---------- script queue: each step returns the seconds to wait before the next ----------
func run(steps: Array):
	queue.append_array(steps)

## Lines that answer what the player just did jump ahead of tutorial chatter.
func now(steps: Array):
	var q := steps.duplicate()
	q.append_array(queue)
	queue = q
	wait = 0.0

func exec(step: Array) -> float:
	var hud = main.hud
	match step[0]:
		"pause":
			return float(step[1])
		"an":   # 安 talks through the interface: if it is off, she can't reach you
			return hud.say("安", step[1], "an") + 0.3 if main.game.iface else 0.0
		"yao":
			return hud.say("陆遥", step[1], "yao") + 0.3
		"yao_if":
			for c in step[1]:
				if c[0] == "" or done.get(c[0], false):
					return hud.say("陆遥", c[1], "yao") + 0.3
		"sys":
			return hud.say("", step[1], "sys", float(step[2]) if step.size() > 2 else 6.0) + 0.3
		"data":
			return hud.say("", step[1], "data", maxf(3.6, step[1].length() * 0.12)) + 0.2
		"ledger":
			main.sfx.cue("ledger")
			hud.ledger(S.ledger)
		"phase":
			phase = step[1]
			refresh_objectives()
		"phone":
			main.sfx.cue("phone")
			hud.phone(step[1], step[2])
		"end":
			phase = "ended"
			main.end_chapter()
	return 0.0


func begin():
	refresh_objectives()
	run(S.intro)

func refresh_objectives():
	var list := []
	for k in S.reads:
		list.append([S.reads[k].objective, done[k]])
	if phase != "read":
		list.append([S.stack.objective, phase != "stack"])
	if phase == "roam":
		list.append([S.roam.objective, false])
	main.hud.objectives(S.chapter, list)

func respawn_point() -> Dictionary:
	if last == "":
		return {"pos": v3(S.spawn.pos), "yaw": float(S.spawn.yaw)}
	var r = S.reads[last]
	var p := v3(r.check)
	var t := v3(r.pos)
	return {"pos": p, "yaw": atan2(-(t.x - p.x), -(t.z - p.z))}

func on_retry():
	hold_t = 0.0
	hold_id = ""
	dwell = 0.0
	cool = {}
	roam_t = float(S.roam.ping_every)
	main.hud.progress(-1.0)
	main.sfx.hold_tone(-1.0)

func roam():
	phase = "roam"
	roam_t = 3.0
	refresh_objectives()
	run([["sys", S.roam.line, 6]])


# ---------- what is in front of you ----------
func pick():
	var cam: Camera3D = main.camera
	var eye := cam.global_position
	var f := -cam.global_basis.z
	var best = null
	var best_a := INF
	var cands := []
	for id in S.reads:
		cands.append(["read", {"id": id, "r": 2.0, "name": S.reads[id].name}, v3(S.reads[id].pos)])
	for t in S.talk:
		cands.append(["talk", t, v3(t.pos)])
	for l in S.look:
		var p := v3(l.pos)
		if l.has("seg_x"):
			p.x = clampf(eye.x, l.seg_x[0], l.seg_x[1])
		cands.append(["look", l, p])
	for c in cands:
		var p: Vector3 = c[2]
		var hd := Vector2(p.x - eye.x, p.z - eye.z).length()
		if hd > float(c[1].r):
			continue
		var a := f.angle_to(p - eye)
		if a < (1.0 if hd < 1.2 else 0.55) and a < best_a:
			best = {"kind": c[0], "it": c[1]}
			best_a = a
	return best


func update(dt: float):
	var game: Dictionary = main.game
	var hud = main.hud
	var sfx = main.sfx
	heating = false
	if queue.size() > 0:
		wait -= dt
		while wait <= 0.0 and queue.size() > 0:
			wait += exec(queue.pop_front())
	else:
		wait = 0.0
	for k in cool:
		cool[k] -= dt

	# after the chapter: caretakers keep coming to check on you, interface or not
	if phase == "roam":
		roam_t -= dt
		if roam_t <= 0.0:
			roam_t = float(S.roam.ping_every)
			main.robots.ping(main.body.position, float(S.roam.ping_radius))

	# the stack, seen through 热读
	var on_stack: bool = aim != null and aim.stack
	if on_stack and phase == "read" and not stack_noted:
		stack_noted = true
		run([["yao", S.stack.early]])
	if phase == "stack" and on_stack and game.iface:
		dwell += dt
		heating = true
		game.brain += float(S.stack.heat) / float(S.stack.dwell) * dt
		if dwell >= float(S.stack.dwell):
			ending()
	elif phase == "stack":
		dwell = maxf(0.0, dwell - dt * 2.0)

	var e_down := Input.is_key_pressed(KEY_E)
	var e_pressed := e_down and not e_was
	e_was = e_down
	if in_seq() or phase == "ended":
		hud.prompt("")
		hud.progress(-1.0)
		sfx.hold_tone(-1.0)
		return

	# interaction
	var t = pick()
	var holding_read: bool = t != null and t.kind == "read" and game.iface and not done[t.it.id]
	if not holding_read or hold_id != t.it.id:
		hold_t = 0.0
		hold_id = t.it.id if holding_read else ""

	var I: Dictionary = S.interface
	if t == null:
		hud.prompt("")
	elif t.kind == "read":
		if done[t.it.id]:
			hud.prompt("已读数 · " + t.it.name)
		elif not game.iface:
			hud.prompt(I.need_cool if game.lockout else I.need_online)
		else:
			hud.prompt("按住 E · 读数：" + t.it.name)
	else:
		hud.prompt("E · %s：%s" % ["交谈" if t.kind == "talk" else "查看", t.it.who if t.kind == "talk" else t.it.label])

	if holding_read and e_down:
		var r = S.reads[t.it.id]
		hold_t += dt
		heating = true
		game.brain += float(r.heat) / float(r.hold) * dt
		hud.progress(hold_t / float(r.hold))
		sfx.hold_tone(hold_t / float(r.hold))
		if hold_t >= float(r.hold):
			hold_t = 0.0
			complete(t.it.id)
	else:
		hold_t = 0.0
		sfx.hold_tone(-1.0)
		hud.progress(dwell / float(S.stack.dwell) if phase == "stack" and dwell > 0.0 else -1.0)

	if t != null and t.kind != "read" and e_pressed and not (cool.get(t.it.id, 0.0) > 0.0):
		if t.kind == "talk":
			var i: int = talk_idx.get(t.it.id, 0)
			talk_idx[t.it.id] = (i + 1) % t.it.lines.size()
			cool[t.it.id] = hud.say(t.it.who, t.it.lines[i], "npc") * 0.5
			sfx.cue("talk")
		else:
			hud.say("", t.it.text, "sys", 3.4)
			cool[t.it.id] = 4.0
			now([["pause", 1.4], ["yao", t.it.yao]])


## Markers for the HUD (drawn only while the interface is online).
func markers() -> Array:
	var out := []
	if phase == "read":
		for id in S.reads:
			if not done[id]:
				out.append({"id": id, "pos": v3(S.reads[id].pos), "label": S.reads[id].name})
	elif phase == "stack":
		out.append({"id": "stack", "pos": v3(S.stack.pos), "label": S.stack.marker, "far": true})
	return out


func complete(id: String):
	done[id] = true
	last = id
	main.sfx.hold_tone(-1.0)
	main.sfx.cue("read")
	main.hud.progress(-1.0)
	refresh_objectives()
	var steps: Array = S.reads[id].result.duplicate()
	if all_read():
		steps.append_array(S.all_read)
	now(steps)


func ending():
	phase = "seq"
	dwell = 0.0
	main.hud.progress(-1.0)
	main.robots.release()   # nobody escorts you through the reveal
	refresh_objectives()
	now(S.ending)
