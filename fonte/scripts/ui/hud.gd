class_name GameHUD
extends Control



signal go_map
signal collect_all
signal guide_skip
signal panel_opened(name: String)
signal panel_closed

const ICONS: = {
	"map": preload("res://assets/art/icons/map.png"),
	"build": preload("res://assets/art/icons/build.png"),
	"army": preload("res://assets/art/icons/army.png"),
	"missions": preload("res://assets/art/icons/missions.png"),
	"clan": preload("res://assets/art/icons/clan.png"),
	"rank": preload("res://assets/art/icons/rank.png"),
	"reports": preload("res://assets/art/icons/chat.png"),
	"trophy": preload("res://assets/art/icons/trophy.png"),
	"hero": preload("res://assets/art/units/hero.png"),
	"coin": preload("res://assets/art/icons/gold.png"),
	"timer": preload("res://assets/art/icons/timer.png"),
	"avatar": preload("res://assets/art/share/favicon_small.png"),
}

var view: VillageView
var ui_scale: = 1.0
var portrait: = false
var player_card: PanelContainer
var level_label: Label
var name_label: Label
var trophies_label: Label
var xp_bar: ProgressBar
var res_labels: Dictionary = { }
var res_box: HBoxContainer
var nav: VBoxContainer
var nav_buttons: Dictionary = { }
var collect_btn: Button
var collect_label: Label
var toast_box: VBoxContainer
var guide: PanelContainer
var guide_label: Label
var banner: PanelContainer
var banner_label: Label
var banner_cancel: Button
var panel: GamePanel
var confirm_layer: Control
var _t: = 0.0
var _confirm_cb: Callable
var horde_box: PanelContainer
var horde_label: Label
var horde_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_static()
	_build_horde()
	relayout()
	resized.connect(relayout)
	Kingdom.changed.connect(refresh)
	Kingdom.notify.connect(toast)
	Kingdom.celebration.connect(celebrate)
	refresh()


func attach_view(v: VillageView) -> void:
	view = v
	view.building_tapped.connect(func(id: int) -> void: open_selected(id))
	view.empty_tapped.connect(func(_c: Vector2i) -> void:
		if panel != null and panel is GamePanel.SelectedBuildingPanel:
			close_panel())
	view.mode_changed.connect(_on_mode_changed)
	view.collected.connect(func(g: Dictionary) -> void:
		toast("+" + _gain_text(g), "good"))




