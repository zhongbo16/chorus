extends RefCounted
## The in-plant route predictor (North Shore 2.0, step C). Port of spec/plant_core.py, function by function.
## No randomness, no clock, no engine nodes, no player-facing text. Records are Dictionary / Array.
## A choice has three kinds: door / over / under. The caller describes each choice with a context
## dictionary: {"target", "at", "dist": {kind: metres|null}|null, "lit": {kind: bool|null}|null,
## "prepared": [kind...], "open": {kind: bool} (optional)}.

var P: Dictionary = {
	"ETA": 1.0,          # sharpness of the expert weights
	"CAP": 0.90,         # confidence is never shown above this
	"T": 0.60,           # a robot is asked to wait only at or above this
	"RHO": 0.25,         # how much one reef fork counts next to one plant choice
	"NEAR_RATIO": 1.15,  # near/far vote only when the runner-up is at least this much longer/shorter
	"CLEAR_PRIOR": [3, 3],
	"CLEAR_SCORE": 2.5,
	"MIN_SHOWN": 3,
}
var KINDS: Array = ["door", "over", "under"]
var TARGETS: Array = ["plant", "turbine", "compute", "hall", "exit"]
var EXPERTS: Array = ["same", "freq", "fresh", "near", "far", "dark", "lit", "clear"]


func _round(x: float) -> float:
	return floorf(x * 1000000.0 + 0.5) / 1000000.0


## reef = {"short": {"n": int, "k": int}, "dark": {"n": int, "k": int}} or null.
## n = forks on the crossing where one side was shorter (darker); k = how often she took it.
func new_session(reef = null) -> Dictionary:
	if reef == null:
		reef = {"short": {"n": 0, "k": 0}, "dark": {"n": 0, "k": 0}}
	var prior := {}
	for e in EXPERTS:
		prior[e] = {"hits": 0.0, "votes": 0.0, "score": 0.0}
	var s: Dictionary = reef["short"]
	var d: Dictionary = reef["dark"]
	_put(prior, "near", float(s["k"]), float(s["n"]))
	_put(prior, "far", float(s["n"]) - float(s["k"]), float(s["n"]))
	_put(prior, "dark", float(d["k"]), float(d["n"]))
	_put(prior, "lit", float(d["n"]) - float(d["k"]), float(d["n"]))
	prior["clear"] = {"hits": float(P["CLEAR_PRIOR"][0]), "votes": float(P["CLEAR_PRIOR"][1]), "score": float(P["CLEAR_SCORE"])}
	return {"steps": [], "log": [], "pending": {}, "prior": prior, "reef": reef}


func _put(prior: Dictionary, e: String, k: float, n: float) -> void:
	if n > 0.0:
		prior[e] = {"hits": float(P["RHO"]) * k, "votes": float(P["RHO"]) * n, "score": (2.0 * k - n) / n}


func open_kinds(ctx: Dictionary) -> Array:
	var o = ctx.get("open")
	var out: Array = []
	for k in KINDS:
		if o == null or not (o is Dictionary) or bool(o.get(k, true)):
			out.append(k)
	return out


## One expert's pick for this choice, or null when it has nothing to say.
func expert_pick(e: String, steps: Array, ctx: Dictionary):
	var ok := open_kinds(ctx)
	var pick = null
	if e == "same":
		if steps.size() > 0:
			pick = steps[steps.size() - 1]["kind"]
	elif e == "freq":
		var c := {}
		for k in KINDS:
			c[k] = 0
		for s in steps:
			c[s["kind"]] += 1
		var best := 0
		for k in KINDS:
			best = maxi(best, int(c[k]))
		var tops: Array = []
		for k in KINDS:
			if int(c[k]) == best:
				tops.append(k)
		if best > 0 and tops.size() == 1:
			pick = tops[0]
	elif e == "fresh":
		var used: Array = []
		for s in steps:
			if not used.has(s["kind"]):
				used.append(s["kind"])
		if used.size() == 2:
			for k in KINDS:
				if not used.has(k):
					pick = k
					break
	elif e == "near" or e == "far":
		var dist = ctx.get("dist")
		var known: Array = []
		if dist is Dictionary:
			for k in ok:
				if dist.get(k) != null:
					known.append([float(dist[k]), KINDS.find(k), k])
		if known.size() >= 2:
			known.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
			var n := known.size()
			if e == "near":
				if known[1][0] >= known[0][0] * float(P["NEAR_RATIO"]):
					pick = known[0][2]
			else:
				if known[n - 1][0] >= known[n - 2][0] * float(P["NEAR_RATIO"]):
					pick = known[n - 1][2]
	elif e == "dark" or e == "lit":
		var lit = ctx.get("lit")
		var want := (e == "lit")
		var m: Array = []
		if lit is Dictionary:
			for k in ok:
				var v = lit.get(k)
				if typeof(v) == TYPE_BOOL and v == want:
					m.append(k)
		if m.size() == 1:
			pick = m[0]
	elif e == "clear":
		var prep = ctx.get("prepared")
		var m2: Array = []
		if prep is Array:
			for k in ok:
				if prep.has(k):
					m2.append(k)
		if m2.size() == 1:
			pick = m2[0]
	if pick != null and not ok.has(pick):
		return null
	return pick


## Each expert's record so far: the prior plus every resolved choice it voted on.
func state(PS: Dictionary) -> Dictionary:
	var st := {}
	for e in EXPERTS:
		var pr: Dictionary = PS["prior"][e]
		st[e] = {"hits": float(pr["hits"]), "votes": float(pr["votes"]), "score": float(pr["score"])}
	for m in PS["log"]:
		for e in EXPERTS:
			var pk = m["picks"][e]
			if pk == null:
				continue
			st[e]["votes"] += 1.0
			if pk == m["kind"]:
				st[e]["hits"] += 1.0
				st[e]["score"] += 1.0
			else:
				st[e]["score"] -= 1.0
	return st


