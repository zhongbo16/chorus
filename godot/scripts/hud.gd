extends CanvasLayer
## HUD layer: subtitles, interaction prompt, hold ring, objectives, 热账 panel, phone message,
## world markers, status (接口 / 脑温 / 注视 / 护送), 热读 overlay and full-screen cards.
## Port of src/hud.js + index.html. Everything ticks on game time (update(dt)), so pausing freezes it.

const COL := {
	"an": Color("8fe6ff"), "yao": Color("ffd9a8"), "npc": Color("ffc46b"), "robot": Color("ff8fc0"),
	"sys": Color("b4bec8"), "data": Color("9dffcf"), "text": Color("f1efe6"),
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
var phone_p: PanelContainer
var phone_t := 0.0
var mark_root: Control
var marks := {}
var iface_l: Label
var brain_fill: ColorRect
var brain_v: Label
var detect_box: Control
var detect_fill: ColorRect
var escort_l: Label
var tread_l: Label
var thermal_fx: ColorRect
var thermal_tag: Label
var ping_l: Label
var ping_t := 0.0
var flash: ColorRect
var clock_l: Label
var fps_l: Label
var keys_l: Label
var cross: ColorRect
var card_bg: ColorRect
var card_box: VBoxContainer
var online := true


class Ring extends Control:
	var v := -1.0
	func _draw():
		if v < 0.0:
			return
		var c := size * 0.5
		draw_arc(c, 19.0, 0.0, TAU, 56, Color(1, 1, 1, 0.16), 3.0, true)
		draw_arc(c, 19.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(v, 0.0, 1.0), 56, Color("8fe6ff"), 3.0, true)


func _ready():
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	root = Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# 热读 overlay sits under everything else
	thermal_fx = ColorRect.new()
	thermal_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	thermal_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/thermal_post.gdshader")
	thermal_fx.material = sm
	thermal_fx.visible = false
	root.add_child(thermal_fx)
	thermal_tag = lab("LWIR · 热读", 14, Color("ffcf8a"), root)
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

	# status, top-left
	var st := VBoxContainer.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_theme_constant_override("separation", 6)
	place(st, Vector2(0, 0), Vector2(28, 22))
	root.add_child(st)
	clock_l = lab("", 14, Color(0.8, 0.85, 0.9, 0.8), st)
	iface_l = lab("", 16, Color("8fe6ff"), st)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	st.add_child(row)
	lab("脑温", 14, Color(0.8, 0.85, 0.9, 0.85), row)
	var bar := bar_rect(Vector2(150, 6), row)
	brain_fill = bar
	brain_v = lab("+0.00°C", 14, Color(0.85, 0.9, 0.95), row)
	keys_l = lab("Q 摘下/戴上接口 · T 热读 · E 互动 · Shift 跑 · C 蹲 · 空格 跳/攀", 13, Color(0.75, 0.8, 0.85, 0.6), st)
	fps_l = lab("", 12, Color(0.7, 0.75, 0.8, 0.5), st)

	# objectives, top-right
	obj_box = VBoxContainer.new()
	obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_box.add_theme_constant_override("separation", 5)
	obj_box.size = Vector2(400, 10)
	place(obj_box, Vector2(1, 0), Vector2(-428, 24))
	root.add_child(obj_box)
	obj_title = lab("", 15, Color("ffd9a8"), obj_box)

	# detection + escort, top-centre
	detect_box = HBoxContainer.new()
	detect_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detect_box.add_theme_constant_override("separation", 10)
	place(detect_box, Vector2(0.5, 0), Vector2(-160, 26))
	root.add_child(detect_box)
	lab("注视", 14, Color("ffb3d1"), detect_box)
	detect_fill = bar_rect(Vector2(260, 6), detect_box, Color("ff6fa8"))
	detect_box.modulate.a = 0.0
	escort_l = lab("", 17, Color("ff9cc6"), root)
	band(escort_l, 0.0, 52)
	ping_l = lab("· 安 · 位置已同步给社区机器人 ·", 15, Color("8fe6ff"), root)
	band(ping_l, 0.0, 120)
	ping_l.modulate.a = 0.0

	# 热账 panel
	ledger_p = panel(Color(0.02, 0.04, 0.06, 0.82), Color("ffd9a8"))
	ledger_p.size = Vector2(400, 10)
	place(ledger_p, Vector2(1, 0.5), Vector2(-428, -60))
	ledger_p.visible = false
	root.add_child(ledger_p)

	# phone
	phone_p = panel(Color(0.04, 0.04, 0.05, 0.9), Color(0.6, 0.6, 0.65))
	phone_p.size = Vector2(360, 10)
	place(phone_p, Vector2(1, 1), Vector2(-388, -230))
	phone_p.visible = false
	root.add_child(phone_p)

	# subtitles, bottom-centre
	subs_box = VBoxContainer.new()
	subs_box.alignment = BoxContainer.ALIGNMENT_END
	subs_box.add_theme_constant_override("separation", 6)
	subs_box.anchor_left = 0.5
	subs_box.anchor_right = 0.5
	subs_box.anchor_top = 1.0
	subs_box.anchor_bottom = 1.0
	subs_box.offset_left = -480
	subs_box.offset_right = 480
	subs_box.offset_top = -260
	subs_box.offset_bottom = -64
	subs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subs_box)

	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 0.97, 0.92, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)

	# full-screen cards (title / pause / fail / end)
	card_bg = ColorRect.new()
	card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_bg.visible = false
	root.add_child(card_bg)
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 12)
	card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	card_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_box.offset_left = 220
	card_box.offset_right = -220
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_bg.add_child(card_box)


