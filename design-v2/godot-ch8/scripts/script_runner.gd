extends Node
## Executes story step tuples (extends the author's story.gd executor). Each step returns the seconds to wait
## before the next. `{vars}` in text are filled from the call's vars, then from main.runtime_vars().
## The validator reads STEP_TYPES from this file: keep the list here and only here.

const STEP_TYPES := ["pause", "yao", "o3", "npc", "sys", "data", "ping_label", "copy", "ledger", "phase", "set",
	"codex", "item", "predict", "lights", "interlude", "end"]

var main
var queue: Array = []        # entries: {"s": step, "v": vars} or {"call": Callable}
var wait := 0.0
var speed := 1.0             # tests run the script faster
var blocked := false         # the interlude holds the script until it is closed
var said: Array = []          # every line shown, for tests: [type, who, text]


func setup(m):
	main = m


func busy() -> bool:
	return queue.size() > 0 or wait > 0.0


func run(steps: Array, vars := {}, done := Callable()):
	for s in steps:
		queue.append({"s": s, "v": vars})
	if done.is_valid():
		queue.append({"call": done})


## Lines that answer what the player just did jump ahead of queued chatter.
func now(steps: Array, vars := {}, done := Callable()):
	var q := []
	for s in steps:
		q.append({"s": s, "v": vars})
	if done.is_valid():
		q.append({"call": done})
	q.append_array(queue)
	queue = q
	wait = 0.0


func clear():
	queue.clear()
	wait = 0.0


func update(dt: float):
	if blocked:
		return
	if queue.is_empty():
		wait = maxf(0.0, wait - dt * speed)
		return
	wait -= dt * speed
	while wait <= 0.0 and queue.size() > 0 and not blocked:
		var e = queue.pop_front()
		if e.has("call"):
			e.call.call()
		else:
			wait += exec(e.s, e.v)


## Replace {name} with values from vars, then from the host's runtime vars.
func fill(text: String, vars := {}) -> String:
	if text.find("{") < 0:
		return text
	var rv: Dictionary = main.runtime_vars()
	var out := text
	for d in [vars, rv]:
		for k in d:
			var key := "{" + str(k) + "}"
			if out.find(key) >= 0:
				out = out.replace(key, str(d[k]))
	return out


func exec(step: Array, vars := {}) -> float:
	var hud = main.hud
	var U: Dictionary = main.S.ui
	var kind: String = step[0]
	match kind:
		"pause":
			return float(step[1])
		"yao":
			return line("yao", U.speakers.yao, fill(step[1], vars), "yao")
		"o3":
			# 03 is a device in her pocket, not part of the interface: it speaks whether the interface is on or off
			return line("o3", U.speakers.o3, fill(step[1], vars), "o3")
		"npc":
			var cls := "robot" if main.is_robot_name(step[1]) else "npc"
			return line("npc", step[1], fill(step[2], vars), cls)
		"copy":
			main.sfx.cue("copy")
			main.sfx.chorus_unison(4.0)
			return line("copy", U.speakers.copy, fill(step[1], vars), "copy")
		"sys":
			var t := fill(step[1], vars)
			said.append(["sys", "", t])
			return hud.say("", t, "sys", float(step[2]) if step.size() > 2 else 6.0) + 0.3
		"data":
			var t := fill(step[1], vars)
			said.append(["data", "", t])
			return hud.say("", t, "data", maxf(3.6, t.length() * 0.12)) + 0.2
		"predict":
			var t := fill(step[1], vars)
			said.append(["predict", "", t])
			return hud.say("", t, "data", maxf(5.0, t.length() * 0.13)) + 0.3
		"ping_label":
			main.sfx.cue("ping")
			hud.ping_label(fill(step[1], vars))
			said.append(["ping_label", "", step[1]])
			return 0.4
		"ledger":
			main.sfx.cue("ledger")
			main.show_ledger()
		"phase":
			main.set_phase(step[1])
		"set":
			main.set_flag(step[1], step[2])
		"codex":
			for i in range(1, step.size()):
				main.codex_unlock(step[i])
		"item":
			main.give_item(step[1])
		"lights":
			main.lights_cmd(step.slice(1))
		"interlude":
			main.interlude()
		"end":
			main.end_chapter()
	return 0.0


func line(kind: String, who: String, text: String, cls: String) -> float:
	said.append([kind, who, text])
	if text == "":
		return 0.0
	main.sfx.blip(cls)
	return main.hud.say(who, text, cls) + 0.3


## The texts said since index `from` (tests).
func said_since(from: int) -> Array:
	return said.slice(from).map(func(e): return e[2])
