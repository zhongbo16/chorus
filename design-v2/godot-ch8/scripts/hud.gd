extends CanvasLayer
## HUD layer (from the author's Chapter 0 hud.gd): subtitles by speaker, interaction prompt, hold ring, objectives,
## ledger, status (interface / brain heat / clock), thermal overlay, full-screen cards. Added for Chapter 8:
## reef panel (clock, tide, seen pips), notebook, console screen, dialogue menu with timeout, numeric input,
## fade, sync dot, predictability readout. Every visible word is passed in by the caller from story.json.

const COL := {
	"o3": Color("8fe6ff"), "yao": Color("ffd9a8"), "npc": Color("ffc46b"), "robot": Color("ff8fc0"),
	"sys": Color("b4bec8"), "data": Color("9dffcf"), "text": Color("f1efe6"), "copy": Color("ffcf7a"),
}

var font: SystemFont
var root: Control
var subs_box: VBoxContainer
var subs: Array = []
var prompt_l: Label
var ring: Ring
var obj_box: VBoxContainer
var obj_title: Label
var ledger_p: PanelContainer
var ledger_on := false
var mark_root: Control
var marks := {}
var iface_l: Label
var sync_l: Label
var brain_fill: ColorRect
var brain_v: Label
var brain_lab: Label
var detect_box: Control
var detect_fill: ColorRect
var escort_l: Label
var tread_l: Label
var thermal_fx: ColorRect
var thermal_tag: Label
var ping_l: Label
var ping_t := 0.0
var flash: ColorRect
var fade_r: ColorRect
var clock_l: Label
var fps_l: Label
var keys_l: Label
var cross: ColorRect
var card_bg: ColorRect
var card_box: VBoxContainer
var online := true
# chapter 8
var reef_p: Control
var reef_clock: Label
var reef_date: Label
var reef_window: Label
var reef_tide: Control
var reef_seen: Label
var reef_pips: Array = []
var tide_v := 0.0
var tide_ticks := 5
var note_p: PanelContainer
var screen_p: PanelContainer
var menu_p: VBoxContainer
var menu_items: Array = []
var menu_bar: ColorRect
var input_p: PanelContainer
var input_l: Label
var predict_l: Label
var banner_l: Label
var codex_p: PanelContainer


class Ring extends Control:
	var v := -1.0
	var col := Color("8fe6ff")
	func _draw():
		if v < 0.0:
			return
		var c := size * 0.5
		draw_arc(c, 19.0, 0.0, TAU, 56, Color(1, 1, 1, 0.16), 3.0, true)
		draw_arc(c, 19.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(v, 0.0, 1.0), 56, col, 3.0, true)


class Tide extends Control:
	var v := 0.0          # 0..1 of the window
	var ticks := 5
	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(v, 0.0, 1.0), size.y)), Color("4fb6c8"))
		for k in range(1, ticks + 1):
			var x := size.x * k / float(ticks + 0.333)
			draw_line(Vector2(x, -2), Vector2(x, size.y + 2), Color(1, 1, 1, 0.35), 1.0)


