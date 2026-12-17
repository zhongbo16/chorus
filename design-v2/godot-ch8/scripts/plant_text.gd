extends RefCounted
## Builds the player-facing lines for the plant predictor from the templates in story.json (v2.slips).
## No text lives here: every word comes from the `slips` dictionary passed in.
## f = a forecast from plant_core (pending or log entry), b = plant_core.basis(PS, f).

const REEF_BASED := ["near", "far", "dark", "lit"]


func conf_text(conf) -> String:
	if conf == null:
		return ""
	return "%.2f" % float(conf)


func kind_name(slips: Dictionary, kind) -> String:
	if kind == null:
		return ""
	return str(slips["kind"].get(kind, ""))


func entry_name(slips: Dictionary, target: String, kind) -> String:
	if kind == null:
		return ""
	return str(slips["entry"].get(target, {}).get(kind, kind_name(slips, kind)))


func _fill(tpl: String, slips: Dictionary, b: Dictionary) -> String:
	return tpl.format({
		"kind": kind_name(slips, b.get("kind")),
		"n": str(int(b.get("n", 0))), "k": str(int(b.get("k", 0))),
		"reef_n": str(int(b.get("reef_n", 0))), "reef_k": str(int(b.get("reef_k", 0))),
	})


## The reason printed on a slip. Empty when the prediction has no leading expert.
func basis_line(slips: Dictionary, b: Dictionary) -> String:
	var top = b.get("top")
	if top == null:
		return ""
	if REEF_BASED.has(top) and int(b.get("reef_n", 0)) == 0:
		return str(slips["basis_short"][top])
	return _fill(str(slips["basis"][top]), slips, b)


## The same reason as a robot says it to her.
func say_line(slips: Dictionary, b: Dictionary) -> String:
	var top = b.get("top")
	if top == null:
		return ""
	return _fill(str(slips["say"][top]), slips, b)


## A printed slip as an array of lines.
## info = {"time": "03:41", "registered": bool, "robot": display name or "", "ticket": id text or "",
##         "unit_free": bool (false when it wanted a robot and none could take the wait)}.
func slip_lines(slips: Dictionary, f: Dictionary, b: Dictionary, info: Dictionary) -> Array:
	var who: String = str(slips["who_reg"]) if bool(info.get("registered", false)) else str(slips["who_unreg"])
	var target: String = str(f["target"])
	var pick = f.get("pick", f.get("pred"))
	var lines: Array = [str(slips["header"])]
	if pick == null:
		lines.append(str(slips["no_pick"]).format({
			"time": str(info.get("time", "")), "who": who, "target": str(slips["target"].get(target, target)),
		}))
		return lines
	var entry := entry_name(slips, target, pick)
	lines.append(str(slips["row"]).format({
		"time": str(info.get("time", "")), "who": who, "target": str(slips["target"].get(target, target)),
		"entry": entry, "conf": conf_text(f.get("conf")),
	}))
	if not bool(f.get("robot", false)):
		lines.append(str(slips["not_arranged"]))
	elif not bool(info.get("unit_free", true)) or str(info.get("robot", "")) == "":
		lines.append(str(slips["no_unit"]))
	else:
		lines.append(str(slips["arranged"]).format({
			"robot": str(info["robot"]), "id": str(info.get("ticket", "")), "entry": entry,
		}))
	var bl := basis_line(slips, b)
	if bl != "":
		lines.append(str(slips["basis_prefix"]) + bl)
	return lines
