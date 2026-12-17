extends Node
## Node-graph dialogues from story.json `dialogues` (say, say_if, say_cycle, menu, input, options[].reply/sets/next,
## timeout/on_timeout, repeat, after/after_next, once, requires_phase, before_phase). Also runs ad-hoc menus
## (the patroller's intercept) through ask(). While a menu is open the mouse is released so options can be clicked;
## keys 1-4 always work.

var main
var S: Dictionary
var active := ""             # dialogue id ("" = none; "_ask" for ad-hoc menus)
var node_id := ""
var visited := {}            # "dlg/node" -> times
var done_once := {}          # dialogue id -> true after it reached "end" once
var cycle_i := {}
var menu_open := false
var menu_opts: Array = []
var menu_t := 0.0
var menu_timeout := 0.0
var menu_on_timeout := ""
var menu_vars := {}
var menu_cb := Callable()    # ad-hoc: called with option dict
var answered := {}           # "dlg/node" -> number of options picked there (for `after`)
var choices: Array = []      # [dialogue, node, option id, index] in order (Cheng's pre-answer rule uses this)
var end_cb := Callable()
var ran := false             # the dialogue actually ran its nodes (not just the before_phase lines)
# Cheng Yao's pre-answers
var pre_on := false          # this menu is a `pre` menu
var pre_idx := -1            # the option he predicted
var pre_spoken := false      # he has started saying its reply
var pre_n := 0               # pre-answers spoken this chapter
var pre_hits := 0            # ...that she then picked
var pre_log: Array = []      # [node, predicted index, picked index]


func setup(m):
	main = m
	S = m.S
	main.hud.menu_clicked.connect(pick)


func busy() -> bool:
	return active != ""


## Start dialogue `id`. Returns false if it does not exist.
func start(id: String, cb := Callable()) -> bool:
	if not S.dialogues.has(id) or active != "":
		return false
	var D: Dictionary = S.dialogues[id]
	active = id
	ran = false
	end_cb = cb
	main.on_dialogue_start(id)
	if D.has("requires_phase") and not main.phase_reached(D.requires_phase):
		main.runner.now(D.get("before_phase", []), {}, finish)
		return true
	for c in D.get("codex", []):
		main.codex_unlock(c)
	var first: String = D.start
	if done_once.get(id, false):
		first = ""
		if D.nodes.has("again"):
			first = "again"
		else:
			for k in D.nodes:
				if D.nodes[k].get("repeat", false):
					first = k
					break
		if first == "":
			# a conversation that happens once (Cheng Yao, the console): nothing more to say
			active = ""
			main.on_dialogue_end(id)
			return false
	ran = true
	go(first)
	return true


func go(nid: String):
	if nid == "" or nid == "end":
		finish()
		return
	var D: Dictionary = S.dialogues[active]
	if not D.nodes.has(nid):
		push_error("dialogue %s: no node %s" % [active, nid])
		finish()
		return
	var N: Dictionary = D.nodes[nid]
	var key := active + "/" + nid
	if N.get("once", false) and visited.get(key, 0) > 0:
		finish()
		return
	visited[key] = visited.get(key, 0) + 1
	node_id = nid
	var vars: Dictionary = main.dialogue_vars(active, nid)
	var steps: Array = []
	steps.append_array(N.get("say", []))
	for c in N.get("say_if", []):
		var v = main.flags.get(c.flag)
		var ok := false
		if c.has("eq"):
			ok = v == c.eq
		elif c.has("gt"):
			ok = v != null and float(v) > float(c.gt)
		if ok:
			steps.append_array(c.steps)
	if N.has("say_cycle"):
		var i: int = cycle_i.get(key, 0)
		steps.append(N.say_cycle[i % N.say_cycle.size()])
		cycle_i[key] = i + 1
	apply_sets(N.get("sets", {}))                      # lane F: a node may set flags (cheng_roof/leave)
	steps = main.roof.node_steps(active, nid, steps)    # lane F: lines added at run time (cheng_add, copies_add)
	if N.get("menu", false):
		main.runner.run(steps, vars, func(): open_menu(N, vars))
	elif N.has("input"):
		main.runner.run(steps, vars, func(): main.open_input_gate(active, N, vars))
	else:
		main.runner.run(steps, vars, func(): go(N.get("next", "end")))


func open_menu(N: Dictionary, vars: Dictionary):
	menu_opts = N.options
	menu_vars = vars
	menu_timeout = float(N.get("timeout", 0))
	menu_on_timeout = N.get("on_timeout", "")
	menu_cb = Callable()
	pre_on = N.get("pre", false) and S.dialogues[active].has("pre")
	pre_idx = predict(menu_opts) if pre_on else -1
	pre_spoken = false
	show_menu()