func _ready():
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC", "Noto Sans CJK JP"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	root = Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	thermal_fx = ColorRect.new()
	thermal_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	thermal_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/thermal_post.gdshader")
	thermal_fx.material = sm
	thermal_fx.visible = false
	root.add_child(thermal_fx)
	thermal_tag = lab("", 14, Color("ffcf8a"), root)
	band(thermal_tag, 0.0, 92)
	thermal_tag.visible = false

	mark_root = Control.new()
	mark_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mark_root)

	cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.75)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.size = Vector2(4, 4)
	place(cross, Vector2(0.5, 0.5), Vector2(-2, -2))
	root.add_child(cross)
	ring = Ring.new()
	ring.size = Vector2(48, 48)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(ring, Vector2(0.5, 0.5), Vector2(-24, -24))
	root.add_child(ring)
	tread_l = lab("", 18, Color("ffe0a0"), root)
	place(tread_l, Vector2(0.5, 0.5), Vector2(22, -30))
	prompt_l = lab("", 17, COL.text, root)
	band(prompt_l, 0.5, 40)

	var st := VBoxContainer.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_theme_constant_override("separation", 6)
	place(st, Vector2(0, 0), Vector2(28, 22))
	root.add_child(st)
	clock_l = lab("", 14, Color(0.8, 0.85, 0.9, 0.8), st)
	var irow := HBoxContainer.new()
	irow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	irow.add_theme_constant_override("separation", 14)
	st.add_child(irow)
	iface_l = lab("", 16, Color("8fe6ff"), irow)
	sync_l = lab("", 14, Color("ffb347"), irow)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	st.add_child(row)
	brain_lab = lab("", 14, Color(0.8, 0.85, 0.9, 0.85), row)
	brain_fill = bar_rect(Vector2(150, 6), row)
	brain_v = lab("+0.00°C", 14, Color(0.85, 0.9, 0.95), row)
	keys_l = lab("", 13, Color(0.75, 0.8, 0.85, 0.6), st)
	fps_l = lab("", 12, Color(0.7, 0.75, 0.8, 0.5), st)

	obj_box = VBoxContainer.new()
	obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_box.add_theme_constant_override("separation", 5)
	obj_box.size = Vector2(460, 10)
	place(obj_box, Vector2(1, 0), Vector2(-488, 24))
	root.add_child(obj_box)
	obj_title = lab("", 15, Color("ffd9a8"), obj_box)

	# reef panel, top-centre: clock, date, tide window bar, seen pips
	reef_p = VBoxContainer.new()
	reef_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reef_p.add_theme_constant_override("separation", 4)
	reef_p.size = Vector2(360, 10)
	place(reef_p, Vector2(0.5, 0), Vector2(-180, 16))
	root.add_child(reef_p)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_theme_constant_override("separation", 12)
	reef_p.add_child(crow)
	reef_date = lab("", 14, Color(0.75, 0.8, 0.85, 0.8), crow)
	reef_clock = lab("", 26, Color("d9f6ff"), crow)
	reef_window = lab("", 13, Color(0.6, 0.75, 0.8, 0.85), crow)
	reef_tide = Tide.new()
	reef_tide.custom_minimum_size = Vector2(360, 6)
	reef_tide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reef_p.add_child(reef_tide)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.add_theme_constant_override("separation", 8)
	reef_p.add_child(prow)
	reef_seen = lab("", 13, Color(0.75, 0.85, 0.9, 0.85), prow)
	for i in 3:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(12, 12)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prow.add_child(pip)
		reef_pips.append(pip)
	reef_p.visible = false

	detect_box = HBoxContainer.new()
	detect_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detect_box.add_theme_constant_override("separation", 10)
	place(detect_box, Vector2(0.5, 0), Vector2(-140, 96))
	root.add_child(detect_box)
	detect_fill = bar_rect(Vector2(280, 5), detect_box, Color("ffb347"))
	detect_box.modulate.a = 0.0
	escort_l = lab("", 17, Color("ff9cc6"), root)
	band(escort_l, 0.0, 112)
	ping_l = lab("", 16, Color("8fe6ff"), root)
	band(ping_l, 0.0, 140)
	ping_l.modulate.a = 0.0
	banner_l = lab("", 15, Color(0.8, 0.86, 0.9), root)
	band(banner_l, 1.0, -40)
	# the predictability readout, bottom right, one line above the banner's line: a long readout grew leftward into the
	# middle of the bottom bar and over the banner (lane F)
	predict_l = lab("", 15, Color("ffcf8a"), root)
	predict_l.size = Vector2(400, 26)
	place(predict_l, Vector2(1, 1), Vector2(-420, -74))
	predict_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	ledger_p = panel(Color(0.02, 0.04, 0.06, 0.84), Color("ffd9a8"))
	ledger_p.size = Vector2(540, 10)
	place(ledger_p, Vector2(1, 0.5), Vector2(-570, -200))
	ledger_p.visible = false
	root.add_child(ledger_p)

	# notebook: her handwriting, warm paper
	note_p = panel(Color(0.93, 0.9, 0.82, 0.96), Color("b08a5a"))
	note_p.size = Vector2(560, 10)
	place(note_p, Vector2(0, 0.5), Vector2(40, -170))
	note_p.visible = false
	root.add_child(note_p)

	# console screen (reef console, schedule screen, lists)
	screen_p = panel(Color(0.01, 0.03, 0.04, 0.93), Color("52e3ff"))
	screen_p.size = Vector2(860, 10)
	place(screen_p, Vector2(0.5, 0.5), Vector2(-430, -260))
	screen_p.visible = false
	root.add_child(screen_p)

	codex_p = panel(Color(0.02, 0.025, 0.03, 0.95), Color(0.6, 0.62, 0.66))
	codex_p.size = Vector2(900, 10)
	place(codex_p, Vector2(0.5, 0.5), Vector2(-450, -260))
	codex_p.visible = false
	root.add_child(codex_p)

	subs_box = VBoxContainer.new()
	subs_box.alignment = BoxContainer.ALIGNMENT_END
	subs_box.add_theme_constant_override("separation", 6)
	subs_box.anchor_left = 0.5
	subs_box.anchor_right = 0.5
	subs_box.anchor_top = 1.0
	subs_box.anchor_bottom = 1.0
	subs_box.offset_left = -560
	subs_box.offset_right = 560
	subs_box.offset_top = -340
	subs_box.offset_bottom = -64
	subs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subs_box)

	# dialogue menu: right of centre, numbered
	menu_p = VBoxContainer.new()
	menu_p.add_theme_constant_override("separation", 6)
	menu_p.size = Vector2(440, 10)
	place(menu_p, Vector2(0.5, 0.5), Vector2(90, -40))
	menu_p.visible = false
	root.add_child(menu_p)

	input_p = panel(Color(0.02, 0.03, 0.04, 0.92), Color("9dffcf"))
	input_p.size = Vector2(640, 10)
	place(input_p, Vector2(0.5, 0.5), Vector2(-320, -200))
	input_p.visible = false
	root.add_child(input_p)

	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 0.97, 0.92, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	fade_r = ColorRect.new()
	fade_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_r.color = Color(0, 0, 0, 0)
	fade_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_r)

	card_bg = ColorRect.new()
	card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_bg.visible = false
	root.add_child(card_bg)
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 12)
	card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	card_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_box.offset_left = 160
	card_box.offset_right = -160
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_bg.add_child(card_box)


