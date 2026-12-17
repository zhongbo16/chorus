extends SceneTree
## Replays tests/vectors.json (recorded from the extended JS core) through scripts/reef_core.gd + reef_text.gd.
## Run: godot --headless --path <project_dir> --script res://tests/parity.gd

const ReefCore = preload("res://scripts/reef_core.gd")
const ReefText = preload("res://scripts/reef_text.gd")
const TOL := 1e-9
## keys whose values are integers in JS and must be GDScript ints (JSON loading turns every number into float)
const INT_KEYS := ["step", "fork", "night", "nights", "moves", "basedOn", "at", "committedAt", "t0", "t1", "min", "t", "idx", "seen", "heat", "catches", "waves", "firstStep", "n", "k", "total", "a", "b", "temp", "stakes", "stop_cost", "stretch_of", "m"]

var leaves := 0
var fails := 0
var sessions_ok := 0
var calls_cmp := 0
var statics_cmp := 0


func _init() -> void:
	var txt := FileAccess.get_file_as_string("res://tests/vectors.json")
	var V = JSON.parse_string(txt)
	if V == null:
		print("FAIL: cannot parse tests/vectors.json")
		quit(1)
		return
	var C = ReefCore.new()
	var msg := _statics(C, V["statics"])
	if msg != "":
		fails += 1
		print("FAIL statics: " + msg)
	else:
		print("PASS statics (%d checks)" % statics_cmp)
	for s in V["sessions"]:
		var r := _session(C, s)
		if r == "":
			sessions_ok += 1
			print("PASS " + s["name"])
		else:
			fails += 1
			print("FAIL " + s["name"] + ": " + r)
	print("sessions %d/%d, calls compared %d, statics checks %d, leaf values compared %d" % [sessions_ok, V["sessions"].size(), calls_cmp, statics_cmp, leaves])
	if fails == 0:
		print("PASS REEF CORE PARITY")
		quit(0)
	else:
		print("FAILED REEF CORE PARITY (%d failures)" % fails)
		quit(1)


# ---------- deep compare (js = value loaded from vectors.json, gd = value produced by the port) ----------
func _show(v) -> String:
	return JSON.stringify(v)

func _cmp(js, gd, path: String, key: String) -> String:
	leaves += 1
	if js == null:
		return "" if gd == null else "path %s js=null gd=%s" % [path, _show(gd)]
	var tj := typeof(js)
	var tg := typeof(gd)
	if tj == TYPE_BOOL:
		return "" if (tg == TYPE_BOOL and js == gd) else "path %s js=%s gd=%s" % [path, _show(js), _show(gd)]
	if tj == TYPE_FLOAT:
		if tg != TYPE_INT and tg != TYPE_FLOAT:
			return "path %s js=%s gd=%s (type %d)" % [path, _show(js), _show(gd), tg]
		if absf(float(js) - float(gd)) > TOL:
			return "path %s js=%s gd=%s" % [path, _show(js), _show(gd)]
		if INT_KEYS.has(key) and tg != TYPE_INT:
			return "path %s js=%s gd=%s (GDScript value is float, JS integer expected)" % [path, _show(js), _show(gd)]
		return ""
	if tj == TYPE_STRING:
		return "" if (tg == TYPE_STRING and js == gd) else "path %s js=%s gd=%s" % [path, _show(js), _show(gd)]
	if tj == TYPE_ARRAY:
		if tg != TYPE_ARRAY:
			return "path %s js=array gd=%s" % [path, _show(gd)]
		if js.size() != gd.size():
			return "path %s array size js=%d gd=%d (js=%s gd=%s)" % [path, js.size(), gd.size(), _show(js), _show(gd)]
		for i in range(js.size()):
			var m := _cmp(js[i], gd[i], path + "." + str(i), key)
			if m != "":
				return m
		return ""
	if tj == TYPE_DICTIONARY:
		if tg != TYPE_DICTIONARY:
			return "path %s js=object gd=%s" % [path, _show(gd)]
		var kj: Array = js.keys()
		var kg: Array = gd.keys()
		for kk in kj:
			if not gd.has(kk):
				return "path %s.%s missing in gd (js=%s)" % [path, kk, _show(js[kk])]
		for kk in kg:
			if not js.has(kk):
				return "path %s.%s extra key in gd (gd=%s)" % [path, kk, _show(gd[kk])]
		if kj != kg:
			return "path %s key order js=%s gd=%s" % [path, _show(kj), _show(kg)]
		for kk in kj:
			var m2 := _cmp(js[kk], gd[kk], path + "." + str(kk), str(kk))
			if m2 != "":
				return m2
		return ""
	return "path %s unsupported js type" % path


