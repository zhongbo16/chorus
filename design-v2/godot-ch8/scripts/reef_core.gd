extends RefCounted
## GDScript port of the deterministic reef simulation core (simcore_v3.js + exit additions).
## No randomness, no clock, no engine nodes. Records are Dictionary / Array with the JS key names.

var P: Dictionary = {
	"FORKS": 15, "STRETCH": 5,
	"WINDOW": 32,
	"WAVE_MIN": 1,
	"V7_MIN": 2,
	"CAUGHT_MIN": 4,
	"STATIONS": [4, 7, 14],
	"T_HIGH": 0.60,
	"T_LOW": 0.75,
	"COST_HIGH": 8,
	"STN_EXPERT": 1,
	"CAP": 0.90,
	"SEEN": 2,
	"DECAY": 0.93,
	"SLEEP_DECAY": 0,
	"ETA": 3.0,
	"SHARP": 0.97,
	"AHEAD": 2,
	"CONSOLE_FORK": 8,
	"MIN_SHOWN": 8,
	"START_MIN": 166,
}

const EXIT := 15
const OPP := {"L": "R", "R": "L"}

var LEVEL: Array = []
var EXPERTS: Array = [
	{"id": "short", "name": "走短的"},
	{"id": "ishort", "name": "走长的"},
	{"id": "dark", "name": "走暗的"},
	{"id": "idark", "name": "走亮的"},
	{"id": "pat", "name": "同类岔口照旧"},
	{"id": "ipat", "name": "同类岔口反着来"},
	{"id": "v7", "name": "v7 的习惯"},
	{"id": "stn", "name": "巡检站上的习惯"},
	{"id": "ng1", "name": "一阶序列表", "k": 1}, {"id": "ng2", "name": "二阶序列表", "k": 2},
	{"id": "ng3", "name": "三阶序列表", "k": 3}, {"id": "ng4", "name": "四阶序列表", "k": 4},
	{"id": "iv1", "name": "一阶序列表·反", "k": 1, "inv": true}, {"id": "iv2", "name": "二阶序列表·反", "k": 2, "inv": true},
	{"id": "iv3", "name": "三阶序列表·反", "k": 3, "inv": true}, {"id": "iv4", "name": "四阶序列表·反", "k": 4, "inv": true},
	{"id": "rep", "name": "重复上一步"}, {"id": "alt", "name": "交替"},
]
var DATES: Array = ["3月17日", "3月18日", "3月19日", "3月20日", "4月15日", "4月16日", "4月17日", "4月18日", "5月15日", "5月16日", "5月17日", "5月18日", "6月13日", "6月14日", "6月15日", "6月16日"]
var NE: int = 0
var _pat_cache: Dictionary = {}   # pattern(f) is pure; memoised for speed


func _init() -> void:
	NE = EXPERTS.size()
	# [min L, lit L, v7 L, min R, lit R, v7 R] per fork; index 15 is the EXIT pseudo-fork
	var rows := [
		[1, 0, 0, 2, 0, 0], [2, 0, 0, 2, 0, 0], [2, 0, 0, 1, 1, 0], [1, 0, 0, 2, 0, 0], [2, 0, 0, 2, 0, 0],
		[2, 0, 0, 1, 0, 0], [1, 0, 0, 3, 0, 1], [1, 0, 0, 3, 0, 0], [1, 1, 0, 2, 0, 0], [3, 0, 0, 1, 0, 0],
		[2, 0, 0, 1, 0, 0], [1, 0, 0, 1, 0, 0], [1, 0, 0, 3, 0, 0], [1, 0, 0, 2, 1, 0], [2, 0, 0, 1, 0, 0],
		[1, 1, 0, 3, 0, 0],
	]
	for r in rows:
		LEVEL.append({
			"L": {"min": r[0], "lit": r[1] == 1, "v7": r[2] == 1},
			"R": {"min": r[3], "lit": r[4] == 1, "v7": r[5] == 1},
		})