func forecast(PS: Dictionary, ctx: Dictionary) -> Dictionary:
	var st := state(PS)
	var ok := open_kinds(ctx)
	var n_ok := ok.size()
	var mx := -1.0e300
	for e in EXPERTS:
		mx = maxf(mx, float(st[e]["score"]))
	var w := {}
	var q := {}
	for e in EXPERTS:
		w[e] = exp(float(P["ETA"]) * (float(st[e]["score"]) - mx))
		q[e] = (float(st[e]["hits"]) + 1.0) / (float(st[e]["votes"]) + 2.0)
	var picks := {}
	var p := {}
	for k in KINDS:
		p[k] = 0.0
	var ws := 0.0
	for e in EXPERTS:
		var pk = expert_pick(e, PS["steps"], ctx)
		picks[e] = pk
		if pk == null:
			continue
		for k in ok:
			if k == pk:
				p[k] += w[e] * (q[e] if n_ok > 1 else 1.0)
			else:
				p[k] += w[e] * (1.0 - q[e]) / float(n_ok - 1)
		ws += w[e]
	for k in KINDS:
		if ws > 0.0:
			p[k] = _round(p[k] / ws)
		else:
			p[k] = _round(1.0 / float(n_ok)) if (ok.has(k) and n_ok > 0) else 0.0
	var best := 0.0
	if n_ok > 0:
		best = -1.0e300
		for k in KINDS:
			best = maxf(best, float(p[k]))
	var tops: Array = []
	for k in ok:
		if p[k] == best:
			tops.append(k)
	var pick = null
	if tops.size() == 1 and ws > 0.0:
		pick = tops[0]
	var conf = null
	if pick != null:
		conf = _round(minf(float(P["CAP"]), best))
	var top = null
	var topv := 0.0
	if pick != null:
		for e in EXPERTS:
			if picks[e] == pick:
				var v: float = w[e] * (q[e] - 1.0 / float(maxi(1, n_ok)))
				if v > topv:
					topv = v
					top = e
	return {
		"target": ctx["target"], "pick": pick, "conf": conf, "p": p, "top": top,
		"robot": pick != null and conf >= float(P["T"]), "th": P["T"],
		"basedOn": PS["steps"].size(), "picks": picks,
	}


## Write the prediction for ctx.target now. Overwrites an earlier prediction for that target.
func commit(PS: Dictionary, ctx: Dictionary) -> Dictionary:
	var f := forecast(PS, ctx)
	f["at"] = ctx.get("at")
	var prep = ctx.get("prepared")
	f["prepared_n"] = prep.size() if prep is Array else 0
	PS["pending"][ctx["target"]] = f
	return f


## She entered `target` by a route of this kind. Returns null if nothing was committed for it.
func resolve(PS: Dictionary, target: String, kind: String, at = null):
	if not PS["pending"].has(target) or not KINDS.has(kind):
		return null
	var f: Dictionary = PS["pending"][target]
	PS["pending"].erase(target)
	var matched = null
	if f["pick"] != null:
		matched = (f["pick"] == kind)
	var waited: bool = bool(f["robot"]) and f["pick"] == kind
	var m := {
		"target": target, "kind": kind, "at": at, "pred": f["pick"], "conf": f["conf"], "robot": f["robot"],
		"top": f["top"], "picks": f["picks"], "basedOn": f["basedOn"], "committedAt": f["at"],
		"match": matched, "waited": waited, "prepared_n": f["prepared_n"],
	}
	PS["steps"].append({"target": target, "kind": kind})
	PS["log"].append(m)
	return {"match": matched, "waited": waited}


## Numbers behind a prediction, for the text builders. m is a pending forecast or a log entry.
func basis(PS: Dictionary, m: Dictionary) -> Dictionary:
	var top = m["top"]
	var pick = m["pick"] if m.has("pick") else m.get("pred")
	var based: int = int(m["basedOn"])
	var pre: Array = PS["steps"].slice(0, based)
	var out := {"top": top, "kind": pick, "n": 0, "k": 0, "reef_n": 0, "reef_k": 0}
	if top == "same":
		out["n"] = 1
		out["k"] = 1
	elif top == "freq":
		out["n"] = pre.size()
		var c := 0
		for s in pre:
			if s["kind"] == pick:
				c += 1
		out["k"] = c
	elif top == "fresh":
		out["n"] = pre.size()
		out["k"] = 2
	elif top == "near" or top == "far":
		var s2: Dictionary = PS["reef"]["short"]
		out["reef_n"] = s2["n"]
		out["reef_k"] = s2["k"] if top == "near" else s2["n"] - s2["k"]
	elif top == "dark" or top == "lit":
		var d2: Dictionary = PS["reef"]["dark"]
		out["reef_n"] = d2["n"]
		out["reef_k"] = d2["k"] if top == "dark" else d2["n"] - d2["k"]
	elif top == "clear":
		out["n"] = m.get("prepared_n", 0)
		out["k"] = out["n"]
	if top == "near" or top == "far" or top == "dark" or top == "lit":
		var lg: Array = PS["log"].slice(0, based)
		for x in lg:
			var pk = x["picks"][top]
			if pk != null:
				out["n"] += 1
				if pk == x["kind"]:
					out["k"] += 1
	return out


func match_rate(log: Array) -> Dictionary:
	var n := 0
	var k := 0
	for m in log:
		if m["match"] == null:
			continue
		n += 1
		if m["match"]:
			k += 1
	var rate = null
	if n > 0:
		rate = float(k) / float(n)
	return {"n": n, "k": k, "rate": rate, "show": n >= int(P["MIN_SHOWN"])}