func _pick_commits(S: Dictionary) -> Array:
	var n: int = S["moves"].size()
	var keys: Array = S["commits"].keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		if k >= n:
			out.append(S["commits"][k])
	return out

func _digest(C, S: Dictionary, ret) -> Dictionary:
	var N = S["night"]
	var n: int = S["moves"].size()
	var fc = null
	if N != null and N["status"] == "walking":
		fc = C.forecast(S["moves"], n, N["fork"], null)
	return {
		"ret": ret, "night": N, "nights": S["nights"].size(), "revealed": S["revealed"], "revealAt": S["revealAt"], "moves": n,
		"lastLog": S["log"][S["log"].size() - 1] if S["log"].size() > 0 else null,
		"commits": _pick_commits(S), "match_rate": C.match_rate(S["log"]), "forecast": fc,
	}


func _arrival_text(C, S: Dictionary) -> Dictionary:
	var N: Dictionary = S["night"]
	var t := {"kind": "arrival", "notebook_lines": ReefText.notebook_lines(C, S["moves"], N["fork"]), "rate_text": ReefText.rate_text(C, S["log"]), "hm": C.hm(N["t"])}
	var c: Dictionary = S["commits"][S["moves"].size()]
	if c["side"] != null:
		var m := {"fork": c["fork"], "pred": c["side"], "basedOn": c["basedOn"], "top": c["top"]}
		t["basis"] = C.basis(S, m)
		t["basis_lines"] = ReefText.basis_lines(C, S, m)
		t["basis_count"] = ReefText.basis_count(C, S, m)
	return t

func _session(C, s: Dictionary) -> String:
	var S: Dictionary = C.new_session()
	var i := 0
	for op in s["ops"]:
		var name: String = op["op"]
		var ret = null
		var text = null
		var want_arrival := false
		if name == "start_night":
			ret = C.start_night(S)
			want_arrival = true
		elif name == "heat":
			ret = C.heat(S)
			want_arrival = ret != null and not ret["ended"]
		elif name == "move":
			ret = C.move(S, op["side"], op["how"])
			if ret != null and ret["caught"]:
				text = {"kind": "intercept", "basis": C.basis(S, ret), "basis_lines": ReefText.basis_lines(C, S, ret), "basis_count": ReefText.basis_count(C, S, ret),
						"notebook_lines": ReefText.notebook_lines(C, S["moves"], ret["fork"]), "rate_text": ReefText.rate_text(C, S["log"]), "hm": C.hm(ret["t0"])}
			else:
				want_arrival = ret != null
		elif name == "commit_exit":
			ret = C.commit_exit(S, int(op["at"]), float(op["bonus"]))
			var m := {"fork": 15, "pred": ret["pred"], "basedOn": ret["basedOn"], "top": ret["top"]}
			text = {"kind": "exit", "basis": C.basis(S, m), "basis_lines": ReefText.basis_lines(C, S, m), "basis_count": ReefText.basis_count(C, S, m),
					"notebook_lines": ReefText.notebook_lines(C, S["moves"], 15), "rate_text": ReefText.rate_text(C, S["log"]), "hm": C.hm(int(op["at"]))}
		elif name == "resolve_exit":
			ret = C.resolve_exit(S, op["side"])
			text = {"kind": "exit_resolved", "rate_text": ReefText.rate_text(C, S["log"]), "hm": C.hm(S["exit"]["at"])}
		elif name == "predicted_minutes" or name == "actual_minutes":
			ret = C.predicted_minutes(S, int(op["night"])) if name == "predicted_minutes" else C.actual_minutes(S, int(op["night"]))
			if typeof(ret) != TYPE_INT:
				return "first mismatch at call #%d path %s.ret js=int gd=%s (not int)" % [i, name, _show(ret)]
			var mm := _cmp(op["expect"]["ret"], ret, name + ".ret", "ret")
			calls_cmp += 1
			if mm != "":
				return "first mismatch at call #%d %s" % [i, mm]
			i += 1
			continue
		elif name == "final":
			ret = {"rolling6": C.rolling(S["log"], 6), "rolling3": C.rolling(S["log"], 3), "match_rate": C.match_rate(S["log"]), "rate_text": ReefText.rate_text(C, S["log"]), "best_time": C.best_time()}
			var mf := _cmp(op["expect"]["ret"], ret, "final.ret", "ret")
			calls_cmp += 1
			if mf != "":
				return "first mismatch at call #%d %s" % [i, mf]
			i += 1
			continue
		else:
			return "unknown op " + name
		if want_arrival and S["night"]["status"] == "walking" and C.is_station(S["night"]["fork"]):
			text = _arrival_text(C, S)
		var d := _digest(C, S, ret)
		var mt := _cmp(op["expect"], d, name, "")
		calls_cmp += 1
		if mt != "":
			return "first mismatch at call #%d %s" % [i, mt]
		# text outputs: recorded iff JS recorded them
		if op.has("text") != (text != null):
			return "first mismatch at call #%d path %s.text js=%s gd=%s" % [i, name, "present" if op.has("text") else "absent", "present" if text != null else "absent"]
		if text != null:
			var mx := _cmp(op["text"], text, name + ".text", "")
			if mx != "":
				return "first mismatch at call #%d %s" % [i, mx]
		i += 1
	return ""