# ---------- helpers mirroring JS semantics ----------
## JS Array.prototype.slice(lo, hi) with clamping (shallow copy).
func _slice(a: Array, lo: int, hi: int = -1) -> Array:
	var n := a.size()
	var h := n if hi < 0 else mini(hi, n)
	var out: Array = []
	for i in range(maxi(0, lo), h):
		out.append(a[i])
	return out

func _join(a: Array) -> String:
	var s := ""
	for x in a:
		s += str(x)
	return s

## JS Math.round for the non-negative values used here (round half up).
func _round(x: float) -> float:
	return floorf(x + 0.5)

# ---------- fork features ----------
func obvious(f):
	var a: Dictionary = LEVEL[f]["L"]
	var b: Dictionary = LEVEL[f]["R"]
	if a["min"] != b["min"]:
		return "L" if a["min"] < b["min"] else "R"
	if a["lit"] != b["lit"]:
		return "R" if a["lit"] else "L"
	return null

func shorter(f):
	var a: Dictionary = LEVEL[f]["L"]
	var b: Dictionary = LEVEL[f]["R"]
	if a["min"] == b["min"]:
		return null
	return "L" if a["min"] < b["min"] else "R"

func darker(f):
	var a: Dictionary = LEVEL[f]["L"]
	var b: Dictionary = LEVEL[f]["R"]
	if a["lit"] == b["lit"]:
		return null
	return "R" if a["lit"] else "L"

func v7side(f):
	if LEVEL[f]["L"]["v7"]:
		return "L"
	if LEVEL[f]["R"]["v7"]:
		return "R"
	return null

func pattern(f) -> String:
	if _pat_cache.has(f):
		return _pat_cache[f]
	var p := _pattern_calc(f)
	_pat_cache[f] = p
	return p

func _pattern_calc(f) -> String:
	var A = obvious(f)
	if A == null:
		A = "L"
	var B: String = OPP[A]
	var a: Dictionary = LEVEL[f][A]
	var b: Dictionary = LEVEL[f][B]
	var s := "d" + str(mini(3, absi(a["min"] - b["min"])))
	if a["lit"]:
		s += "a"
	if b["lit"]:
		s += "b"
	if a["v7"]:
		s += "v"
	elif b["v7"]:
		s += "w"
	return s

func rel(f, side):
	var A = obvious(f)
	if A != null:
		return "A" if side == A else "B"
	return side

func unrel(f, r):
	var A = obvious(f)
	if A == null:
		return r
	return A if r == "A" else OPP[A]

func stakes(f) -> int:
	return absi(LEVEL[f]["L"]["min"] - LEVEL[f]["R"]["min"])


# ---------- experts ----------
func _seq_step(e: Dictionary, seq: Array) -> float:
	var S: float = P["SHARP"]
	var n := seq.size()
	if e["id"] == "rep" or e["id"] == "alt":
		if n == 0:
			return 0.5
		var same: float = S if seq[n - 1] == "L" else 1.0 - S
		return 1.0 - same if e["id"] == "alt" else same
	var k: int = e["k"]
	if n < k:
		return 0.5
	var cl := 0
	var cr := 0
	var base := n - k
	for i in range(k, n):
		var same_ctx := true
		for x in range(k):
			if seq[i - k + x] != seq[base + x]:
				same_ctx = false
				break
		if same_ctx:
			if seq[i] == "L":
				cl += 1
			else:
				cr += 1
	if cl == cr:
		return 0.5
	var maj: float = S if cl > cr else 1.0 - S
	return 1.0 - maj if e.has("inv") else maj

func _roll(e: Dictionary, seq: Array, u: int) -> float:
	var pL := _seq_step(e, seq)
	if u == 0:
		return pL
	var sl := seq.duplicate()
	sl.append("L")
	var sr := seq.duplicate()
	sr.append("R")
	return pL * _roll(e, sl, u - 1) + (1.0 - pL) * _roll(e, sr, u - 1)

