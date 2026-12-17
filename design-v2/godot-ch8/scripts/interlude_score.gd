extends CanvasLayer
## Interlude 「谱」: the night drawn as a score. Black field, one staff line, a bar per step of the night that
## reached the shore and a double bar before the doors. Left = above the line, right = below. Hollow = what it
## wrote in advance, filled = what she walked; a hit puts the filled note inside the hollow one; a stop is a rest
## and the stretch repeats; a wave step carries a small tilde. All from the real log. Words from story.interlude.

var main
var S: Dictionary
var data: Dictionary
var done_cb: Callable
var canvas: Staff
var shown := 0
var t := 0.0
var step_t := 0.55
var text_box: VBoxContainer
var phase := "notes"       # notes -> text -> wait
var font: SystemFont
var hits := 0
var misses := 0


class Staff extends Control:
	var entries: Array = []
	var shown := 0
	var font: Font
	var legend := {}
	var show_legend := false

	func _draw():
		var W := size.x
		var H := size.y
		var y0 := H * 0.36
		var n: int = maxi(1, entries.size())
		var x0 := W * 0.06
		var w := (W * 0.88) / n
		var ink := Color(0.86, 0.84, 0.78)
		var faint := Color(0.86, 0.84, 0.78, 0.35)
		draw_line(Vector2(x0, y0), Vector2(x0 + w * n, y0), faint, 1.5, true)
		var repeat_next := false
		for i in mini(shown, entries.size()):
			var m: Dictionary = entries[i]
			var bx := x0 + i * w
			var exitbar := int(m.fork) >= 15
			if exitbar:
				draw_line(Vector2(bx - 4, y0 - 34), Vector2(bx - 4, y0 + 34), ink, 1.2, true)
				draw_line(Vector2(bx, y0 - 34), Vector2(bx, y0 + 34), ink, 3.0, true)
			else:
				draw_line(Vector2(bx, y0 - 28), Vector2(bx, y0 + 28), faint, 1.0, true)
			if repeat_next:
				draw_line(Vector2(bx + 3, y0 - 28), Vector2(bx + 3, y0 + 28), ink, 2.5, true)
				draw_circle(Vector2(bx + 9, y0 - 8), 2.2, ink)
				draw_circle(Vector2(bx + 9, y0 + 8), 2.2, ink)
				repeat_next = false
			if font:
				draw_string(font, Vector2(bx + 3, y0 + 52), str(int(m.fork) + 1) if not exitbar else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, faint)
			var cx := bx + w * 0.5
			var ya := y0 - 18.0 if m.side == "L" else y0 + 18.0
			if m.get("pred") != null:
				var yp := y0 - 18.0 if m.pred == "L" else y0 + 18.0
				draw_arc(Vector2(cx, yp), 9.0, 0.0, TAU, 32, ink, 1.6, true)
			draw_circle(Vector2(cx, ya), 5.5, ink)
			draw_line(Vector2(cx + 5.2, ya), Vector2(cx + 5.2, ya - 26.0 if m.side == "R" else ya + 26.0), ink, 1.2, true)
			if m.get("how", "") == "wave" and font:
				draw_string(font, Vector2(cx - 7, y0 - 40), "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
			if m.get("caught", false):
				# a rest: a small zigzag on the line after the note, and the stretch repeats
				var rx := cx + w * 0.3
				var pts := PackedVector2Array([Vector2(rx - 3, y0 - 12), Vector2(rx + 3, y0 - 5), Vector2(rx - 3, y0 + 2), Vector2(rx + 3, y0 + 9)])
				draw_polyline(pts, ink, 2.0, true)
				repeat_next = true
		if show_legend and font:
			var lx := x0
			var ly := H * 0.9
			var items := [["pred", "hollow"], ["actual", "filled"], ["caught", "rest"], ["wave", "tilde"]]
			for it in items:
				var c := Vector2(lx + 8, ly - 5)
				match it[1]:
					"hollow": draw_arc(c, 7.0, 0.0, TAU, 24, ink, 1.4, true)
					"filled": draw_circle(c, 5.0, ink)
					"rest": draw_polyline(PackedVector2Array([c + Vector2(-3, -8), c + Vector2(3, -2), c + Vector2(-3, 4), c + Vector2(3, 9)]), ink, 1.8, true)
					"tilde": draw_string(font, c + Vector2(-6, 7), "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
				draw_string(font, Vector2(lx + 22, ly), legend.get(it[0], ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, faint)
				lx += 140


func start(m, d: Dictionary, cb: Callable):
	main = m
	S = m.S
	data = d
	done_cb = cb
	layer = 20
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Songti SC", "STSong", "Noto Serif CJK SC", "Noto Serif CJK JP", "Noto Sans CJK SC"])
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = S.interlude.title
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 40
	title.offset_bottom = 110
	add_child(title)
	canvas = Staff.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.entries = d.entries
	canvas.font = font
	canvas.legend = S.interlude.legend
	add_child(canvas)
	text_box = VBoxContainer.new()
	text_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	text_box.offset_top = 0
	text_box.anchor_top = 0.55
	text_box.anchor_bottom = 0.86
	text_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	text_box.add_theme_constant_override("separation", 10)
	add_child(text_box)
	for e in d.entries:
		if e.get("pred") != null and e.pred == e.side:
			hits += 1
		elif e.get("pred") != null:
			misses += 1
	if main.testing:
		step_t = 0.05
	main.hud.root.visible = false
	main.player.frozen = true


func line(text: String, size := 20, col := Color(0.86, 0.84, 0.78)):
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	text_box.add_child(l)
	create_tween().tween_property(l, "modulate:a", 1.0, 0.8 if not main.testing else 0.01)


func _process(dt: float):
	t += dt
	if phase == "notes":
		if t >= step_t:
			t = 0.0
			if shown < data.entries.size():
				var m: Dictionary = data.entries[shown]
				main.sfx.score_note(m.side, m.get("pred"))
				shown += 1
				canvas.shown = shown
				canvas.queue_redraw()
			else:
				phase = "text"
				t = 0.0
				show_text()


func show_text():
	var I: Dictionary = S.interlude
	var vars := {"night_date": data.night.date, "t_start": data.t_start, "t_end": data.t_end, "n": str(data.n), "k": str(data.k)}
	for l in I.lines:
		line(main.runner.fill(l, vars))
	if misses > 0:
		line(main.runner.fill(I.diff_some, {"n": str(misses)}))
	else:
		line(I.diff_none)
	line(I.last, 22, Color(1.0, 0.86, 0.6))
	line(I.button, 16, Color(0.55, 0.62, 0.66))
	canvas.show_legend = true
	canvas.queue_redraw()
	phase = "wait"


func texts() -> Array:
	return text_box.get_children().map(func(c): return c.text)


func _input(e):
	if phase == "wait" and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		finish()
	elif phase == "wait" and e is InputEventMouseButton and e.pressed:
		finish()


func finish():
	phase = "done"
	main.hud.root.visible = true
	done_cb.call()
