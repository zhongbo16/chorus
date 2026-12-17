extends SceneTree
## Replays tests/plant_vectors.json (recorded from spec/plant_core.py) through scripts/plant_core.gd.
## Run: godot --headless --path <project_dir> --script res://tests/plant_parity.gd

const PlantCore = preload("res://scripts/plant_core.gd")
const TOL := 1e-9

var leaves := 0
var calls := 0
var where := ""


func _init() -> void:
	var V = JSON.parse_string(FileAccess.get_file_as_string("res://tests/plant_vectors.json"))
	if V == null:
		print("FAIL: cannot parse tests/plant_vectors.json")
		quit(1)
		return
	var C = PlantCore.new()
	var fails := 0
	if not _same(C.P, V["P"]) or not _same(C.KINDS, V["KINDS"]) or not _same(C.TARGETS, V["TARGETS"]) or not _same(C.EXPERTS, V["EXPERTS"]):
		fails += 1
		print("FAIL constants " + where)
	var ok_sessions := 0
	var si := 0
	for s in V["sessions"]:
		var r := _session(C, s)
		if r == "":
			ok_sessions += 1
		else:
			fails += 1
			if fails <= 12:
				print("FAIL session %d: %s" % [si, r])
		si += 1
	print("plant sessions %d/%d, calls compared %d, leaf values compared %d" % [ok_sessions, V["sessions"].size(), calls, leaves])
	if fails == 0 and calls == int(V["calls"]):
		print("PASS plant_parity")
		quit(0)
	else:
		print("FAIL plant_parity (%d failures, calls %d of %d)" % [fails, calls, int(V["calls"])])
		quit(1)


func _session(C, s: Dictionary) -> String:
	var PS: Dictionary = C.new_session(s["reef"])
	if not _same(PS["prior"], s["prior"]):
		return "prior " + where
	var i := 0
	for op in s["ops"]:
		var got = null
		match op["op"]:
			"forecast":
				got = C.forecast(PS, op["ctx"])
			"commit":
				got = C.commit(PS, op["ctx"])
			"basis_pending":
				got = C.basis(PS, PS["pending"][op["target"]])
			"resolve":
				got = C.resolve(PS, op["target"], op["kind"], op["at"])
			"basis_log":
				got = C.basis(PS, PS["log"][int(op["index"])])
			"match_rate":
				got = C.match_rate(PS["log"])
			"state":
				got = C.state(PS)
			_:
				return "unknown op " + str(op["op"])
		calls += 1
		where = ""
		if not _same(got, op["out"]):
			return "op %d (%s) at %s: got %s want %s" % [i, op["op"], where, str(got).substr(0, 300), str(op["out"]).substr(0, 300)]
		i += 1
	if not _same(PS["log"], s["final_log"]):
		return "final log " + where
	if not _same(PS["steps"], s["final_steps"]):
		return "final steps " + where
	return ""


func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## Deep comparison: numbers within TOL (int and float interchangeable, as JSON has one number type),
## everything else exactly. Records the path of the first difference in `where`.
func _same(a, b, path := "") -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			where = path + " (keys %s vs %s)" % [str(a.keys()), str(b.keys())]
			return false
		for k in b:
			if not a.has(k):
				where = path + "/" + str(k) + " (missing)"
				return false
			if not _same(a[k], b[k], path + "/" + str(k)):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			where = path + " (length %d vs %d)" % [a.size(), b.size()]
			return false
		for i in a.size():
			if not _same(a[i], b[i], path + "/" + str(i)):
				return false
		return true
	leaves += 1
	if a == null or b == null:
		if a == null and b == null:
			return true
		where = path
		return false
	if _is_num(a) and _is_num(b):
		if absf(float(a) - float(b)) <= TOL:
			return true
		where = path
		return false
	if typeof(a) != typeof(b):
		where = path + " (type)"
		return false
	if a == b:
		return true
	where = path
	return false