func _expert_side(e: Dictionary, prefix: Array, t: int, f):
	var id: String = e["id"]
	var x
	if id == "short" or id == "ishort":
		x = shorter(f)
		return OPP[x] if (x != null and id == "ishort") else x
	if id == "dark" or id == "idark":
		x = darker(f)
		return OPP[x] if (x != null and id == "idark") else x
	if id == "pat" or id == "ipat":
		var key := pattern(f)
		var c := {"A": 0, "B": 0, "L": 0, "R": 0}
		for m in prefix:
			if pattern(m["fork"]) == key:
				c[rel(m["fork"], m["side"])] += 1
		var A = obvious(f)
		var r
		if A != null:
			if c["A"] == c["B"]:
				return null
			r = "A" if c["A"] > c["B"] else "B"
		else:
			if c["L"] == c["R"]:
				return null
			r = "L" if c["L"] > c["R"] else "R"
		if id == "ipat":
			r = {"A": "B", "B": "A", "L": "R", "R": "L"}[r]
		return unrel(f, r)
	if id == "stn":
		if (P["STATIONS"].find(f) < 0 and f != EXIT) or int(P["STN_EXPERT"]) == 0:  # [EXT] the exit is a station
			return null
		var Af = obvious(f)
		var cs := {"A": 0, "B": 0, "L": 0, "R": 0}
		for q in prefix:
			var g2 = q["fork"]
			if P["STATIONS"].find(g2) >= 0 and (obvious(g2) != null) == (Af != null):
				cs[rel(g2, q["side"])] += 1
		if Af != null:
			if cs["A"] == cs["B"]:
				return null
			return unrel(f, "A" if cs["A"] > cs["B"] else "B")
		if cs["L"] == cs["R"]:
			return null
		return "L" if cs["L"] > cs["R"] else "R"
	if id == "v7":
		var vs = v7side(f)
		if vs == null:
			return null
		var took := 0
		var had := 0
		for m in prefix:
			var g = v7side(m["fork"])
			if g != null:
				had += 1
				if m["side"] == g:
					took += 1
		if had == 0 or took * 2 == had:
			return null
		return vs if took * 2 > had else OPP[vs]
	var seq: Array = []
	for m in prefix:
		seq.append(m["side"])
	var pL := _roll(e, seq, t - prefix.size())
	if pL > 0.5 + 1e-9:
		return "L"
	if pL < 0.5 - 1e-9:
		return "R"
	return null


# ---------- predictor ----------
func _zeros() -> Array:
	var a: Array = []
	for i in range(NE):
		a.append(0.0)
	return a

func new_cache() -> Dictionary:
	return {"sides": [], "state": [{"hit": _zeros(), "tot": _zeros(), "score": _zeros()}]}

func _q_of(st: Dictionary, j: int) -> float:
	return maxf(0.5, (st["hit"][j] + 1.0) / (st["tot"][j] + 2.0))

func _sides_for(moves: Array, j: int, cache: Dictionary) -> Array:
	if cache["sides"].size() > j:
		return cache["sides"][j]
	var pre := _slice(moves, 0, maxi(0, j - int(P["AHEAD"])))
	var out: Array = []
	for e in range(NE):
		out.append(_expert_side(EXPERTS[e], pre, j, moves[j]["fork"]))
	cache["sides"].append(out)  # JS fills cache.sides[j] in increasing j, so append == index j
	return out

func _state_after(moves: Array, k: int, cache: Dictionary) -> Dictionary:
	while cache["state"].size() <= k:
		var j: int = cache["state"].size() - 1
		var st: Dictionary = cache["state"][j]
		var sd := _sides_for(moves, j, cache)
		var side = moves[j]["side"]
		var nx := {"hit": st["hit"].duplicate(), "tot": st["tot"].duplicate(), "score": st["score"].duplicate()}
		for e in range(NE):
			var q := _q_of(st, e)
			var dk: float = P["DECAY"] if (sd[e] != null or int(P["SLEEP_DECAY"]) != 0) else 1.0
			var add := 0.0
			if sd[e] != null:
				add = log(q if sd[e] == side else 1.0 - q) - log(0.5)
			nx["score"][e] = dk * st["score"][e] + add
			nx["hit"][e] *= dk
			nx["tot"][e] *= dk
			if sd[e] != null:
				nx["tot"][e] += 1.0
				if sd[e] == side:
					nx["hit"][e] += 1.0
		cache["state"].append(nx)
	return cache["state"][k]