# ---------- helpers ----------
const UI := 1.3   # every font size is scaled: the project is 1440 wide, the author plays at 1080p and up

func lab(text: String, size: int, color: Color, parent: Node) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(size * UI))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func place(c: Control, anchor: Vector2, offset: Vector2):
	var sz := c.size
	if anchor.x >= 1.0:
		c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + sz.x
	c.offset_bottom = offset.y + sz.y

func band(l: Label, anchor_y: float, offset_y: float):
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = anchor_y
	l.anchor_bottom = anchor_y
	l.offset_left = 0
	l.offset_right = 0
	l.offset_top = offset_y
	l.offset_bottom = offset_y + 30

func bar_rect(sz: Vector2, parent: Node, fill_color := Color("8fe6ff")) -> ColorRect:
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(1, 1, 1, 0.14)
	bg.custom_minimum_size = sz
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(bg)
	var f := ColorRect.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.color = fill_color
	f.size = Vector2(0, sz.y)
	bg.add_child(f)
	return f

func panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return p

func clear(n: Node):
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func wrap_lab(text: String, size: int, color: Color, parent: Node, width: float, outline := true) -> Label:
	var l := lab(text, size, color, parent)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	if not outline:
		l.add_theme_constant_override("outline_size", 0)
	return l


# ---------- subtitles ----------
func say(who: String, text: String, cls := "", dur := -1.0) -> float:
	var t := dur if dur > 0.0 else maxf(2.6, text.length() * 0.15)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", int(19 * UI))
	r.add_theme_font_size_override("bold_font_size", int(19 * UI))
	r.add_theme_constant_override("outline_size", 5)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	var body_col: Color = COL.sys if cls == "sys" else COL.data if cls == "data" else COL.copy if cls == "copy" else COL.text
	var s := "[center]"
	if who != "":
		var c: Color = COL.get(cls, COL.npc)
		s += "[color=#%s][b]%s[/b][/color]　" % [c.to_html(false), esc(who)]
	s += "[color=#%s]%s[/color][/center]" % [body_col.to_html(false), esc(text)]
	r.text = s
	subs_box.add_child(r)
	if cls == "copy":
		# many voices: the same line, twice more, slightly offset and fainter
		for off in [Vector2(3, -2), Vector2(-3, 2)]:
			var g := r.duplicate()
			g.text = s
			g.modulate = Color(1, 0.85, 0.6, 0.35)
			g.position = off
			g.set_anchors_preset(Control.PRESET_FULL_RECT)
			g.offset_left = off.x
			g.offset_right = off.x
			g.offset_top = off.y
			g.offset_bottom = off.y
			r.add_child(g)
	subs.append({"n": r, "t": t, "text": text, "who": who})
	while subs.size() > 4:
		var old = subs.pop_front()
		old.n.queue_free()
	return t

