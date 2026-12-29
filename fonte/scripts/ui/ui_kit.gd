class_name UIKit
extends RefCounted


const C: = {
	"dark": Color("2a150a"),
	"brown": Color("5a2f16"),
	"wood": Color("8b4e22"),
	"wood_light": Color("b9722f"),
	"gold": Color("ffc83d"),
	"gold_dark": Color("b9791a"),
	"gold_pale": Color("ffe9a8"),
	"orange": Color("ff8a1f"),
	"red": Color("e5342c"),
	"red_dark": Color("9e1d17"),
	"green": Color("62d63c"),
	"green_dark": Color("2f8a1e"),
	"blue": Color("3fa9f5"),
	"purple": Color("a45cf0"),
	"cream": Color("fff4d6"),
	"ink": Color("3a220e"),
}

static var _display: Font
static var _bold: Font
static var _regular: Font
static var _black: Font


static func display() -> Font:
	if _display == null:
		_display = load("res://assets/template/game/fonts/display.tres") as Font
	return _display


static func bold() -> Font:
	if _bold == null:
		_bold = load("res://assets/template/game/fonts/nunito_bold.tres") as Font
	return _bold


static func regular() -> Font:
	if _regular == null:
		_regular = load("res://assets/template/game/fonts/nunito_regular.tres") as Font
	return _regular


static func black() -> Font:
	if _black == null:
		_black = load("res://assets/template/game/fonts/nunito_black.tres") as Font
	return _black


static func style_label(l: Label, size: int, color: Color = C.cream, outline: int = 6, font: Font = null) -> Label:
	l.add_theme_font_override("font", font if font != null else bold())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.02, 0.95))
	l.add_theme_constant_override("outline_size", outline)
	return l


static func label(text: String, size: int = 20, color: Color = C.cream, outline: int = 6, font: Font = null) -> Label:
	var l: = Label.new()
	l.text = text
	style_label(l, size, color, outline, font)
	return l


static func title_label(text: String, size: int = 44, color: Color = C.gold) -> Label:
	var l: = label(text, size, color, 10, display())
	l.add_theme_color_override("font_outline_color", Color("4a1306"))
	return l


static func panel_style(bg: Color = C.brown, border: Color = C.gold, radius: int = 16, border_w: int = 4, shadow: bool = true) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func wood_panel(margins: int = 14) -> PanelContainer:
	var p: = PanelContainer.new()
	var sb: = panel_style(Color(0.35, 0.17, 0.07, 0.96), C.gold, 18, 4)
	sb.content_margin_left = margins
	sb.content_margin_right = margins
	sb.content_margin_top = margins - 2
	sb.content_margin_bottom = margins - 2

	var overlay: = StyleBoxFlat.new()
	overlay.draw_center = false
	p.add_theme_stylebox_override("panel", sb)
	return p


static func button_style(base: Color, pressed: Color, border: Color = C.gold, radius: int = 14, border_w: int = 4) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = base
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true

	sb.set_meta("pressed", pressed)
	return sb