func forecast(moves: Array, t: int, f, cache = null) -> Dictionary:
	return _forecast_at(moves, t, f, cache, maxi(0, t - int(P["AHEAD"])))

## forecast that sees exactly moves[0..k-1]; t is the step number given to the experts.
func _forecast_at(moves: Array, t: int, f, cache, k: int) -> Dictionary:
	if cache == null:
		cache = new_cache()
	var pre := _slice(moves, 0, k)
	var st := _state_after(moves, k, cache)
	var m := -1e9
	var w: Array = []
	var s := 0.0
	for e in range(NE):
		m = maxf(m, st["score"][e])
	for e in range(NE):
		w.append(exp(float(P["ETA"]) * (st["score"][e] - m)))
		s += w[e]
	var pL := 0.0
	var ws := 0.0
	var top := -1
	var topv := 0.0
	var sides: Array = []
	for e in range(NE):
		var sd = _expert_side(EXPERTS[e], pre, t, f)
		var q := _q_of(st, e)
		sides.append(sd)
		if sd == null:
			continue
		pL += w[e] * (q if sd == "L" else 1.0 - q)
		ws += w[e]
		if w[e] * (q - 0.5) > topv:
			topv = w[e] * (q - 0.5)
			top = e
	for e in range(NE):
		w[e] /= s
	pL = pL / ws if ws > 0.0 else 0.5
	pL = _round(pL * 1e9) / 1e9
	var side = null
	if pL > 0.5:
		side = "L"
	elif pL < 0.5:
		side = "R"
	var conf := _round(minf(float(P["CAP"]), maxf(pL, 1.0 - pL)) * 1e6) / 1e6
	var topid = null
	if side != null and top >= 0:
		topid = EXPERTS[top]["id"]
	return {"step": t, "fork": f, "basedOn": k, "pL": pL, "side": side, "conf": conf, "top": topid, "weights": w, "sides": sides}


# ---------- notebook ----------
func describe(f) -> String:
	var A = obvious(f)
	if A == null:
		A = "L"
	var B: String = OPP[A]
	var a: Dictionary = LEVEL[f][A]
	var b: Dictionary = LEVEL[f][B]
	var d: int = absi(a["min"] - b["min"])
	var s: String
	if d != 0:
		var tail: String
		if not a["lit"] and not b["lit"]:
			tail = "都暗"
		elif a["lit"] and b["lit"]:
			tail = "都亮"
		elif a["lit"]:
			tail = "短的亮"
		else:
			tail = "长的亮"
		s = "一边短一边长" + (("（差 " + str(d) + " 分钟）") if d > 1 else "") + "、" + tail
	else:
		var tail2: String
		if not a["lit"] and not b["lit"]:
			tail2 = "都暗"
		elif a["lit"] and b["lit"]:
			tail2 = "都亮"
		else:
			tail2 = "一边亮"
		s = "一样长、" + tail2
	if a["v7"] or b["v7"]:
		s += "、" + ("短" if a["v7"] else "长") + "的是 v7"
	return s

func _labels(A, f) -> Array:
	if A != null:
		return ["短", "长"] if shorter(f) != null else ["暗", "亮"]
	return ["左", "右"]

func notebook(moves: Array, f) -> Dictionary:
	var key := pattern(f)
	var A = obvious(f)
	var c := {"A": 0, "B": 0, "L": 0, "R": 0}
	var n := 0
	for m in moves:
		if pattern(m["fork"]) == key:
			c[rel(m["fork"], m["side"])] += 1
			n += 1
	return {"desc": describe(f), "labels": _labels(A, f), "a": c["A"] if A != null else c["L"], "b": c["B"] if A != null else c["R"], "total": n, "key": key}


