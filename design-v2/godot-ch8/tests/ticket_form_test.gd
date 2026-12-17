extends SceneTree
## Checks scripts/ticket_form.gd against systems.json `tickets`.
## Run: godot --headless --path <project_dir> --script res://tests/ticket_form_test.gd

const Form = preload("res://scripts/ticket_form.gd")

var fails := 0
var n := 0


func _eq(name: String, got, want) -> void:
	n += 1
	if got != want:
		fails += 1
		print("FAIL %s\n  got:  %s\n  want: %s" % [name, str(got), str(want)])


func _ids(a: Array, only_ok := false) -> Array:
	var out: Array = []
	for r in a:
		if not only_ok or r["ok"]:
			out.append(r["id"])
	return out


func _init() -> void:
	var path := "res://chapters/ch8/systems.json"
	if not FileAccess.file_exists(path):
		path = "res://tests/systems.json"
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))["tickets"]
	var F = Form.new()
	var all_reach := {"dog": true, "care": true, "guide": true, "cleaner": true, "cart": true}

	_eq("actions all", F.actions(cfg, all_reach), ["patrol_line", "inspect", "clean", "clear", "escort"])
	_eq("actions basement", F.actions(cfg, {}), [])
	_eq("actions cleaner only", F.actions(cfg, {"cleaner": true}), ["clean"])
	_eq("actions dog only", F.actions(cfg, {"dog": true}), ["patrol_line", "inspect"])
	_eq("windows order", F.windows(cfg), ["now", "in3", "in6"])

	# nothing is true: only "routine" can be picked
	_eq("inspect offered", _ids(F.reasons(cfg, "inspect", {})), ["routine", "reading", "leak", "dark", "heat"])
	_eq("inspect ok none", _ids(F.reasons(cfg, "inspect", {}), true), ["routine"])
	_eq("clear ok none", _ids(F.reasons(cfg, "clear", {}), true), [])
	_eq("escort ok none", _ids(F.reasons(cfg, "escort", {}), true), [])
	# a fact makes its reason available, and only its reason
	_eq("leak makes leak", _ids(F.reasons(cfg, "patrol_line", {"leak": true}), true), ["routine", "leak"])
	_eq("wet makes wet", _ids(F.reasons(cfg, "clean", {"wet": true}), true), ["routine", "wet"])
	_eq("wet does not help inspect", _ids(F.reasons(cfg, "inspect", {"wet": true}), true), ["routine"])
	_eq("visitor makes escort", _ids(F.reasons(cfg, "escort", {"visitor": true}), true), ["visitor"])
	_eq("blocked makes clear", _ids(F.reasons(cfg, "clear", {"blocked": true}), true), ["blocked"])

	# priorities come from the reason
	var r: Dictionary = F.compose(cfg, "patrol_line", "now", "leak", {"leak": true}, all_reach, 0)
	_eq("leak ok", r["ok"], true)
	_eq("leak priority", r["priority"], 2)
	_eq("leak opts", r["opts"], {"delay_s": 0.0, "window_s": 120.0})
	r = F.compose(cfg, "inspect", "in6", "routine", {}, all_reach, 2)
	_eq("routine ok", r["ok"], true)
	_eq("routine priority", r["priority"], 4)
	_eq("routine delay", r["opts"]["delay_s"], 360.0)
	# refusals, first thing wrong
	_eq("full", F.compose(cfg, "inspect", "now", "routine", {}, all_reach, 3)["why"], "full")
	_eq("no taker", F.compose(cfg, "clean", "now", "routine", {}, {"dog": true}, 0)["why"], "action")
	_eq("reason not true", F.compose(cfg, "inspect", "now", "leak", {}, all_reach, 0)["why"], "reason")
	_eq("reason not for action", F.compose(cfg, "clean", "now", "leak", {"leak": true}, all_reach, 0)["why"], "reason")
	_eq("bad window", F.compose(cfg, "inspect", "soon", "routine", {}, all_reach, 0)["why"], "window")
	_eq("can open 2", F.can_open(cfg, 2), true)
	_eq("can open 3", F.can_open(cfg, 3), false)

	print("ticket_form checks %d, failures %d" % [n, fails])
	print("PASS ticket_form" if fails == 0 else "FAIL ticket_form")
	quit(0 if fails == 0 else 1)