# ---------- helpers ----------
func lab(text: String, size: int, color: Color, parent: Node) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func place(c: Control, anchor: Vector2, offset: Vector2):
	var sz := c.size   # read before touching offsets: changing offset_left changes size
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

## A label centred across the whole screen width at a fixed height.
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


# ---------- subtitles ----------
## Show a line now. Returns how long it stays up (seconds), so scripts can chain on it.
func say(who: String, text: String, cls := "", dur := -1.0) -> float:
	var t := dur if dur > 0.0 else maxf(2.8, text.length() * 0.16)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 19)
	r.add_theme_font_size_override("bold_font_size", 19)
	r.add_theme_constant_override("outline_size", 5)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	var body_col: Color = COL.sys if cls == "sys" else COL.data if cls == "data" else COL.text
	var s := "[center]"
	if who != "":
		var c: Color = COL.get(cls, COL.npc)
		s += "[color=#%s][b]%s[/b][/color]　" % [c.to_html(false), esc(who)]
	s += "[color=#%s]%s[/color][/center]" % [body_col.to_html(false), esc(text)]
	r.text = s
	subs_box.add_child(r)
	subs.append({"n": r, "t": t})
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


func update(dt: float):
	for i in range(subs.size() - 1, -1, -1):
		var s = subs[i]
		s.t -= dt
		if s.t <= 0.0:
			s.n.modulate.a = clampf(1.0 + s.t / 0.4, 0.0, 1.0)
		if s.t <= -0.4:
			s.n.queue_free()
			subs.remove_at(i)
	if phone_t > 0.0:
		phone_t -= dt
		if phone_t <= 0.0:
			phone_p.visible = false
	if ping_t > 0.0:
		ping_t -= dt
		ping_l.modulate.a = clampf(ping_t / 0.8, 0.0, 1.0)
	if flash.color.a > 0.0:
		flash.color.a = maxf(0.0, flash.color.a - dt * 0.35)


# ---------- prompt / progress / objectives ----------
func prompt(text: String):
	if prompt_l.text != text:
		prompt_l.text = text

func progress(v: float):
	if ring.v != v:
		ring.v = v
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
		l.custom_minimum_size = Vector2(400, 0)