# ---------- stations ----------
func is_station(f) -> bool:
	return f == EXIT or P["STATIONS"].find(f) >= 0

func stop_cost(f) -> int:
	var c: int = P["CAUGHT_MIN"]
	var s0: int = stretch_of(f) * int(P["STRETCH"])
	for g in range(s0, f):
		c += mini(LEVEL[g]["L"]["min"], LEVEL[g]["R"]["min"])
	return c

func threshold(f):
	if f == EXIT:
		return P["T_HIGH"]
	if is_station(f):
		return P["T_HIGH"] if stop_cost(f) >= P["COST_HIGH"] else P["T_LOW"]
	return null

func station_record(moves: Array, f) -> Dictionary:
	var Af = obvious(f)
	var c := {"A": 0, "B": 0, "L": 0, "R": 0}
	var n := 0
	for m in moves:
		var g = m["fork"]
		if is_station(g) and (obvious(g) != null) == (Af != null):
			c[rel(g, m["side"])] += 1
			n += 1
	return {"labels": _labels(Af, f), "a": c["A"] if Af != null else c["L"], "b": c["B"] if Af != null else c["R"], "total": n}

func basis(S: Dictionary, m: Dictionary) -> Dictionary:
	var pre := _slice(S["moves"], 0, int(m["basedOn"]))
	var f = m["fork"]
	var id = m["top"]
	var out := {"top": id, "side": m["pred"], "n": 0, "k": 0}
	if id == "short" or id == "ishort":
		for p in pre:
			var g = shorter(p["fork"])
			if g != null:
				out["n"] += 1
				if p["side"] == g:
					out["k"] += 1
		out["what"] = "近的"
	elif id == "dark" or id == "idark":
		for p in pre:
			var g = darker(p["fork"])
			if g != null:
				out["n"] += 1
				if p["side"] == g:
					out["k"] += 1
		out["what"] = "暗的"
	elif id == "pat" or id == "ipat":
		var nb := notebook(pre, f)
		out["desc"] = nb["desc"]
		out["labels"] = nb["labels"]
		out["n"] = nb["total"]
		out["k"] = nb["a"]
	elif id == "stn":
		var sr := station_record(pre, f)
		out["labels"] = sr["labels"]
		out["n"] = sr["total"]
		out["k"] = sr["a"]
	elif id == "v7":
		for p in pre:
			var g = v7side(p["fork"])
			if g != null:
				out["n"] += 1
				if p["side"] == g:
					out["k"] += 1
	elif id != null:
		out["n"] = pre.size()
		for p in pre:
			if p["side"] == m["pred"]:
				out["k"] += 1
	return out


# ---------- a session ----------
func new_session() -> Dictionary:
	return {"moves": [], "log": [], "nights": [], "commits": {}, "cache": new_cache(), "night": null, "revealed": false, "revealAt": null}

func stretch_of(f) -> int:
	return int(floorf(float(f) / float(P["STRETCH"])))

func _commit(S: Dictionary, t: int, f: int, at: int, how: String) -> Dictionary:
	var N: Dictionary = S["night"]
	var x := forecast(S["moves"], t, f, S["cache"])
	var c := {"step": t, "fork": f, "night": N["idx"], "at": at, "how": how, "side": x["side"], "conf": x["conf"], "basedOn": x["basedOn"], "top": x["top"], "robot": false, "station": is_station(f), "th": threshold(f)}
	if c["station"] and x["side"] != null and x["conf"] >= c["th"] and not LEVEL[f][x["side"]]["v7"]:
		c["robot"] = true
	S["commits"][t] = c
	return c

## returns false (after push_error) where JS throws
func _arrive(S: Dictionary) -> bool:
	var N: Dictionary = S["night"]
	var s: int = S["moves"].size()
	if N["fork"] + int(P["AHEAD"]) < int(P["FORKS"]):
		_commit(S, s + int(P["AHEAD"]), N["fork"] + int(P["AHEAD"]), N["t"], "arrive")
	var c = S["commits"].get(s)
	if c == null or c["fork"] != N["fork"]:
		push_error("missing commit for step " + str(s))
		return false
	N["here"] = c["side"] if c["robot"] else null
	return true