func esc(s: String) -> String:
	return s.replace("[", "[lb]")

func clear_subs():
	for s in subs:
		s.n.queue_free()
	subs.clear()

## Everything said so far that is still on screen (tests read this).
func sub_texts() -> Array:
	return subs.map(func(s): return s.text)


func update(dt: float):
	for i in range(subs.size() - 1, -1, -1):
		var s = subs[i]
		s.t -= dt
		if s.t <= 0.0:
			s.n.modulate.a = clampf(1.0 + s.t / 0.4, 0.0, 1.0)
		if s.t <= -0.4:
			s.n.queue_free()
			subs.remove_at(i)
	if ping_t > 0.0:
		ping_t -= dt
		ping_l.modulate.a = clampf(ping_t / 0.8, 0.0, 1.0)
	if flash.color.a > 0.0:
		flash.color.a = maxf(0.0, flash.color.a - dt * 0.35)


# ---------- prompt / progress / objectives ----------
func prompt(text: String):
	if prompt_l.text != text:
		prompt_l.text = text

func progress(v: float, col := Color("8fe6ff")):
	if ring.v != v or ring.col != col:
		ring.v = v
		ring.col = col
		ring.queue_redraw()

func objectives(title: String, list: Array):
	obj_title.text = title
	for c in obj_box.get_children():
		if c != obj_title:
			obj_box.remove_child(c)
			c.queue_free()
	for o in list:
		var l := lab(("✓ " if o[1] else "◇ ") + o[0], 15, Color(0.6, 0.66, 0.7) if o[1] else COL.text, obj_box)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(460, 0)

func banner(text: String):
	banner_l.text = text


# ---------- ledger ----------
var instant := false   # the screenshot tour shows panels without their fade-in

func ledger(L: Dictionary, extra_rows: Array = []):
	var v: VBoxContainer = ledger_p.get_child(0)
	clear(v)
	lab(L.title, 17, Color("ffd9a8"), v)
	var rows: Array = L.rows.duplicate()
	# the optional water row goes right after the 47 MW row, as an independent check of it
	for r in extra_rows:
		rows.insert(4, r)
	rows.append([L.gap[0], L.gap[1], "ok"])
	var i := 0
	for r in rows:
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.modulate.a = 0.0
		v.add_child(h)
		var a := lab(r[0], 15, Color(0.82, 0.86, 0.9), h)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := Color("9dffcf") if r[2] == "ok" else Color("ffb347") if r[2] == "bad" else COL.text
		lab(r[1], 16, c, h)
		if instant:
			h.modulate.a = 1.0
		else:
			create_tween().tween_property(h, "modulate:a", 1.0, 0.4).set_delay(i * 0.3)
		i += 1
	var note := wrap_lab(L.note, 14, Color(0.78, 0.8, 0.84), v, 500)
	note.modulate.a = 1.0 if instant else 0.0
	if not instant:
		create_tween().tween_property(note, "modulate:a", 1.0, 0.5).set_delay(i * 0.3 + 0.5)
	ledger_on = true
	ledger_p.visible = online