# ---------- 热账 / phone ----------
func ledger(L: Dictionary):
	var v: VBoxContainer = ledger_p.get_child(0)
	clear(v)
	lab(L.title, 17, Color("ffd9a8"), v)
	var rows: Array = L.rows.duplicate()
	rows.append([L.gap[0], L.gap[1], "bad"])
	var i := 0
	for r in rows:
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.modulate.a = 0.0
		v.add_child(h)
		var a := lab(r[0], 15, Color(0.82, 0.86, 0.9), h)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := Color("9dffcf") if r[2] == "ok" else Color("ff7d7d") if r[2] == "bad" else COL.text
		lab(r[1], 16, c, h)
		create_tween().tween_property(h, "modulate:a", 1.0, 0.4).set_delay(i * 0.35)
		i += 1
	var note := lab(L.note, 14, Color(0.78, 0.8, 0.84), v)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(360, 0)
	note.modulate.a = 0.0
	create_tween().tween_property(note, "modulate:a", 1.0, 0.5).set_delay(i * 0.35 + 0.5)
	ledger_on = true
	ledger_p.visible = online

func phone(from: String, msg: String, hold := 14.0):
	var v: VBoxContainer = phone_p.get_child(0)
	clear(v)
	lab("新消息", 12, Color(0.6, 0.62, 0.66), v)
	lab(from, 14, Color(0.75, 0.78, 0.82), v)
	var m := lab(msg, 19, COL.text, v)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size = Vector2(320, 0)
	phone_p.visible = true
	phone_p.modulate.a = 0.0
	create_tween().tween_property(phone_p, "modulate:a", 1.0, 0.5)
	phone_t = hold


# ---------- markers ----------
## list: [{id, pos: Vector3, label, far}]. Off-screen targets pin to the screen edge.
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
		l.add_theme_color_override("font_color", Color("ffcf8a") if mk.get("far", false) else Color("8fe6ff"))
		var p: Vector3 = mk.pos
		var d := Vector2(p.x - player_pos.x, p.z - player_pos.z).length()
		l.visible = d > 3.0
		l.text = "◆ %s · %s" % [mk.label, ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % roundi(d))]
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
	ring.visible = on
	obj_box.modulate.a = 1.0 if on else 0.45

func status(iface_text: String, iface_col: Color, brain: float, lockout: bool, det: float, show_det: bool, escort_text: String, clock: String, fps: int):
	iface_l.text = iface_text
	iface_l.add_theme_color_override("font_color", iface_col)
	brain_fill.size.x = 150.0 * clampf(brain, 0.0, 1.0)
	brain_fill.color = Color("ff6a5a") if lockout else (Color("ffb347") if brain > 0.7 else Color("8fe6ff"))
	brain_v.text = "+%.2f°C" % brain
	detect_box.modulate.a = 1.0 if show_det and det > 0.02 else 0.0
	detect_fill.size.x = 260.0 * clampf(det, 0.0, 1.0)
	escort_l.text = escort_text
	clock_l.text = clock
	fps_l.text = "%d FPS" % fps if fps > 0 else ""

func flash_ping():
	ping_t = 2.2
	ping_l.modulate.a = 1.0

func overheat_flash():
	flash.color.a = 0.7

func set_thermal(on: bool):
	thermal_fx.visible = on
	thermal_tag.visible = on
	if not on:
		tread_l.text = ""

func t_read(text: String):
	tread_l.text = text


# ---------- full-screen cards ----------
## lines: [[text, size, color(optional)]]. bg: dark for title/pause/end, warm white for failure (§5.5).
func card(lines: Array, warm := false):
	clear(card_box)
	card_bg.color = Color(0.97, 0.95, 0.9, 0.97) if warm else Color(0.01, 0.02, 0.03, 0.86)
	var ink := Color(0.15, 0.14, 0.13) if warm else COL.text
	for ln in lines:
		var c: Color = ln[2] if ln.size() > 2 else ink
		var l := lab(ln[0], ln[1], c, card_box)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if warm:
			l.add_theme_constant_override("outline_size", 0)
	card_bg.visible = true
	for n in [subs_box, mark_root, ring, prompt_l, cross]:
		n.visible = false

func hide_card():
	card_bg.visible = false
	for n in [subs_box, prompt_l, cross]:
		n.visible = true
	set_online(online)

func show_fps(on: bool):
	fps_l.visible = on