func _recommit_ahead(S: Dictionary, how: String, at: int) -> void:
	var N: Dictionary = S["night"]
	var s: int = S["moves"].size()
	for j in range(int(P["AHEAD"])):
		if N["fork"] + j < int(P["FORKS"]):
			_commit(S, s + j, N["fork"] + j, at, how)

func start_night(S: Dictionary) -> Dictionary:
	var idx: int = S["nights"].size()
	var N := {"idx": idx, "date": DATES[idx % DATES.size()], "t": 0, "fork": 0, "seen": 0, "heat": 0,
			"status": "walking", "catches": 0, "waves": 0, "firstStep": S["moves"].size(), "here": null, "consoleSeen": false, "revealNow": false}
	S["nights"].append(N)
	S["night"] = N
	_recommit_ahead(S, "pre", 0)
	_arrive(S)
	return N

func _end_night(S: Dictionary, why: String) -> void:
	var N: Dictionary = S["night"]
	N["status"] = why
	if not S["revealed"]:
		S["revealed"] = true
		S["revealAt"] = {"night": N["idx"], "why": "night"}
		N["revealNow"] = true

func heat(S: Dictionary):
	var N: Dictionary = S["night"]
	if N["status"] != "walking":
		return null
	N["seen"] += 1
	N["heat"] += 1
	if N["seen"] > int(P["SEEN"]):
		_end_night(S, "seen")
		return {"ended": true}
	return {"ended": false, "robot": N["here"], "fork": N["fork"], "station": is_station(N["fork"]), "temp": 37 if N["here"] != null else null}

func move(S: Dictionary, side, how = "self"):
	var N: Dictionary = S["night"]
	if N["status"] != "walking":
		return null
	if side != "L" and side != "R":
		push_error("bad side")
		return null
	var s: int = S["moves"].size()
	var c = S["commits"].get(s)
	var f: int = N["fork"]
	var sd: Dictionary = LEVEL[f][side]
	var wave: bool = how == "wave"
	var m := {"step": s, "night": N["idx"], "fork": f, "side": side, "how": "wave" if wave else "self", "v7": sd["v7"], "lit": sd["lit"], "min": sd["min"], "t0": N["t"],
			"pred": c["side"], "conf": c["conf"], "committedAt": c["at"], "commitHow": c["how"], "basedOn": c["basedOn"], "top": c["top"], "station": c["station"], "th": c["th"], "robot": N["here"], "caught": false}
	S["moves"].append({"side": side, "fork": f})
	S["log"].append(m)
	N["revealNow"] = false
	if wave:
		N["waves"] += 1
		N["t"] += int(P["WAVE_MIN"])
	if N["here"] != null and N["here"] == side:
		m["caught"] = true
		N["catches"] += 1
		var tc: int = N["t"]
		N["t"] += int(P["CAUGHT_MIN"])
		N["fork"] = stretch_of(f) * int(P["STRETCH"])
		m["t1"] = N["t"]
		if N["t"] >= int(P["WINDOW"]):
			_end_night(S, "home")
			return m
		_recommit_ahead(S, "back", tc)
		if not _arrive(S):
			return null
		return m
	N["t"] += sd["min"]
	N["fork"] = f + 1
	m["t1"] = N["t"]
	if sd["lit"]:
		N["seen"] += 1
		m["seenNow"] = true
		if N["seen"] > int(P["SEEN"]):
			_end_night(S, "seen")
			return m
	if N["fork"] == int(P["CONSOLE_FORK"]) and not N["consoleSeen"]:
		N["consoleSeen"] = true
		if not S["revealed"]:
			S["revealed"] = true
			S["revealAt"] = {"night": N["idx"], "why": "console"}
			N["revealNow"] = true
	if N["fork"] >= int(P["FORKS"]) and N["t"] <= int(P["WINDOW"]):
		_end_night(S, "shore")
		return m
	if N["t"] >= int(P["WINDOW"]):
		_end_night(S, "home")
		return m
	if not _arrive(S):
		return null
	return m