func _build_static() -> void:

	player_card = UIKit.wood_panel(8)
	add_child(player_card)
	var h: = UIKit.hbox(8)
	player_card.add_child(h)
	var av: = UIKit.icon(ICONS["avatar"], 52)
	h.add_child(av)
	var v: = UIKit.vbox(0)
	name_label = UIKit.label("Meu Reino", 17, UIKit.C.cream)
	level_label = UIKit.label("Nv 1", 15, UIKit.C.gold_pale)
	v.add_child(name_label)
	v.add_child(level_label)
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(96, 8)
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.04, 0.02, 0.9)
	bg.set_corner_radius_all(4)
	var fg: = StyleBoxFlat.new()
	fg.bg_color = Color("3fa9f5")
	fg.set_corner_radius_all(4)
	xp_bar.add_theme_stylebox_override("background", bg)
	xp_bar.add_theme_stylebox_override("fill", fg)
	v.add_child(xp_bar)
	h.add_child(v)
	var tv: = UIKit.vbox(0)
	var th: = UIKit.hbox(2)
	th.add_child(UIKit.icon(ICONS["trophy"], 26))
	trophies_label = UIKit.label("40", 18, Color("ffe9a8"))
	th.add_child(trophies_label)
	tv.add_child(th)
	h.add_child(tv)

	res_box = UIKit.hbox(6)
	add_child(res_box)
	for key: String in ["wood", "stone", "food", "gold", "gem"]:
		var pill: = PanelContainer.new()
		var sb: = UIKit.panel_style(Color(0.16, 0.08, 0.04, 0.92), UIKit.C.gold, 20, 3, true)
		sb.content_margin_left = 6
		sb.content_margin_right = 12
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		pill.add_theme_stylebox_override("panel", sb)
		var ph: = UIKit.hbox(2)
		ph.add_child(UIKit.icon(GameDB.RES_ICON[key], 30))
		var l: = UIKit.label("0", 18, Color.WHITE, 5, UIKit.black())
		l.custom_minimum_size = Vector2(46, 0)
		ph.add_child(l)
		pill.add_child(ph)
		res_box.add_child(pill)
		res_labels[key] = l

	nav = UIKit.vbox(12)
	add_child(nav)
	var map_btn: = _nav_button(ICONS["map"], 76, UIKit.C.gold)
	map_btn.tooltip_text = "Mapa-múndi"
	_caption(map_btn, "Mapa")
	map_btn.pressed.connect(func() -> void:
		if view != null and view.life != null and view.life.raid_on:
			toast("Defenda o reino primeiro!", "bad")
			return
		close_panel()
		go_map.emit())
	nav.add_child(map_btn)
	var items: = [["build", ICONS["build"], "Construir", Color("c8ff8a")], ["army", ICONS["army"], "Exército", Color("ffb35a")],
		["hero", ICONS["hero"], "Herói", Color("d8a6ff")], ["missions", ICONS["missions"], "Missões", Color("ffe066")],
		["clan", ICONS["clan"], "Clã", Color("8fd3ff")], ["rank", ICONS["rank"], "Ranking", Color("ffd23a")],
		["reports", ICONS["reports"], "Relatórios", Color("ffb3a3")]]
	for it: Array in items:
		var b: = _nav_button(it[1], 62, it[3])
		b.tooltip_text = it[2]
		_caption(b, it[2])
		var key: String = it[0]
		b.pressed.connect(func() -> void:
			if panel != null and panel_name == key:
				close_panel()
				return
			open_panel(key))
		nav.add_child(b)
		nav_buttons[key] = b

	collect_btn = _nav_button(ICONS["coin"], 70, Color("ffe066"))
	collect_btn.tooltip_text = "Coletar tudo"
	collect_btn.visible = false
	collect_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		collect_all.emit())
	add_child(collect_btn)
	collect_label = UIKit.label("", 15, Color.WHITE, 6, UIKit.black())
	collect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	collect_btn.add_child(collect_label)
	collect_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	collect_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	collect_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	collect_label.position.y = 4

	toast_box = UIKit.vbox(6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

	guide = UIKit.wood_panel(8)
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gh: = UIKit.hbox(8)
	gh.add_child(UIKit.icon(ICONS["missions"], 34))
	guide_label = UIKit.label("", 16, Color.WHITE, 5, UIKit.black())
	guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_label.custom_minimum_size = Vector2(230, 0)
	gh.add_child(guide_label)
	var skip: = UIKit.button("OK", "green", 15)
	skip.custom_minimum_size = Vector2(0, 38)
	skip.pressed.connect(func() -> void: guide_skip.emit())
	gh.add_child(skip)
	guide.add_child(gh)
	guide.visible = false
	add_child(guide)

	banner = UIKit.wood_panel(8)
	banner.visible = false
	var bh: = UIKit.hbox(8)
	banner_label = UIKit.label("", 18, Color.WHITE)
	bh.add_child(banner_label)
	banner_cancel = UIKit.button("Cancelar", "red", 16)
	banner_cancel.custom_minimum_size = Vector2(0, 42)
	banner_cancel.pressed.connect(func() -> void:
		if view != null:
			view.cancel_mode())
	bh.add_child(banner_cancel)
	banner.add_child(bh)
	add_child(banner)


func _caption(b: Button, text: String) -> void:
	var l := UIKit.label(text, 13, Color.WHITE, 6, UIKit.black())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.offset_bottom = 9
	l.offset_top = 9


func _build_horde() -> void:
	horde_box = UIKit.wood_panel(8)
	var h := UIKit.hbox(8)
	h.add_child(UIKit.icon(ICONS["army"], 30))
	horde_label = UIKit.label("", 16, Color("ffd0a0"), 5, UIKit.black())
	h.add_child(horde_label)
	horde_btn = UIKit.button("Lutar!", "red", 16)
	horde_btn.custom_minimum_size = Vector2(0, 40)
	horde_btn.pressed.connect(func() -> void:
		if view != null and view.life != null and not view.life.raid_on:
			close_panel()
			view.cancel_mode()
			view.life.start_raid())
	h.add_child(horde_btn)
	horde_box.add_child(h)
	add_child(horde_box)
	move_child(horde_box, 0)


func _update_horde() -> void:
	if horde_box == null or view == null or view.life == null:
		return
	var life: Node = view.life
	if life.raid_on:
		horde_label.text = "INVASÃO! Inimigos: %d   Tempo: %s" % [life.raiders.size() + life._spawn_queue, GameDB.format_time(life.raid_left)]
	else:
		horde_label.text = "Horda em %s" % GameDB.format_time(Kingdom.seconds_to_horde())
	horde_btn.visible = not life.raid_on
	horde_box.visible = not banner.visible
	horde_box.reset_size()
	horde_box.position = Vector2(12 + UIKit.safe(self, "left"), size.y - horde_box.size.y - 12 - UIKit.safe(self, "bottom"))


func _nav_button(tex: Texture2D, sz: int, accent: Color) -> Button:
	var b: = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = tex
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(sz, sz)
	var pad: = int(sz * 0.22)
	var mk: = func(base: Color, border: Color) -> StyleBoxFlat:
		var sb: = StyleBoxFlat.new()
		sb.bg_color = base
		sb.border_color = border
		sb.set_border_width_all(maxi(3, int(sz * 0.05)))
		sb.set_corner_radius_all(int(sz * 0.5))
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 3)
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		sb.content_margin_top = pad
		sb.content_margin_bottom = pad
		return sb
	b.add_theme_stylebox_override("normal", mk.call(Color(0.36, 0.18, 0.07, 0.97), accent))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.48, 0.25, 0.1, 0.98), accent.lightened(0.3)))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.24, 0.12, 0.05), accent))
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func relayout() -> void:
	var sz: = size
	if sz.x <= 0.0:
		return
	ui_scale = clampf(minf(sz.x, sz.y) / 700.0, 0.74, 1.2)
	portrait = sz.y > sz.x * 1.1
	var top: = UIKit.safe(self, "top")
	var right: = UIKit.safe(self, "right")
	var m: = int(10 * ui_scale)

	res_box.reset_size()
	for key: String in res_labels:
		var l: Label = res_labels[key]
		l.add_theme_font_size_override("font_size", int((15 if portrait else 19) * ui_scale))
		l.custom_minimum_size = Vector2((38 if portrait else 46) * ui_scale, 0)
	var pill_size: = int((26 if portrait else 34) * ui_scale)
	for pill: Node in res_box.get_children():
		var ic: = pill.get_child(0).get_child(0) as TextureRect
		ic.custom_minimum_size = Vector2(pill_size, pill_size)
		var sb: = (pill as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		sb.content_margin_right = int(8 * ui_scale)
		sb.border_color = Color(1, 0.8, 0.3, 0.9)
	var card_w: = (190 if not portrait else 150) * ui_scale
	player_card.custom_minimum_size = Vector2(card_w, 0)
	name_label.add_theme_font_size_override("font_size", int((16 if portrait else 18) * ui_scale))
	level_label.add_theme_font_size_override("font_size", int((13 if portrait else 15) * ui_scale))
	trophies_label.add_theme_font_size_override("font_size", int((15 if portrait else 18) * ui_scale))
	xp_bar.custom_minimum_size = Vector2((70 if portrait else 100) * ui_scale, 8)
	var av: = player_card.get_child(0).get_child(0) as TextureRect
	av.custom_minimum_size = Vector2((40 if portrait else 54) * ui_scale, (40 if portrait else 54) * ui_scale)

	var nav_sz: = int(62 * ui_scale)
	var sep: = int((13 if portrait else 13) * ui_scale)
	nav.add_theme_constant_override("separation", sep)
	for i in range(nav.get_child_count()):
		var b: = nav.get_child(i) as Button
		var s: = int((68 if i == 0 else nav_sz) * ui_scale)
		b.custom_minimum_size = Vector2(s, s)
	collect_btn.custom_minimum_size = Vector2(int(60 * ui_scale), int(60 * ui_scale))

	await get_tree().process_frame
	player_card.position = Vector2(m + UIKit.safe(self, "left"), m + top)
	player_card.reset_size()
	res_box.position = Vector2.ZERO
	res_box.reset_size()
	var rb: = res_box.get_combined_minimum_size()
	if portrait:
		var avail: = sz.x - 2 * m
		if rb.x > avail:
			res_box.scale = Vector2.ONE * (avail / rb.x)
		else:
			res_box.scale = Vector2.ONE
		var rw: = rb.x * res_box.scale.x
		res_box.position = Vector2((sz.x - rw) * 0.5, player_card.position.y + player_card.size.y + 8)
		player_card.position = Vector2(m + UIKit.safe(self, "left"), m + top)
	else:
		res_box.scale = Vector2.ONE
		res_box.position = Vector2(sz.x - rb.x - m - right, m + top)
	nav.position = Vector2.ZERO
	nav.reset_size()
	var nb: = nav.get_combined_minimum_size()
	var bottom: = UIKit.safe(self, "bottom")
	var map_btn: = nav.get_child(0) as Button
	var col_x: = sz.x - nb.x - m - right
	if portrait:
		var top_y: = res_box.position.y + rb.y * res_box.scale.y + 14
		if top_y + nb.y > sz.y - m - bottom:
			nav.scale = Vector2.ONE * clampf((sz.y - m - bottom - top_y) / nb.y, 0.6, 1.0)
		else:
			nav.scale = Vector2.ONE
		nav.position = Vector2(col_x, top_y)
	else:
		nav.scale = Vector2.ONE
		var top_y2: = player_card.position.y + player_card.size.y + 14
		if top_y2 + nb.y > sz.y - m - bottom:
			nav.scale = Vector2.ONE * clampf((sz.y - m - bottom - top_y2) / nb.y, 0.6, 1.0)
		nav.position = Vector2(col_x, top_y2)
	var nav_rect: = Rect2(nav.position, nb * nav.scale)
	collect_btn.scale = Vector2.ONE
	collect_btn.position = Vector2(nav_rect.position.x - collect_btn.size.x - 10, nav_rect.position.y + (map_btn.size.y * nav.scale.y - collect_btn.size.y) * 0.5)
	if portrait:
		collect_btn.position = Vector2(nav_rect.position.x - collect_btn.size.x * 0.5, nav_rect.end.y + 10)
	toast_box.position = Vector2.ZERO
	toast_box.reset_size()
	var tb: = toast_box.get_combined_minimum_size()
	toast_box.position = Vector2((sz.x - tb.x) * 0.5, player_card.position.y + player_card.size.y + 12 if not portrait else res_box.position.y + rb.y * res_box.scale.y + 8)
	_layout_guide()
	banner.reset_size()
	banner.position = Vector2((sz.x - banner.size.x) * 0.5, sz.y - banner.size.y - m - bottom)
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
		panel = null
		if panel_name != "":
			var n: = panel_name
			open_panel(n)


var panel_name: = ""




func refresh() -> void:
	if res_labels.is_empty() or Kingdom.data.is_empty():
		return
	for key: String in res_labels:
		(res_labels[key] as Label).text = GameDB.format_num(Kingdom.res(key))
	name_label.text = str(Kingdom.data["player"]).replace("[", "(")
	level_label.text = "Nv %d" % Kingdom.player_level()
	xp_bar.value = Kingdom.xp_progress() * 100.0
	trophies_label.text = str(int(Kingdom.data["trophies"]))
	var total: = 0.0
	if view != null:
		for b: Dictionary in Kingdom.buildings():
			total += Kingdom.pocket_of(b)
	var show: = total >= 8.0
	collect_btn.visible = show
	if show:
		collect_label.text = GameDB.format_num(total)
	collect_btn.pivot_offset = collect_btn.size * 0.5
	var s: = 1.0 + 0.07 * sin(_t * 5.0)
	collect_btn.scale = Vector2(s, s)
	var badge: = nav_buttons.get("missions") as Button
	if badge != null:
		var ready: = 0
		for m: Dictionary in Kingdom.missions():
			if int(m["progress"]) >= int(m["goal"]) and not bool(m["claimed"]):
				ready += 1
		_set_badge(badge, ready)
	_set_badge(nav_buttons.get("reports") as Button, mini(9, Kingdom.data.get("reports", []).size()))


func _set_badge(b: Button, count: int) -> void:
	var l: = b.get_node_or_null("badge") as Label
	if count <= 0:
		if l != null:
			l.visible = false
		return
	if l == null:
		l = UIKit.label("", 14, Color.WHITE, 6, UIKit.black())
		l.name = "badge"
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.visible = true
	l.text = str(count) if count < 9 else "9+"
	l.position = Vector2(b.size.x - 18, -4)


func _process(delta: float) -> void:
	_t += delta
	_update_horde()
	if not res_labels.is_empty():
		for key: String in res_labels:
			(res_labels[key] as Label).text = GameDB.format_num(Kingdom.res(key))




func open_panel(name: String) -> void:
	close_panel(true)
	panel_name = name
	match name:
		"build":
			panel = GamePanel.BuildPanel.new()
			panel.setup(self, "Construções")
		"army":
			panel = GamePanel.ArmyPanel.new()
			panel.setup(self, "Treinar Tropas")
		"hero":
			panel = GamePanel.HeroPanel.new()
			panel.setup(self, GameDB.HERO["name"])
		"missions":
			panel = GamePanel.MissionsPanel.new()
			panel.setup(self, "Missões Diárias")
		"clan":
			panel = GamePanel.ClanPanel.new()
			panel.setup(self, "Clã")
		"rank":
			panel = GamePanel.RankingPanel.new()
			panel.setup(self, "Ranking Global")
		"reports":
			panel = GamePanel.ReportsPanel.new()
			panel.setup(self, "Relatórios & Defesa")
	add_child(panel)
	panel_opened.emit(name)


func open_building_info(kind: String) -> void:
	close_panel(true)
	panel_name = "build"
	panel = GamePanel.BuildingInfoPanel.new()
	(panel as GamePanel.BuildingInfoPanel).setup_info(self, kind)
	add_child(panel)
	panel_opened.emit("build")


func open_selected(id: int) -> void:
	if view != null and view.mode != "normal":
		return
	close_panel(true)
	panel_name = "selected"
	panel = GamePanel.SelectedBuildingPanel.new()
	(panel as GamePanel.SelectedBuildingPanel).setup_sel(self, id)
	add_child(panel)
	panel_opened.emit("selected")


func close_panel(silent: bool = false) -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	panel = null
	if view != null:
		view.set_selected(-1)
	var had: = panel_name != ""
	panel_name = ""
	if had and not silent:
		panel_closed.emit()


func is_panel_open() -> bool:
	return panel != null and is_instance_valid(panel)




func toast(text: String, kind: String = "info") -> void:
	if toast_box == null:
		return
	while toast_box.get_child_count() >= 4:
		var old: = toast_box.get_child(0)
		old.queue_free()
		toast_box.remove_child(old)
	var p: = PanelContainer.new()
	var col: = Color(0.2, 0.1, 0.04, 0.95)
	var border: = UIKit.C.gold
	match kind:
		"good":
			border = Color("7cff5a")
		"bad":
			col = Color(0.36, 0.08, 0.05, 0.95)
			border = Color("ff8a7a")
		"level":
			col = Color(0.3, 0.16, 0.5, 0.96)
			border = Color("ffd23a")
	p.add_theme_stylebox_override("panel", UIKit.panel_style(col, border, 14, 3, true))
	var l: = UIKit.label(text, int(17 * ui_scale), Color.WHITE, 5, UIKit.black())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(380.0 * ui_scale, size.x * 0.6), 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(p)
	p.reset_size()
	var tw: = create_tween()
	p.modulate.a = 0.0
	p.position.y -= 14
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(p, "position:y", p.position.y + 14, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


func celebrate(text: String) -> void:
	Sfx.play("levelup")
	var l: = UIKit.title_label(text, int(64 * ui_scale), UIKit.C.gold)
	add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.2, 0.2)
	l.modulate.a = 0.0
	var tw: = create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func set_guide(text: String) -> void:
	if guide_label == null:
		return
	if text.is_empty():
		guide.visible = false
		return
	guide_label.text = text
	guide.visible = true
	_layout_guide()


func _layout_guide() -> void:
	if guide == null:
		return
	guide.reset_size()
	var top: = 10.0 + UIKit.safe(self, "top")
	var vp: = get_viewport_rect().size
	if vp.y > vp.x * 1.1:
		guide.position = Vector2((size.x - guide.size.x) * 0.5, top + player_card.size.y + 56)
	else:
		guide.position = Vector2(14 + UIKit.safe(self, "left"), top + maxf(70, player_card.size.y) + 12)


func _on_mode_changed(mode: String, reason: String) -> void:
	if mode == "normal":
		banner.visible = false
		return
	var verb: = "colocar" if mode == "placing" else "mover"
	banner_label.text = ("Toque num espaço livre para %s • %s" % [verb, reason]) if not reason.is_empty() else("Toque num espaço livre para %s" % verb)
	banner_label.add_theme_color_override("font_color", Color.WHITE if reason.is_empty() else Color("ffb3a3"))
	banner.visible = true
	banner.reset_size()
	banner.position = Vector2((size.x - banner.size.x) * 0.5, size.y - banner.size.y - 12 - UIKit.safe(self, "bottom"))


func confirm(text: String, cb: Callable) -> void:
	if confirm_layer != null and is_instance_valid(confirm_layer):
		confirm_layer.queue_free()
	confirm_layer = UIKit.dim_background(0.55)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(confirm_layer)
	var p: = UIKit.wood_panel(14)
	confirm_layer.add_child(p)
	var v: = UIKit.vbox(10)
	p.add_child(v)
	var l: = UIKit.label(text, int(19 * ui_scale), Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(260 * ui_scale, 0)
	v.add_child(l)
	var h: = UIKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var yes: = UIKit.button("Confirmar", "green", 19)
	yes.pressed.connect(func() -> void:
		_dismiss_confirm()
		cb.call())
	var no: = UIKit.button("Cancelar", "wood", 19)
	no.pressed.connect(_dismiss_confirm)
	h.add_child(yes)
	h.add_child(no)
	v.add_child(h)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH


func _dismiss_confirm() -> void:
	if confirm_layer != null and is_instance_valid(confirm_layer):
		confirm_layer.queue_free()
	confirm_layer = null


func _gain_text(g: Dictionary) -> String:
	var parts: = PackedStringArray()
	for key: String in GameDB.RESOURCES:
		if g.has(key):
			parts.append("%s %s" % [GameDB.format_num(float(g[key])), GameDB.RES_NAME[key]])
	return ", ".join(parts)