func ledger_rows() -> Array:
	var out := []
	for h in ledger_p.get_child(0).get_children():
		if h is HBoxContainer:
			out.append(h.get_child(0).text)
	return out


# ---------- reef panel ----------
func reef_show(on: bool):
	reef_p.visible = on

func reef_status(clock: String, date: String, window: String, tide: float, ticks: int, seen_text: String, seen: int, max_seen: int):
	reef_clock.text = clock
	reef_date.text = date
	reef_window.text = window
	reef_tide.v = tide
	reef_tide.ticks = ticks
	reef_tide.queue_redraw()
	reef_seen.text = seen_text
	for i in reef_pips.size():
		var pip: ColorRect = reef_pips[i]
		pip.visible = i < max_seen + 1
		pip.color = Color("52e3ff") if i < seen else Color(1, 1, 1, 0.18)


# ---------- notebook / screen ----------
func notebook(title: String, blocks: Array):
	var v: VBoxContainer = note_p.get_child(0)
	clear(v)
	var t := lab(title, 18, Color(0.35, 0.22, 0.12), v)
	t.add_theme_constant_override("outline_size", 0)
	for b in blocks:
		var col: Color = Color(0.18, 0.16, 0.14)
		if b.size() > 1:
			col = b[1]
		wrap_lab(b[0], 16, col, v, 520, false)
	note_p.visible = true

func notebook_hide():
	note_p.visible = false

func notebook_lines() -> Array:
	var out := []
	if not note_p.visible:
		return out
	for c in note_p.get_child(0).get_children():
		out.append(c.text)
	return out

func screen(title: String, rows: Array, foot := ""):
	var v: VBoxContainer = screen_p.get_child(0)
	clear(v)
	lab(title, 17, Color("52e3ff"), v)
	for r in rows:
		wrap_lab(r, 14, Color(0.78, 0.92, 0.95), v, 820)
	if foot != "":
		wrap_lab(foot, 15, Color("ffe0a0"), v, 820)
	screen_p.visible = true

func screen_hide():
	screen_p.visible = false

func screen_lines() -> Array:
	var out := []
	if screen_p.visible:
		for c in screen_p.get_child(0).get_children():
			out.append(c.text)
	return out