## The option position she has chosen most often in this chapter's earlier menus (ties: lowest index; no history: 0).
## Options marked no_pre are never predicted: then the first option that is not no_pre.
func predict(opts: Array) -> int:
	var count := {}
	for c in choices:
		var i: int = int(c[3])
		if i >= 0 and i < opts.size():
			count[i] = count.get(i, 0) + 1
	var best := 0
	var best_n := -1
	for i in opts.size():
		if count.get(i, 0) > best_n:
			best_n = count.get(i, 0)
			best = i
	if opts[best].get("no_pre", false):
		for i in opts.size():
			if not opts[i].get("no_pre", false):
				return i
	return best


## Ad-hoc menu (not a dialogue node): options [{id, text, ...}], cb(option) when chosen or timed out.
func ask(options: Array, timeout: float, on_timeout: String, cb: Callable):
	active = "_ask"
	pre_on = false
	node_id = ""
	menu_opts = options
	menu_vars = {}
	menu_timeout = timeout
	menu_on_timeout = on_timeout
	menu_cb = cb
	show_menu()


func show_menu():
	menu_open = true
	menu_t = 0.0
	main.hud.menu(menu_opts.map(func(o): return o.text), menu_timeout)
	main.release_mouse_for_menu(true)


func update(dt: float):
	if not menu_open:
		return
	menu_t += dt
	if pre_on and not pre_spoken and pre_idx >= 0 and menu_t >= float(S.dialogues[active].pre.delay):
		# he answers before she has chosen: the reply of the option he predicts, while the menu stays open
		pre_spoken = true
		pre_n += 1
		main.runner.run(menu_opts[pre_idx].get("reply", []), menu_vars)
	if menu_timeout > 0.0:
		main.hud.menu_time(1.0 - menu_t / menu_timeout)
		if menu_t >= menu_timeout:
			var idx := 0
			for i in menu_opts.size():
				if menu_opts[i].id == menu_on_timeout:
					idx = i
			pick(idx, true)


func key(k: int) -> bool:
	if not menu_open:
		return false
	if k >= KEY_1 and k <= KEY_9:
		var i := k - KEY_1
		if i < menu_opts.size():
			pick(i)
		return true
	return false


func pick(i: int, timed_out := false):
	if not menu_open or i < 0 or i >= menu_opts.size():
		return
	menu_open = false
	main.hud.menu_hide()
	main.release_mouse_for_menu(false)
	var o: Dictionary = menu_opts[i]
	main.sfx.cue("talk")
	if menu_cb.is_valid():
		var cb := menu_cb
		menu_cb = Callable()
		active = ""
		cb.call(o, timed_out)
		return
	var key := active + "/" + node_id
	answered[key] = answered.get(key, 0) + 1
	choices.append([active, node_id, o.id, i])
	apply_sets(o.get("sets", {}))
	var D: Dictionary = S.dialogues[active]
	var N: Dictionary = D.nodes[node_id]
	var nxt: String = o.get("next", N.get("next", "end"))
	if N.get("repeat", false) and not o.has("next"):
		nxt = node_id
		if N.has("after") and answered[key] >= int(N.after):
			nxt = N.get("after_next", "end")
	main.on_option(active, node_id, o)
	if pre_on and pre_spoken:
		pre_log.append([node_id, pre_idx, i])
		pre_on = false
		if i == pre_idx:
			pre_hits += 1
			main.runner.run(main.roof.option_steps(active, node_id, o, []), menu_vars, func(): go(nxt))        # he already said it; go on when he is done
		else:
			main.runner.clear()
			var steps: Array = S.dialogues[active].pre.miss.duplicate()
			steps.append_array(opt_reply(o))
			main.runner.run(steps, menu_vars, func(): go(nxt))
		return
	pre_on = false
	main.runner.run(opt_reply(o), menu_vars, func(): go(nxt))


## An option's reply: `reply_if` (lane F) replaces `reply` when its variable is above `gt`; then the lines added at run time.
func opt_reply(o: Dictionary) -> Array:
	var steps: Array = o.get("reply", [])
	for c in o.get("reply_if", []):
		if float(str(menu_vars.get(c["var"], "0"))) > float(c.get("gt", 0)):
			steps = c.steps
			break
	return main.roof.option_steps(active, node_id, o, steps)


func apply_sets(sets: Dictionary):
	for f in sets:
		var v = sets[f]
		if v is String and v.begins_with("+"):
			main.set_flag(f, int(main.flags.get(f, 0)) + int(v.substr(1)))
		else:
			main.set_flag(f, v)


func finish():
	var id := active
	if id != "" and id != "_ask" and S.dialogues.has(id) and ran:
		for st in S.dialogues[id].get("after", []):
			main.runner.exec(st)
	if id != "" and id != "_ask":
		done_once[id] = true
	active = ""
	node_id = ""
	menu_open = false
	main.hud.menu_hide()
	if id != "" and id != "_ask":
		main.on_dialogue_end(id)
	if end_cb.is_valid():
		var cb := end_cb
		end_cb = Callable()
		cb.call()


func abort():
	if menu_open:
		main.hud.menu_hide()
		main.release_mouse_for_menu(false)
	menu_open = false
	active = ""
	node_id = ""
	menu_cb = Callable()
	end_cb = Callable()
