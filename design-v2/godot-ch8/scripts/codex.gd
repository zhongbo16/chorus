extends Node
## 档案 (Tab): the list on the left (locked entries say codex.locked), and on the right two columns per entry:
## 平's label in the cold HUD face, her note in a warmer hand, and what she measured under it.
## A small toast when an entry unlocks. Words from story.json `codex`.

var main
var S: Dictionary
var open := false
var sel := ""
var list_box: VBoxContainer
var right: VBoxContainer
var toast: Label
var toast_t := 0.0
var hand: SystemFont


func setup(m):
	main = m
	S = m.S
	hand = SystemFont.new()
	hand.font_names = PackedStringArray(["Kaiti SC", "STKaiti", "Songti SC", "Noto Serif CJK SC", "Noto Serif CJK JP"])
	toast = main.hud.lab("", 15, Color("ffd9a8"), main.hud.root)
	main.hud.place(toast, Vector2(0, 1), Vector2(28, -70))
	toast.size = Vector2(500, 30)
	toast.modulate.a = 0.0


func on_unlock(id: String):
	var e := entry(id)
	if e.is_empty():
		return
	toast.text = S.ui.codex_new % e.name
	toast.modulate.a = 1.0
	toast_t = 4.0
	if open:
		build()


func entry(id: String) -> Dictionary:
	for e in main.codex_entries():
		if e.id == id:
			return e
	return {}


func update(dt: float):
	if toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.8, 0.0, 1.0)


func toggle():
	if open:
		close()
	else:
		show()


func show():
	open = true
	main.player.frozen = true
	main.release_mouse_for_menu(true)
	if sel == "" or not main.codex.has(sel):
		for e in main.codex_entries():
			if main.codex.has(e.id):
				sel = e.id
				break
	build()


func close():
	open = false
	main.hud.codex_p.visible = false
	main.release_mouse_for_menu(false)
	main.player.frozen = false


func build():
	var H = main.hud
	var v: VBoxContainer = H.codex_p.get_child(0)
	H.clear(v)
	H.lab(S.codex.title, 20, Color(0.75, 0.8, 0.85), v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	list_box = VBoxContainer.new()
	list_box.custom_minimum_size = Vector2(250, 0)
	list_box.add_theme_constant_override("separation", 2)
	row.add_child(list_box)
	for e in main.codex_entries():
		var unlocked: bool = main.codex.has(e.id)
		var b := Button.new()
		b.text = e.name if unlocked else S.codex.locked
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not unlocked
		b.add_theme_font_size_override("font_size", int(14 * H.UI))
		b.add_theme_color_override("font_color", Color("ffd9a8") if e.id == sel else Color(0.8, 0.84, 0.88))
		b.add_theme_color_override("font_disabled_color", Color(0.4, 0.42, 0.45))
		var id: String = e.id
		b.pressed.connect(func():
			sel = id
			build())
		list_box.add_child(b)
	right = VBoxContainer.new()
	right.custom_minimum_size = Vector2(560, 0)
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var e := entry(sel)
	if e.is_empty() or not main.codex.has(sel):
		H.codex_p.visible = true
		return
	H.lab(e.name, 22, Color(0.95, 0.93, 0.88), right)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	right.add_child(cols)
	var a := VBoxContainer.new()
	a.custom_minimum_size = Vector2(240, 0)
	cols.add_child(a)
	H.lab(S.codex.columns.label, 12, Color(0.45, 0.6, 0.7), a)
	H.wrap_lab(e.label, 15, Color(0.6, 0.85, 0.95), a, 240)
	var b2 := VBoxContainer.new()
	b2.custom_minimum_size = Vector2(300, 0)
	cols.add_child(b2)
	H.lab(S.codex.columns.note, 12, Color(0.7, 0.55, 0.4), b2)
	var note: Label = H.wrap_lab(e.note, 16, Color(1.0, 0.87, 0.68), b2, 300)
	note.add_theme_font_override("font", hand)
	if String(e.get("measure", "")) != "":
		H.lab(S.codex.columns.measure, 12, Color(0.55, 0.7, 0.6), b2)
		H.wrap_lab(e.measure, 15, Color("9dffcf"), b2, 300)
	H.codex_p.visible = true


func key(k: int) -> bool:
	if not open:
		return false
	if k in [KEY_TAB, KEY_ESCAPE]:
		close()
		return true
	if k in [KEY_DOWN, KEY_UP, KEY_S, KEY_W]:
		var ids := []
		for e in main.codex_entries():
			if main.codex.has(e.id):
				ids.append(e.id)
		if ids.is_empty():
			return true
		var i := ids.find(sel)
		i = clampi(i + (1 if k in [KEY_DOWN, KEY_S] else -1), 0, ids.size() - 1)
		sel = ids[i]
		build()
	return true