# ---------- dialogue menu ----------
func menu(options: Array, timeout := 0.0):
	clear(menu_p)
	menu_items.clear()
	for i in options.size():
		var b := Button.new()
		b.text = "%d　%s" % [i + 1, options[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", int(18 * UI))
		b.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.03, 0.04, 0.78)
		sb.border_color = Color("ffd9a8")
		sb.border_width_left = 2
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate()
		sh.bg_color = Color(0.12, 0.1, 0.07, 0.9)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		b.add_theme_color_override("font_color", COL.text)
		var idx := i
		b.pressed.connect(func(): menu_clicked.emit(idx))
		menu_p.add_child(b)
		menu_items.append(b)
	if timeout > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(1, 1, 1, 0.12)
		bg.custom_minimum_size = Vector2(380, 3)
		menu_p.add_child(bg)
		menu_bar = ColorRect.new()
		menu_bar.color = Color("ffd9a8")
		menu_bar.size = Vector2(380, 3)
		bg.add_child(menu_bar)
	else:
		menu_bar = null
	menu_p.visible = true
	menu_p.mouse_filter = Control.MOUSE_FILTER_STOP

signal menu_clicked(i: int)

func menu_time(frac: float):
	if menu_bar != null and is_instance_valid(menu_bar):
		menu_bar.size.x = 380.0 * clampf(frac, 0.0, 1.0)

func menu_hide():
	menu_p.visible = false
	clear(menu_p)
	menu_items.clear()
	menu_bar = null


# ---------- numeric input ----------
func input_show(title: String, lines: Array, typed: String, hint: String, ok := -1):
	var v: VBoxContainer = input_p.get_child(0)
	clear(v)
	lab(title, 17, Color("9dffcf"), v)
	for l in lines:
		wrap_lab(l, 16, Color(0.85, 0.9, 0.92), v, 480)
	input_l = lab(typed + "▏", 28, Color("f1efe6"), v)
	if hint != "":
		wrap_lab(hint, 14, Color(0.6, 0.66, 0.7) if ok < 0 else (Color("9dffcf") if ok == 1 else Color("ffb347")), v, 480)
	input_p.visible = true

func input_hide():
	input_p.visible = false


# ---------- markers ----------
func markers(list: Array, cam: Camera3D, player_pos: Vector3):
	var seen := {}
	var vs := root.get_viewport_rect().size
	var m := 48.0
	for mk in list:
		seen[mk.id] = true
		var l: Label = marks.get(mk.id)
		if l == null:
			l = lab("", 14, Color("8fe6ff"), mark_root)
			marks[mk.id] = l
		var p: Vector3 = mk.pos
		var d := Vector2(p.x - player_pos.x, p.z - player_pos.z).length()
		l.visible = d > 3.0
		l.text = "◆ %s · %d m" % [mk.label, roundi(d)]
		var behind := cam.is_position_behind(p)
		var s := cam.unproject_position(p)
		if behind:
			s = Vector2(vs.x - s.x, vs.y - m)
		var w := l.get_minimum_size().x
		l.position = Vector2(clampf(s.x - w * 0.5, m, vs.x - m - w), clampf(s.y - 10.0, m + 20.0, vs.y - m))
	for id in marks.keys():
		if not seen.has(id):
			marks[id].queue_free()
			marks.erase(id)


# ---------- status ----------
func set_online(on: bool):
	online = on
	ledger_p.visible = on and ledger_on
	mark_root.visible = on
	obj_box.modulate.a = 1.0 if on else 0.45

func status(iface_text: String, iface_col: Color, brain_label: String, brain: float, lockout: bool, det: float, escort_text: String, clock: String, fps: int, keys: String, sync: String):
	iface_l.text = iface_text
	iface_l.add_theme_color_override("font_color", iface_col)
	sync_l.text = sync
	brain_lab.text = brain_label
	brain_fill.size.x = 150.0 * clampf(brain, 0.0, 1.0)
	brain_fill.color = Color("ffb347") if lockout or brain > 0.7 else Color("8fe6ff")
	brain_v.text = "+%.2f°C" % brain
	detect_box.modulate.a = 1.0 if det > 0.02 else 0.0
	detect_fill.size.x = 280.0 * clampf(det, 0.0, 1.0)
	escort_l.text = escort_text
	clock_l.text = clock
	keys_l.text = keys
	fps_l.text = "%d FPS" % fps if fps > 0 else ""

func ping_label(text: String):
	ping_l.text = text
	ping_t = 2.6
	ping_l.modulate.a = 1.0

func overheat_flash():
	flash.color.a = 0.7

func set_thermal(on: bool, tag := ""):
	thermal_fx.visible = on
	thermal_tag.visible = on
	thermal_tag.text = tag
	if not on:
		tread_l.text = ""

func t_read(text: String):
	tread_l.text = text

func fade_to(a: float, t := 0.5) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade_r, "color:a", a, t)
	return tw

func predict(text: String):
	predict_l.text = text


# ---------- full-screen cards ----------
func card(lines: Array, warm := false):
	clear(card_box)
	card_bg.color = Color(0.97, 0.95, 0.9, 0.97) if warm else Color(0.01, 0.02, 0.03, 0.88)
	var ink := Color(0.15, 0.14, 0.13) if warm else COL.text
	for ln in lines:
		var c: Color = ln[2] if ln.size() > 2 else ink
		var l := lab(ln[0], ln[1], c, card_box)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if warm:
			l.add_theme_constant_override("outline_size", 0)
	card_bg.visible = true
	for n in [subs_box, mark_root, ring, prompt_l, cross, menu_p, input_p, note_p, screen_p]:
		n.visible = false

func card_texts() -> Array:
	return card_box.get_children().map(func(c): return c.text) if card_bg.visible else []

func hide_card():
	card_bg.visible = false
	for n in [subs_box, prompt_l, cross, ring]:
		n.visible = true
	set_online(online)
