extends SceneTree
## Checks scripts/plant_text.gd against the templates of story (v2.slips) on hand-written cases.
## Run: godot --headless --path <project_dir> --script res://tests/plant_text_test.gd -- <story_json> [slips_path]

const PlantCore = preload("res://scripts/plant_core.gd")
const PlantText = preload("res://scripts/plant_text.gd")

var fails := 0
var n := 0


func _eq(name: String, got, want) -> void:
	n += 1
	if got != want:
		fails += 1
		print("FAIL %s\n  got:  %s\n  want: %s" % [name, str(got), str(want)])


func _init() -> void:
	var path := "res://tests/story_c.json"
	var S = JSON.parse_string(FileAccess.get_file_as_string(path))
	var W: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/plant_text_expect.json"))
	var slips: Dictionary = S["slips"] if S.has("slips") else S["v2"]["slips"]
	var C = PlantCore.new()
	var T = PlantText.new()

	# 1. a strong near-side walker, first choice: near leads, reef numbers shown
	var PS: Dictionary = C.new_session({"short": {"n": 12, "k": 12}, "dark": {"n": 9, "k": 4}})
	var f: Dictionary = C.commit(PS, {"target": "plant", "at": 221, "dist": {"door": 40, "over": 75, "under": 70},
		"lit": {"door": false, "over": true, "under": false}, "prepared": []})
	var b: Dictionary = C.basis(PS, f)
	_eq("near pick", f["pick"], "door")
	_eq("near robot", f["robot"], true)
	_eq("near basis", T.basis_line(slips, b), W["near_basis"])
	_eq("near say", T.say_line(slips, b), W["near_say"])
	var lines: Array = T.slip_lines(slips, f, b, {"time": "03:41", "registered": true, "robot": W["robot_a"], "ticket": "NB-2247", "unit_free": true})
	_eq("slip header", lines[0], W["slip_header"])
	_eq("slip row", lines[1], str(W["slip_row_prefix"]) + T.conf_text(f["conf"]))
	_eq("slip arranged", lines[2], W["slip_arranged"])
	_eq("slip basis", lines[3], W["slip_basis"])
	lines = T.slip_lines(slips, f, b, {"time": "03:41", "registered": false, "robot": "", "ticket": "", "unit_free": false})
	_eq("slip unreg", lines[1].contains(W["slip_unreg_has"]), true)
	_eq("slip no unit", lines[2], W["slip_no_unit"])

	# 2. no reef evidence and nothing to go on: no pick
	PS = C.new_session(null)
	f = C.commit(PS, {"target": "turbine", "at": 230, "dist": null, "lit": null, "prepared": []})
	b = C.basis(PS, f)
	_eq("nopick", f["pick"], null)
	lines = T.slip_lines(slips, f, b, {"time": "03:50", "registered": false})
	_eq("nopick lines", lines, W["nopick_lines"])

	# 3. always by the door: freq/same lead, below-threshold line when unsure
	PS = C.new_session(null)
	for t in ["plant", "turbine"]:
		C.commit(PS, {"target": t, "at": 200, "dist": null, "lit": null, "prepared": []})
		C.resolve(PS, t, "door", 201)
	f = C.commit(PS, {"target": "compute", "at": 240, "dist": null, "lit": null, "prepared": []})
	b = C.basis(PS, f)
	_eq("door pick", f["pick"], "door")
	var bl: String = T.basis_line(slips, b)
	_eq("door basis is same or freq", W["door_basis_any"].has(bl), true)
	lines = T.slip_lines(slips, f, b, {"time": "04:00", "registered": true, "robot": W["robot_c"], "ticket": "NB-2250"})
	_eq("door entry", lines[1].contains(W["door_entry_has"]), true)
	_eq("conf two decimals", T.conf_text(0.6234567), "0.62")

	# 4. the log expert: a prepared route, spoken form
	PS = C.new_session(null)
	f = C.commit(PS, {"target": "hall", "at": 250, "dist": null, "lit": null, "prepared": ["under"]})
	b = C.basis(PS, f)
	_eq("clear pick", f["pick"], "under")
	_eq("clear top", f["top"], "clear")
	_eq("clear basis", T.basis_line(slips, b), W["clear_basis"])
	_eq("clear say", T.say_line(slips, b), W["clear_say"])
	lines = T.slip_lines(slips, f, b, {"time": "04:05", "registered": true, "robot": W["robot_b"], "ticket": "NB-2261"})
	_eq("clear entry", lines[2], W["clear_arranged"])

	# 5. fresh: door then over, the remaining kind is named
	PS = C.new_session(null)
	C.commit(PS, {"target": "plant", "at": 200, "prepared": []}); C.resolve(PS, "plant", "door", 201)
	C.commit(PS, {"target": "turbine", "at": 205, "prepared": []}); C.resolve(PS, "turbine", "over", 206)
	f = C.commit(PS, {"target": "compute", "at": 210, "prepared": []})
	b = C.basis(PS, {"top": "fresh", "pick": "under", "basedOn": 2})
	_eq("fresh basis", T.basis_line(slips, b), W["fresh_basis"])
	_eq("fresh say", T.say_line(slips, b), W["fresh_say"])

	print("plant_text checks %d, failures %d" % [n, fails])
	print("PASS plant_text" if fails == 0 else "FAIL plant_text")
	quit(0 if fails == 0 else 1)
