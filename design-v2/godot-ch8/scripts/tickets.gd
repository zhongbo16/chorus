extends RefCounted
## The work-ticket bus (北岸 2.0, step B). Pure logic, like reef_core.gd: no nodes, no scene, no clock of its own.
## The host passes the time, a snapshot of the robots and a travel function; the bus answers with events.
## Every number comes from systems.json `tickets` (passed in). A ticket is the bible's four fields (object, action,
## window, reason) plus priority, assignee(s), state, created time, source and the stamp.

var cfg: Dictionary
var tickets: Array = []          # every ticket ever opened, oldest first
var next_id := 0
var faults := {}                 # device id -> [fault times]

const OPEN := ["queued", "assigned", "enroute", "working", "blocked", "unassigned"]


func _init(c: Dictionary):
	cfg = c
	next_id = int(c.id_start)


func is_open(t: Dictionary) -> bool:
	return t.state in OPEN


func takers(action: String) -> Array:
	return cfg.actions.get(action, {}).get("takers", [])


func work_s(action: String) -> float:
	return float(cfg.actions.get(action, {}).get("work_s", 0.0))


func get_t(id: int):
	for t in tickets:
		if int(t.id) == id:
			return t
	return null


## Open a ticket. opts: robots (how many), at (a point [x,y,z] the robots go to), device, about ("player"), hold_s,
## delay_s, window_s, reserve (a robot id that gets it when free), no_merge, no_auto (never auto-reset).
## A live ticket with the same object and action absorbs the new one (state "merged" on the newcomer).
func open(source: String, object: String, action: String, reason: String, priority: int, now: float, opts := {}) -> Dictionary:
	if not opts.get("no_merge", false):
		for t in tickets:
			if is_open(t) and t.object == object and t.action == action:
				var m := make(source, object, action, reason, priority, now, opts)
				m.state = "merged"
				m.merged_into = t.id
				tickets.append(m)
				if priority < int(t.priority):
					t.priority = priority
				return t
	var t := make(source, object, action, reason, priority, now, opts)
	tickets.append(t)
	return t


func make(source: String, object: String, action: String, reason: String, priority: int, now: float, opts: Dictionary) -> Dictionary:
	var ws: float = now + float(opts.get("delay_s", 0.0))
	if reason == "routine":
		ws = maxf(ws, now + float(cfg.routine_min_delay_s))
	var wl := float(opts.get("window_s", cfg.window_len_s))
	if cfg.actions.get(action, {}).get("lasts", "") in ["until_resolved", "route"] or opts.get("open_ended", false):
		wl = 1e9
	var t := {"id": next_id, "source": source, "object": object, "action": action, "reason": reason, "priority": priority,
		"window": [ws, ws + wl], "created": now, "state": "queued", "assignee": [], "robots": int(opts.get("robots", 1)),
		"at": opts.get("at", null), "device": opts.get("device", ""), "about": opts.get("about", ""), "hold_s": float(opts.get("hold_s", 0.0)),
		"reserve": opts.get("reserve", ""), "no_auto": opts.get("no_auto", false), "stamp": true, "eta": -1.0, "arrived": [], "result": "",
		"closed": -1.0, "zone": opts.get("zone", ""), "takers": opts.get("takers", null)}
	next_id += 1
	return t


## Count a fault on a device. Returns true when this one escalates (the third within the window).
func fault(device: String, now: float) -> bool:
	var R: Dictionary = cfg.repeat_fault
	var list: Array = faults.get(device, [])
	list = list.filter(func(x): return now - float(x) <= float(R.within_s))
	list.append(now)
	faults[device] = list
	return list.size() >= int(R.count)


func escalate(t: Dictionary):
	var R: Dictionary = cfg.repeat_fault
	t.priority = int(R.escalate_to)
	t.robots = int(R.robots)
	t.hold_s = float(R.hold_s)


func busy(pri: int) -> bool:
	return pri in cfg.busy_priorities.map(func(x): return int(x))


## One assignment pass. robots: [{id, type, job (ticket id or -1), job_pri (99 if none)}] — updated in place.
## travel: Callable(robot_id, ticket) -> seconds, or < 0 when that robot cannot reach the ticket's object.
## Returns events: {kind: assign|preempt|expire|unassigned, ticket, robot?, from?}.
func tick(now: float, robots: Array, travel: Callable) -> Array:
	var ev := []
	var live := tickets.filter(func(t): return is_open(t))
	live.sort_custom(func(a, b): return [int(a.priority), float(a.created), int(a.id)] < [int(b.priority), float(b.created), int(b.id)])
	for t in live:
		if t.arrived.is_empty() and now > float(t.window[1]) and t.state != "unassigned":
			t.state = "expired"
			t.closed = now
			for rid in t.assignee:
				for r in robots:
					if r.id == rid:
						r.job = -1
						r.job_pri = 99
			ev.append({"kind": "expire", "ticket": t})
			continue
		if now < float(t.window[0]):
			continue
		while t.assignee.size() < int(t.robots):
			var best = null
			var best_s := INF
			var reachable_any := false
			for r in robots:
				var tk: Array = t.takers if t.takers != null else takers(t.action)
				if not (r.type in tk) or r.id in t.assignee:
					continue
				if t.reserve != "" and r.id != t.reserve:
					continue
				var s: float = travel.call(r.id, t)
				if s < 0.0:
					continue
				reachable_any = true
				var free: bool = int(r.job) < 0
				var pre: bool = not free and not busy(int(r.job_pri)) and int(t.priority) < int(r.job_pri)
				if not (free or pre):
					continue
				if s < best_s:
					best_s = s
					best = r
			if best == null:
				if not reachable_any and t.assignee.is_empty() and t.state != "unassigned":
					t.state = "unassigned"
					ev.append({"kind": "unassigned", "ticket": t})
				break
			if int(best.job) >= 0:
				var old = get_t(int(best.job))
				if old != null:
					old.assignee.erase(best.id)
					if old.assignee.is_empty() and is_open(old):
						old.state = "queued"
						old.arrived.clear()
					ev.append({"kind": "preempt", "ticket": old, "robot": best.id, "by": t})
			best.job = int(t.id)
			best.job_pri = int(t.priority)
			t.assignee.append(best.id)
			t.state = "assigned"
			t.eta = best_s
			ev.append({"kind": "assign", "ticket": t, "robot": best.id})
	return ev


## The robot reached the object.
func arrive(t: Dictionary, rid: String):
	if not (rid in t.arrived):
		t.arrived.append(rid)
	if t.state in ["assigned", "enroute"]:
		t.state = "working"


func set_state(t: Dictionary, s: String):
	if is_open(t):
		t.state = s


## Close: result "done" (state done), "not_found" (done), "unconfirmed", "expired".
func close(t: Dictionary, result: String, now: float):
	t.result = result
	t.closed = now
	t.state = "unconfirmed" if result == "unconfirmed" else ("expired" if result == "expired" else "done")


## Reset tickets nobody has finished confirming within unconfirmed_after_s of the fault.
func overdue(now: float) -> Array:
	var out := []
	for t in tickets:
		if is_open(t) and t.action == "reset" and not t.no_auto and now - float(t.created) >= float(cfg.unconfirmed_after_s):
			out.append(t)
	return out


func live() -> Array:
	var l := tickets.filter(func(t): return is_open(t))
	l.sort_custom(func(a, b): return [int(a.priority), float(a.created)] < [int(b.priority), float(b.created)])
	return l


func of_robot(rid: String):
	for t in tickets:
		if is_open(t) and rid in t.assignee:
			return t
	return null
