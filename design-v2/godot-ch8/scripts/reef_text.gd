extends RefCounted
## Text builders ported from design-v2/reef/index.html (robotLine, nbText, stnText, rate text). Static functions only; no HTML tags.


static func side_name(side) -> String:
	if side == "L":
		return "左"
	if side == "R":
		return "右"
	return ""


## What the patroller says when it stops her: [basis sentence, count sentence (if any)].
## m is a log entry (or S.exit): needs fork, pred, basedOn, top.
static func basis_lines(C, S: Dictionary, m: Dictionary) -> Array:
	var x: Dictionary = C.basis(S, m)
	var near: bool = m["pred"] == C.shorter(m["fork"])
	var side: String = side_name(m["pred"])
	var lines: Array = []
	var top = x["top"]
	var n: int = x["n"]
	var k: int = x["k"]
	if top == "short":
		lines.append("您一般走近的那边。")
		if n != 0:
			lines.append("有长有短的岔口，您走过 " + str(n) + " 个，" + str(k) + " 个走的是近的。")
	elif top == "ishort":
		lines.append("您最近爱走远一点的那边。")
		if n != 0:
			lines.append("有长有短的岔口，您走过 " + str(n) + " 个，" + str(n - k) + " 个走的是远的。")
	elif top == "dark":
		lines.append("您一般不走有灯的地方。")
		if n != 0:
			lines.append("一边有灯的岔口，您走过 " + str(n) + " 个，" + str(k) + " 个走的是暗的。")
	elif top == "idark":
		lines.append("您最近不怕灯。")
		if n != 0:
			lines.append("一边有灯的岔口，您走过 " + str(n) + " 个，" + str(n - k) + " 个走的是亮的。")
	elif top == "pat" or top == "ipat":
		lines.append("这种岔口，您之前也是这么走的。" if top == "pat" else "这种岔口，您最近总是反着走。")
		if n != 0:
			lines.append(str(x["desc"]) + "的岔口，您走过 " + str(n) + " 次：" + str(x["labels"][0]) + "的 " + str(k) + " 次，" + str(x["labels"][1]) + "的 " + str(n - k) + " 次。")
	elif top == "stn":
		var what: String
		if C.shorter(m["fork"]) != null:
			what = "近的那边。" if near else "远的那边。"
		elif C.darker(m["fork"]) != null:
			what = "暗的那边。" if m["pred"] == C.darker(m["fork"]) else "亮的那边。"
		else:
			what = side + "边。"
		lines.append("到了站上，您一般走" + what)
		if n != 0:
			lines.append("巡检站上，您走过 " + str(n) + " 次：" + str(x["labels"][0]) + "的 " + str(k) + " 次，" + str(x["labels"][1]) + "的 " + str(n - k) + " 次。")
	elif top == "v7":
		lines.append("您喜欢旧礁。")
	else:
		var habit: bool = n != 0 and k * 2 >= n
		lines.append(("您平时走" + side + "边的。") if habit else ("您这个时候一般走" + side + "边。"))
		if n != 0:
			lines.append("您走过的 " + str(n) + " 步里，" + side + "边 " + str(k) + " 步。")
	return lines


## The count sentence only, "" if none.
static func basis_count(C, S: Dictionary, m: Dictionary) -> String:
	var l: Array = basis_lines(C, S, m)
	return l[1] if l.size() > 1 else ""


## Her notebook for fork f: class description + counts, then the station line when f is a station,
## then "first time" line when she has no record. (The prototype's extra "今晚已经被看见 N 次。" needs the night, so the caller adds it.)
static func notebook_lines(C, moves: Array, f) -> Array:
	var nb: Dictionary = C.notebook(moves, f)
	var out: Array = []
	var head: String = "上几次" + str(nb["desc"]) + "的时候，"
	if nb["total"] != 0:
		out.append(head + "我走过：" + str(nb["labels"][0]) + " " + str(nb["a"]) + " 次，" + str(nb["labels"][1]) + " " + str(nb["b"]) + " 次。")
	else:
		out.append(head + "我还没走过。")
	if C.is_station(f):
		var r: Dictionary = C.station_record(moves, f)
		var s: String = "这是巡检站。"
		if r["total"] != 0:
			s += "在站上，我走过：" + str(r["labels"][0]) + " " + str(r["a"]) + " 次，" + str(r["labels"][1]) + " " + str(r["b"]) + " 次。"
		else:
			s += "我还没在站上走过这种岔口。"
		out.append(s)
	if nb["total"] == 0:
		out.append("这是第一次碰到这种岔口。")
	return out


static func rate_text(C, log: Array) -> String:
	return C.rate_text(C.match_rate(log))