# ---------- exit (3D chapter) ----------
func commit_exit(S: Dictionary, at_min: int, bonus: float = 0.0) -> Dictionary:
	var n: int = S["moves"].size()
	var x := _forecast_at(S["moves"], n, EXIT, S["cache"], n)
	var conf: float = x["conf"]
	if x["side"] != null:
		conf = minf(float(P["CAP"]), conf + bonus)
	var e := {"step": n, "fork": EXIT, "at": at_min, "side": x["side"], "conf": conf, "basedOn": x["basedOn"], "top": x["top"], "station": true, "th": P["T_HIGH"],
			"robot": x["side"] != null and conf >= float(P["T_HIGH"]), "pred": x["side"]}
	S["exit"] = e
	return e

func resolve_exit(S: Dictionary, side):
	var E = S.get("exit")
	if E == null:
		push_error("no exit commit")
		return null
	if side != "L" and side != "R":
		push_error("bad side")
		return null
	var sd: Dictionary = LEVEL[EXIT][side]
	var caught: bool = E["robot"] and E["side"] == side
	var m := {"step": E["step"], "night": S["night"]["idx"] if S["night"] != null else null, "fork": EXIT, "side": side, "how": "self", "v7": sd["v7"], "lit": sd["lit"], "min": sd["min"], "t0": E["at"],
			"pred": E["pred"], "conf": E["conf"], "committedAt": E["at"], "commitHow": "exit", "basedOn": E["basedOn"], "top": E["top"], "station": true, "th": E["th"],
			"robot": E["side"] if E["robot"] else null, "caught": caught, "t1": E["at"] + sd["min"]}
	S["log"].append(m)
	return {"caught": caught, "match": is_match(m)}

func predicted_minutes(S: Dictionary, night_idx: int) -> int:
	var t := 0
	for m in S["log"]:
		if m["night"] == night_idx and m["fork"] < EXIT:
			if m["pred"] != null:
				t += LEVEL[m["fork"]][m["pred"]]["min"]
			else:
				t += LEVEL[m["fork"]][m["side"]]["min"]
	return t

func actual_minutes(S: Dictionary, night_idx: int) -> int:
	return S["nights"][night_idx]["t"]


# ---------- statistics ----------
func is_match(m: Dictionary):
	if m["pred"] != null:
		return m["pred"] == m["side"]
	return null

func match_rate(log: Array) -> Dictionary:
	var n := 0
	var k := 0
	for m in log:
		var x = is_match(m)
		if x == null:
			continue
		n += 1
		if x:
			k += 1
	return {"n": n, "k": k, "rate": (float(k) / float(n)) if n > 0 else null, "show": n >= int(P["MIN_SHOWN"])}

func rolling(log: Array, win: int) -> Array:
	var out: Array = []
	for i in range(log.size()):
		var r := match_rate(_slice(log, maxi(0, i - win + 1), i + 1))
		out.append(r["rate"] if r["n"] >= mini(win, int(P["MIN_SHOWN"])) else null)
	return out

func rate_text(r) -> String:
	if r == null or r["n"] == 0:
		return "还没有可比的步子"
	var s: String = str(r["n"]) + " 步里猜中 " + str(r["k"]) + " 步"
	if r["n"] >= int(P["MIN_SHOWN"]):
		return s + "（" + str(int(_round(100.0 * float(r["k"]) / float(r["n"])))) + "%）"
	return s

func hm(minute: int) -> String:
	var x: int = int(P["START_MIN"]) + minute
	return "%02d:%02d" % [int(floorf(float(x) / 60.0)) % 24, x % 60]

func best_time() -> int:
	var t := 0
	for f in range(int(P["FORKS"])):
		t += mini(LEVEL[f]["L"]["min"], LEVEL[f]["R"]["min"])
	return t
