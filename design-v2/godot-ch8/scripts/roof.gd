extends Node
## Lane F (北岸 2.0, step C, BRIEF_STAGE_6C §4–5): Cheng Yao on the roof, and the copies remember.
##  - Until she first enters the rehearsal hall he stands at the unlit north edge of the hall roof (anchor cheng_roof),
##    facing the sea; the conversation there is v2.dialogues.cheng_roof (no pre-answers: its menus are not `pre`).
##    After its `leave` node he walks to the ladder top and goes down; from then on he is at the podium.
##  - The hall conversation gets v2.cheng_add.open_extra (each entry whose condition holds, once, after the opening
##    lines) and m2a_follow after option m2.a.
##  - The console scene: copies_add.look_hot while the racks are above base, copies_add.heat after the copies' last
##    line when the night's cooling record has a peak; the room screen gets schedule_add.sea in time order.
## Hooks (one line each): dialogue.go -> node_steps, dialogue.opt_reply -> option_steps, interact candidates ->
## offered, chapter.dialogue_vars -> vars, chapter.update_schedule -> schedule_rows.

const ID := "cheng_roof"

var main
var S: Dictionary
var V: Dictionary               # S.v2
var state := "roof"             # roof / walk / down / podium
var podium_xf: Transform3D
var said := {}                  # "dialogue/key" -> true (each added line once)
var walk_speed := 1.1


func setup(m):
	main = m
	S = m.S
	V = S.v2
	if V.has("dialogues") and V.dialogues.has(ID) and not S.dialogues.has(ID):
		S.dialogues[ID] = V.dialogues[ID]
	for c in V.get("codex_add_c", []):
		if c.get("unlock", "") == "dialogue:" + ID and not V.codex_add.any(func(x): return x.id == c.id):
			V.codex_add.append(c)
	var ch: Node3D = main.robots.cheng
	podium_xf = ch.transform
	ch.position = main.anchor("cheng_roof_floor")
	face(main.anchor("cheng_roof_sea"))


func face(t: Vector3):
	var ch: Node3D = main.robots.cheng
	ch.rotation.y = atan2(t.x - ch.position.x, t.z - ch.position.z)


func hall_entered() -> bool:
	return main.plant.entered.has("hall")


## The talk candidate: the roof conversation only while he is up there and she has not been in the hall.
func offered(id: String) -> bool:
	if id != ID:
		return true
	return state == "roof" and not hall_entered() and not main.dialogue.done_once.get(ID, false)


func to_podium():
	state = "podium"
	main.robots.cheng.transform = podium_xf
	main.robots.cheng.visible = true


func tick(dt: float):
	if state == "podium":
		return
	if hall_entered() and main.dialogue.active != ID:
		to_podium()
		return
	var ch: Node3D = main.robots.cheng
	match state:
		"roof":
			if main.dialogue.done_once.get(ID, false) and main.dialogue.active != ID:
				state = "walk"
		"walk":
			var tgt: Vector3 = main.anchor("cheng_roof_stair")
			var d := Vector3(tgt.x - ch.position.x, 0, tgt.z - ch.position.z)
			if d.length() < 0.1:
				state = "down"
				return
			face(tgt)
			ch.position += d.normalized() * minf(d.length(), walk_speed * dt)
		"down":
			# down the caged ladder: out of sight below the roof, then he is at the podium
			ch.position.y -= walk_speed * dt
			if ch.position.y < main.anchor("cheng_roof_stair").y - 2.0:
				to_podium()


# ------------------------------------------------------------------ variables
func heat() -> Dictionary:
	return main.systems.heat


static func num(x: float) -> String:
	return str(int(round(x))) if absf(x - round(x)) < 0.01 else "%.1f" % x


func signs_written() -> int:
	var ids := {}
	for id in main.signs.slots:
		if str(main.signs.slots[id].text) != "":
			ids[id] = true
	for v in main.signs.verdicts:
		ids[str(v.slot)] = true
	return ids.size()


func vars() -> Dictionary:
	var H: Dictionary = heat()
	var secs := float(H.copies_heat_seconds)
	return {
		"heat_peak": num(float(H.copies_heat_peak_c)),
		"heat_min": str(maxi(1, int(round(secs / 60.0))) if secs > 0.0 else 0),
		"tickets_written": str(main.ticket_log.size()),
		"signs_written": str(signs_written()),
		"slips_taken": str(int(main.flags.get("ch8_slips_taken", 0))),
		"rack_t": "%.1f" % (float(main.Y.cooling.base_c) + float(main.systems.rise)),
	}


## A condition of story.json v2 (cheng_add, copies_add): {entry_hall: x} / {<var>_gt: n} / {flag: f}. All must hold.
func holds(c: Dictionary) -> bool:
	var v := vars()
	for k in c:
		if k == "entry_hall":
			var e = main.flags.get("ch8_entry_hall")
			if e == null or str(e) != str(c[k]):
				return false
		elif k == "flag":
			if not main.flags.get(c[k], false):
				return false
		elif str(k).ends_with("_gt"):
			var name := str(k).substr(0, str(k).length() - 3)
			if float(str(v.get(name, "0"))) <= float(c[k]):
				return false
		else:
			return false
	return true


# ------------------------------------------------------------------ hooks
## Lines added to a dialogue node at run time (called from dialogue.go with the node's steps).
func node_steps(dlg: String, nid: String, steps: Array) -> Array:
	var out: Array = steps.duplicate()
	if dlg == "cheng" and nid == "open":
		var A: Array = V.cheng_add.open_extra
		for i in A.size():
			var key := "cheng/open/%d" % i
			if not said.has(key) and holds(A[i]["if"]):
				said[key] = true
				out.append_array(A[i].steps)
	elif dlg == "console" and nid == "chorus" and not said.has("console/heat"):
		var Hc: Dictionary = V.copies_add.heat
		if holds(Hc["if"]):
			said["console/heat"] = true
			var at := -1
			for i in out.size():
				if str(out[i][0]) == "copy":
					at = i
			out = out.slice(0, at + 1) + Hc.steps + out.slice(at + 1)
	return out


## Lines of an option's reply changed at run time (called from dialogue.opt_reply and after a pre-answer hit).
func option_steps(dlg: String, nid: String, o: Dictionary, steps: Array) -> Array:
	var out: Array = steps.duplicate()
	if dlg == "cheng" and nid == "m2" and str(o.id) == "a" and not said.has("cheng/m2a"):
		var F: Dictionary = V.cheng_add.m2a_follow
		if holds(F["if"]):
			said["cheng/m2a"] = true
			out.append_array(F.steps)
	elif dlg == "console" and nid == "look" and float(main.systems.rise) > 0.0:
		# the racks are still hot: the screen's sentence quotes the temperature now
		var base := "%.1f" % float(main.Y.cooling.base_c)
		for i in out.size():
			var st: Array = out[i]
			if str(st[0]) == "sys" and str(st[1]).find(base) >= 0:
				var ns := st.duplicate()
				ns[1] = V.copies_add.look_hot
				out[i] = ns
	return out


## The room screen with the 03:50 row placed in time order (before the first later row).
func schedule_rows(rows: Array) -> Array:
	var sea: String = V.schedule_add.sea
	var t0 := sea.substr(0, 5)
	var out: Array = rows.duplicate()
	for i in out.size():
		var r: String = out[i]
		if r.length() >= 5 and r[2] == ":" and r.substr(0, 5).replace(":", "").is_valid_int() and r.substr(0, 5) > t0:
			out.insert(i, sea)
			return out
	out.append(sea)
	return out