# ---------- static / pure function vectors ----------
func _chk(js, gd, path: String) -> String:
	statics_cmp += 1
	var m := _cmp(js, gd, path, path.get_slice(".", path.get_slice_count(".") - 1))
	return m

func _statics(C, st: Dictionary) -> String:
	var m: String
	m = _chk(st["P"], C.P, "P")
	if m != "": return m
	m = _chk(st["EXPERTS"], C.EXPERTS, "EXPERTS")
	if m != "": return m
	m = _chk(st["DATES"], C.DATES, "DATES")
	if m != "": return m
	m = _chk(st["LEVEL"], C.LEVEL, "LEVEL")
	if m != "": return m
	m = _chk(st["best_time"], C.best_time(), "best_time")
	if m != "": return m
	for e in st["forks"]:
		var f := int(e["f"])
		var got := {"f": f, "obvious": C.obvious(f), "shorter": C.shorter(f), "darker": C.darker(f), "v7side": C.v7side(f), "pattern": C.pattern(f), "stakes": C.stakes(f),
				"describe": C.describe(f), "is_station": C.is_station(f), "stop_cost": C.stop_cost(f), "threshold": C.threshold(f), "stretch_of": C.stretch_of(f)}
		m = _chk(e, got, "forks.%d" % f)
		if m != "": return m
	for e in st["hm"]:
		m = _chk(e["v"], C.hm(int(e["m"])), "hm.%d" % int(e["m"]))
		if m != "": return m
	for e in st["rate_text"]:
		var r = null if e.has("null") else {"n": int(e["n"]), "k": int(e["k"])}
		m = _chk(e["v"], C.rate_text(r), "rate_text")
		if m != "": return m
	var cache = null
	var cg := -1
	var idx := 0
	for e in st["forecasts"]:
		if int(e["g"]) != cg:
			cg = int(e["g"])
			cache = C.new_cache()
		var mv: Array = e["moves"]
		for q in mv:
			pass
		var shared: Dictionary = C.forecast(_fix_moves(mv), int(e["t"]), int(e["f"]), cache)
		m = _chk(e["shared"], shared, "forecasts.%d.shared" % idx)
		if m != "": return m
		var fresh: Dictionary = C.forecast(_fix_moves(mv), int(e["t"]), int(e["f"]), C.new_cache())
		m = _chk(e["fresh"], fresh, "forecasts.%d.fresh" % idx)
		if m != "": return m
		idx += 1
	idx = 0
	for e in st["notebooks"]:
		var mv2 := _fix_moves(e["moves"])
		var f2 := int(e["f"])
		m = _chk(e["notebook"], C.notebook(mv2, f2), "notebooks.%d.notebook" % idx)
		if m != "": return m
		m = _chk(e["station_record"], C.station_record(mv2, f2), "notebooks.%d.station_record" % idx)
		if m != "": return m
		m = _chk(e["lines"], ReefText.notebook_lines(C, mv2, f2), "notebooks.%d.lines" % idx)
		if m != "": return m
		idx += 1
	idx = 0
	for e in st["basis"]:
		var mv3 := _fix_moves(e["moves"])
		var S := {"moves": mv3}
		var mm: Dictionary = e["m"].duplicate()
		mm["fork"] = int(mm["fork"])
		mm["basedOn"] = int(mm["basedOn"])
		m = _chk(e["basis"], C.basis(S, mm), "basis.%d.basis" % idx)
		if m != "": return m
		m = _chk(e["lines"], ReefText.basis_lines(C, S, mm), "basis.%d.lines" % idx)
		if m != "": return m
		m = _chk(e["count"], ReefText.basis_count(C, S, mm), "basis.%d.count" % idx)
		if m != "": return m
		idx += 1
	return ""

## JSON gives floats for fork indices; the port expects ints (as the game would pass).
func _fix_moves(mv: Array) -> Array:
	var out: Array = []
	for q in mv:
		out.append({"side": q["side"], "fork": int(q["fork"])})
	return out
