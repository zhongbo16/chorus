extends RefCounted
## The ticket composer's rules (North Shore 2.0, step B part 2). Pure logic, no nodes, no text.
## It answers three questions for the terminal screen: which actions she may ask for at an object,
## which reasons are true enough to pick, and what the bus should be told when she submits.
##
## cfg   = systems.json `tickets`.
## reach = {robot_type: bool}: which robot types can get to the chosen object at all (from the nav graphs).
## facts = what is true at the chosen object right now, supplied by the host:
##         {"reading", "wet", "leak", "dark", "heat", "visitor", "blocked"} -> bool. Missing means false.
## A reason with no fact of its own ("routine") is always available.

const FACT_FREE := ["routine"]


## Player actions for which at least one robot type that may take them can reach the object.
func actions(cfg: Dictionary, reach: Dictionary) -> Array:
	var out: Array = []
	for a in cfg["player_actions"]:
		var takers: Array = cfg["actions"].get(a, {}).get("takers", [])
		for t in takers:
			if bool(reach.get(t, false)):
				out.append(a)
				break
	return out


## Reasons offered for an action, in the order of `reason_for_action`: [{"id", "ok", "priority"}].
## ok == false means the screen shows it greyed with its `need` line.
func reasons(cfg: Dictionary, action: String, facts: Dictionary) -> Array:
	var out: Array = []
	for r in cfg["reason_for_action"].get(action, []):
		var ok: bool = FACT_FREE.has(r) or bool(facts.get(r, false))
		out.append({"id": r, "ok": ok, "priority": int(cfg["reason_priority"].get(r, 4))})
	return out


## Window ids ordered by how soon they start.
func windows(cfg: Dictionary) -> Array:
	var ids: Array = cfg["window_start_s"].keys()
	ids.sort_custom(func(a, b): return float(cfg["window_start_s"][a]) < float(cfg["window_start_s"][b]))
	return ids


func can_open(cfg: Dictionary, player_open: int) -> bool:
	return player_open < int(cfg["player_open_max"])


## Check a filled form. Returns {"ok", "why", "priority", "opts"}.
## why: "" when ok, else "full" | "action" | "reason" | "window" (the first thing that is wrong).
## opts goes to the bus as it is: {"delay_s", "window_s"}.
func compose(cfg: Dictionary, action: String, window: String, reason: String, facts: Dictionary, reach: Dictionary, player_open: int) -> Dictionary:
	var bad := {"ok": false, "why": "", "priority": 0, "opts": {}}
	if not can_open(cfg, player_open):
		bad["why"] = "full"
		return bad
	if not actions(cfg, reach).has(action):
		bad["why"] = "action"
		return bad
	var pri := 0
	var found := false
	for r in reasons(cfg, action, facts):
		if r["id"] == reason:
			found = bool(r["ok"])
			pri = int(r["priority"])
			break
	if not found:
		bad["why"] = "reason"
		return bad
	if not cfg["window_start_s"].has(window):
		bad["why"] = "window"
		return bad
	return {"ok": true, "why": "", "priority": pri,
		"opts": {"delay_s": float(cfg["window_start_s"][window]), "window_s": float(cfg["window_len_s"])}}