static func button(text: String, kind: String = "primary", size: int = 22) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 46)
	var base: = C.orange
	var pressed: = Color("c9541a")
	var border: = C.gold
	match kind:
		"primary":
			base = C.orange
			pressed = Color("b84512")
		"green":
			base = Color("4fb82e")
			pressed = Color("2f7d1b")
			border = Color("c8ff8a")
		"blue":
			base = Color("2f8fe0")
			pressed = Color("1d649f")
			border = Color("9fe0ff")
		"red":
			base = Color("d63a2c")
			pressed = Color("93201a")
			border = Color("ffb3a3")
		"wood":
			base = C.wood
			pressed = C.brown
		"gold":
			base = Color("ffc83d")
			pressed = Color("d89a1a")
			border = Color("fff2b8")
	b.add_theme_stylebox_override("normal", button_style(base, pressed, border))
	b.add_theme_stylebox_override("hover", button_style(base.lightened(0.12), pressed, border.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", button_style(pressed, pressed, border))
	b.add_theme_stylebox_override("disabled", button_style(Color(0.32, 0.28, 0.25, 0.85), pressed, Color(0.45, 0.4, 0.35)))
	b.add_theme_font_override("font", bold())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C.cream)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", C.gold_pale)
	b.add_theme_color_override("font_disabled_color", Color(0.8, 0.75, 0.7))
	b.add_theme_color_override("font_outline_color", Color(0.18, 0.07, 0.02))
	b.add_theme_constant_override("outline_size", 5)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


static func icon_button(tex: Texture2D, tooltip: String = "", size: int = 64) -> Button:
	var b: = Button.new()
	b.icon = tex
	b.expand_icon = true
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tooltip
	var empty: = StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", empty)
	b.add_theme_stylebox_override("pressed", empty)
	b.add_theme_stylebox_override("disabled", empty)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


static func icon(tex: Texture2D, size: int = 32) -> TextureRect:
	var t: = TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func margin(m: int) -> MarginContainer:
	var c: = MarginContainer.new()
	c.add_theme_constant_override("margin_left", m)
	c.add_theme_constant_override("margin_right", m)
	c.add_theme_constant_override("margin_top", m)
	c.add_theme_constant_override("margin_bottom", m)
	return c


static func cost_label(cost: Dictionary, have: Dictionary = { }) -> RichTextLabel:
	var r: = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_override("normal_font", bold())
	r.add_theme_font_override("bold_font", bold())
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 18)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts: = PackedStringArray()
	for key: String in GameDB.RESOURCES:
		if cost.has(key) and int(cost[key]) > 0:
			var ok: = true
			if have.has(key):
				ok = float(have[key]) >= float(cost[key])
			parts.append("[color=#%s]%s %s[/color]" % ["ffd45c" if ok else "ff6b5a", GameDB.RES_NAME[key], GameDB.format_num(float(cost[key]))])
	if cost.has("gem") and int(cost["gem"]) > 0:
		parts.append("[color=#ff6ff0]Gemas %d[/color]" % int(cost["gem"]))
	r.text = "  ".join(parts)
	return r


static func vbox(sep: int = 6) -> VBoxContainer:
	var v: = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h: = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func separator(color: Color = Color(1, 0.8, 0.3, 0.4)) -> Control:
	var c: = ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func star(size: int = 40, filled: bool = true) -> Control:
	var s: = StarShape.new()
	s.custom_minimum_size = Vector2(size, size)
	s.filled = filled
	return s


class StarShape extends Control:
	var filled: = true

	func _draw() -> void:
		var r: = size.x * 0.5
		var c: = size * 0.5
		var pts: = PackedVector2Array()
		for i in range(10):
			var ang: = - PI / 2.0 + float(i) * PI / 5.0
			var rad: = r if i % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		var fill: = Color("ffd23a") if filled else Color(0.2, 0.12, 0.06, 0.7)
		var outline: = Color("8a4a06") if filled else Color("6a5a4a")
		draw_colored_polygon(pts, fill)
		draw_polyline(pts + PackedVector2Array([pts[0]]), outline, maxf(3.0, r * 0.12), true)
		if filled:
			draw_colored_polygon(PackedVector2Array([c + Vector2(- r * 0.35, - r * 0.25), c + Vector2(- r * 0.12, - r * 0.45), c + Vector2(- r * 0.05, - r * 0.2)]), Color(1, 1, 0.85, 0.85))


static func scroll(content: Control, min_size: Vector2 = Vector2.ZERO) -> ScrollContainer:
	var sc: = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = min_size
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc


static func dim_background(alpha: float = 0.55) -> ColorRect:
	var d: = ColorRect.new()
	d.color = Color(0, 0, 0, alpha)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	return d


static func shadow_text_label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	return label(text, size, color, 8, black())

static func safe_insets(c: Control) -> Vector4:
	if c == null or not c.is_inside_tree():
		return Vector4.ZERO
	var wsa: WebSafeArea = WebSafeArea.new()
	wsa.refresh()
	return wsa.insets(c.get_viewport().get_visible_rect().size)


static func safe(c: Control, side: String) -> float:
	var i: = safe_insets(c)
	match side:
		"left":
			return i.x
		"top":
			return i.y
		"right":
			return i.z
		"bottom":
			return i.w
	return 0.0
