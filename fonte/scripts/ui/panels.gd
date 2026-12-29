class_name GamePanel
extends Control



var hud: GameHUD
var body: VBoxContainer
var title_bar: Label
var _timer: = 0.0
var _title: = ""


func setup(h: GameHUD, title: String) -> void:
	hud = h
	_title = title
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: = UIKit.dim_background(0.5)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hud.close_panel())
	add_child(dim)
	var frame: = UIKit.wood_panel(12)
	add_child(frame)
	var v: = UIKit.vbox(8)
	frame.add_child(v)
	var head: = UIKit.hbox(10)
	var t: = UIKit.label(title, int(30 * hud.ui_scale), UIKit.C.gold, 8, UIKit.display())
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close: = UIKit.button("X", "red", 20)
	close.custom_minimum_size = Vector2(46, 46)
	close.pressed.connect(func() -> void: hud.close_panel())
	head.add_child(close)
	v.add_child(head)
	v.add_child(UIKit.separator())
	body = UIKit.vbox(8)
	var sc: = UIKit.scroll(body)
	v.add_child(sc)
	_layout(frame)


func _layout(frame: PanelContainer) -> void:
	var sz: = size
	if sz.x < 1.0 or sz.y < 1.0:
		sz = get_viewport_rect().size
	var sc: = hud.ui_scale if hud != null else 1.0
	var portrait: = sz.y > sz.x * 1.1
	if portrait:
		var ph: = minf(sz.y * 0.72, 680.0 * sc)
		frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		frame.offset_left = 8.0
		frame.offset_right = -8.0
		frame.offset_bottom = -10.0 - UIKit.safe(self, "bottom")
		frame.offset_top = frame.offset_bottom - ph
	else:
		var pw: = minf(600.0 * sc, sz.x - 24.0)
		var ph: = minf(sz.y - 24.0, 480.0 * sc)
		frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		frame.offset_left = 14.0 + UIKit.safe(self, "left")
		frame.offset_right = frame.offset_left + pw
		frame.offset_top = - ph * 0.5
		frame.offset_bottom = ph * 0.5


func _ready() -> void:
	_build()
	resized.connect(_relayout)
	_relayout.call_deferred()


func _relayout() -> void:
	var frame: = get_child(1) as PanelContainer
	if frame != null:
		_layout(frame)


func _process(delta: float) -> void:
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		_build()


func _build() -> void:
	if body == null:
		return
	for c: Node in body.get_children():
		c.queue_free()
	content()
	_timer = 0.0



func content() -> void:
	pass




func fs(base: int) -> int:
	return maxi(12, int(float(base) * hud.ui_scale))


func row(label_text: String, value_text: String, value_color: Color = Color.WHITE) -> HBoxContainer:
	var h: = UIKit.hbox(10)
	var l: = UIKit.label(label_text, fs(19), UIKit.C.gold_pale)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UIKit.label(value_text, fs(19), value_color))
	body.add_child(h)
	return h


func res_row(cost: Dictionary, have: bool = true) -> void:
	body.add_child(UIKit.cost_label(cost, Kingdom.data["res"] if have else { }))


func icon_row(tex: Texture2D, title: String, sub: String, right: Control = null) -> HBoxContainer:
	var h: = UIKit.hbox(10)
	h.add_child(UIKit.icon(tex, fs(52)))
	var v: = UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(title, fs(20), Color.WHITE))
	if not sub.is_empty():
		var s: = UIKit.label(sub, fs(15), UIKit.C.gold_pale, 4)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(120, 0)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(s)
	h.add_child(v)
	if right != null:
		h.add_child(right)
	return h


func card(child: Control, bg: Color = Color(0.18, 0.09, 0.04, 0.7)) -> PanelContainer:
	var p: = PanelContainer.new()
	var sb: = UIKit.panel_style(bg, Color(1, 0.78, 0.3, 0.55), 12, 2, false)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(child)
	body.add_child(p)
	return p


func progress_bar(ratio: float, color: Color, w: float = 0) -> ProgressBar:
	var pb: = ProgressBar.new()
	pb.show_percentage = false
	pb.value = clampf(ratio, 0.0, 1.0) * 100.0
	pb.custom_minimum_size = Vector2(w, fs(18))
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.04, 0.02, 0.9)
	bg.set_corner_radius_all(8)
	var fg: = StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(8)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb




class BuildPanel extends GamePanel:
	func content() -> void:
		var grid: = GridContainer.new()
		grid.columns = 2 if hud.portrait else 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(grid)
		for kind: String in GameDB.BUILD_ORDER:
			if kind == "townhall":
				continue
			var bd: Dictionary = GameDB.B[kind] as Dictionary
			var card: = Button.new()
			card.focus_mode = Control.FOCUS_NONE
			card.custom_minimum_size = Vector2(((get_viewport_rect().size.x - 56.0) * 0.5) if hud.portrait else 184.0 * hud.ui_scale, 96)
			card.clip_contents = true
			var sb: = UIKit.button_style(Color(0.42, 0.21, 0.09, 0.95), UIKit.C.brown, Color(1, 0.78, 0.3, 0.8), 14, 3)
			card.add_theme_stylebox_override("normal", sb)
			card.add_theme_stylebox_override("hover", sb)
			card.add_theme_stylebox_override("pressed", UIKit.button_style(UIKit.C.brown, UIKit.C.brown))
			card.add_theme_stylebox_override("disabled", UIKit.button_style(Color(0.22, 0.18, 0.16, 0.9), Color(0.3, 0.25, 0.2)))
			var req_err: = Kingdom.requirement_error(kind, 1)
			var count_err: = Kingdom.count_error(kind)
			var cost: = GameDB.build_cost(kind, 1)
			var afford: = Kingdom.can_afford(cost)
			card.disabled = not req_err.is_empty() or not count_err.is_empty()
			var h: = UIKit.hbox(8)
			h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			h.offset_left = 8
			h.offset_right = -6
			h.offset_top = 4
			h.offset_bottom = -4
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(UIKit.icon(bd["tex"], 74))
			var v: = UIKit.vbox(2)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var name: = UIKit.label(bd["name"], fs(18), Color.WHITE, 5)
			name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(name)
			var info: = RichTextLabel.new()
			info.bbcode_enabled = true
			info.fit_content = true
			info.scroll_active = false
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info.add_theme_font_override("normal_font", UIKit.bold())
			info.add_theme_font_size_override("normal_font_size", fs(14))
			var line: = "[color=#%s]%s[/color]" % ["ffd45c" if afford else "ff7b5a", _cost_text(cost)]
			if not req_err.is_empty():
				line = "[color=#ff7b5a]%s[/color]" % req_err
			elif not count_err.is_empty():
				line = "[color=#ffb35a]%s[/color]" % count_err
			elif kind == "wall":
				line += "\n[color=#cfe8b0]%d/%d colocadas[/color]" % [Kingdom.count_of("wall"), GameDB.max_count("wall", 1)]
			info.text = line
			v.add_child(info)
			h.add_child(v)
			card.add_child(h)
			var k: = kind
			card.pressed.connect(func() -> void:
				Sfx.play("click")
				hud.open_building_info(k))
			grid.add_child(card)
		var tip: = UIKit.label("Dica: use gemas para acelerar construções no painel do prédio.", fs(15), UIKit.C.gold_pale, 4)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(tip)

	func _cost_text(cost: Dictionary) -> String:
		var parts: = PackedStringArray()
		for key: String in GameDB.RESOURCES:
			if cost.has(key):
				parts.append("%s %s" % [GameDB.RES_NAME[key], GameDB.format_num(float(cost[key]))])
		return "  ".join(parts)


class BuildingInfoPanel extends GamePanel:
	var kind: = "farm"

	func setup_info(h: GameHUD, k: String) -> void:
		kind = k
		setup(h, GameDB.B[k]["name"])

	func content() -> void:
		var bd: Dictionary = GameDB.B[kind] as Dictionary
		icon_row(bd["tex"], bd["name"], bd["desc"])
		var cost: = GameDB.build_cost(kind, 1)
		row("Tempo de construção", GameDB.format_time(GameDB.build_time(kind, 1)))
		row("Limite", "%d" % GameDB.max_count(kind, maxi(1, Kingdom.townhall_level())))
		body.add_child(UIKit.cost_label(cost, Kingdom.data["res"]))
		var err: = Kingdom.requirement_error(kind, 1)
		if err.is_empty():
			err = Kingdom.count_error(kind)
		if not err.is_empty():
			body.add_child(UIKit.label(err, fs(18), Color("ff9a7a")))
		var btn: = UIKit.button("Construir" if err.is_empty() else err, "green" if err.is_empty() else "wood", fs(22))
		btn.custom_minimum_size = Vector2(0, 58)
		btn.disabled = not err.is_empty() or not Kingdom.can_afford(cost)
		btn.pressed.connect(func() -> void:
			if hud.view == null:
				return
			hud.close_panel()
			hud.view.start_place(kind))
		body.add_child(btn)
		if not Kingdom.can_afford(cost) and err.is_empty():
			body.add_child(UIKit.label("Recursos insuficientes", fs(16), Color("ff9a7a")))


class SelectedBuildingPanel extends GamePanel:
	var id: = -1

	func setup_sel(h: GameHUD, building_id: int) -> void:
		id = building_id
		var b: = Kingdom.building_by_id(id)
		setup(h, GameDB.B[b.get("kind", "farm")]["name"] if not b.is_empty() else "Prédio")

	func content() -> void:
		var b: = Kingdom.building_by_id(id)
		if b.is_empty():
			body.add_child(UIKit.label("Prédio removido", fs(20)))
			return
		var kind: String = b["kind"]
		var bd: Dictionary = GameDB.B[kind]
		var lvl: = int(b["level"])
		var under: = bool(b.get("building", false))
		icon_row(bd["tex"], "%s — Nível %d" % [bd["name"], lvl], "" if under else bd["desc"])
		if under:
			var total: = float(b.get("build_total", 1.0))
			var left: = float(b["build_left"])
			var p: = 1.0 - left / maxf(0.01, total)
			body.add_child(progress_bar(p, Color("ffd23a"), fs(260)))
			row("Em construção", "%d%% • falta %s" % [int(p * 100.0), GameDB.format_time(left)], Color("ffe9a8"))
			var gem: = Kingdom.gem_cost_for(id)
			var acc: = UIKit.button("Acelerar  (%d gemas)" % gem, "gold", fs(20))
			acc.disabled = Kingdom.res("gem") < gem
			acc.pressed.connect(func() -> void:
				var e: = Kingdom.accelerate(id)
				if e.is_empty():
					Sfx.play("magic")
					hud.toast("%s concluída!" % bd["name"], "good")
				else:
					hud.toast(e, "bad"))
			body.add_child(acc)
			return
		var rate: = GameDB.prod_rate(kind, lvl)
		if not rate.is_empty():
			for key: String in rate:
				row("Produção de %s" % GameDB.RES_NAME[key], "%s/min" % GameDB.format_num(float(rate[key]) * 60.0), Color("a6ff7a"))
			row("Armazenado", GameDB.format_num(Kingdom.pocket_of(b)))
			if Kingdom.pocket_of(b) >= 1.0:
				var col: = UIKit.button("Coletar", "green", fs(20))
				col.pressed.connect(func() -> void:
					var g: = Kingdom.collect(id)
					if not g.is_empty():
						Sfx.play("coin")
						hud.toast("+" + _gain_text(g), "good"))
				body.add_child(col)
		match kind:
			"townhall":
				row("População máxima", "%d" % Kingdom.population_cap())
				row("Nível máximo dos prédios", "%d" % lvl)
			"storage":
				row("Capacidade extra", "%s por recurso" % GameDB.format_num(GameDB.storage_cap(lvl, 1)))
			"house":
				row("População", "+%d" % (6 * lvl))
			"barracks":
				row("Treino", "%d%% mais rápido" % int((GameDB.troop_speed_mult(lvl) - 1.0) * 100.0))
			"academy", "forge":
				row("Poder das tropas", "+%d%%" % int((GameDB.troop_power_bonus(lvl if kind == "academy" else 0, lvl if kind == "forge" else 0) - 1.0) * 100.0))
			"temple":
				row("Nível máximo do herói", "%d" % (lvl * 3))
			"tower_arrow", "tower_cannon", "wall":
				var d: Dictionary = bd.get("def", { })
				if d.has("dmg"):
					row("Dano por tiro", GameDB.format_num(float(d["dmg"]) * lvl))
					row("Alcance", "%.1f" % d["range"])
				else:
					row("Vida da muralha", GameDB.format_num(float(d["hp"]) * lvl))
		row("Próximo nível", "Nível %d" % (lvl + 1))
		var nxt: = GameDB.build_cost(kind, lvl + 1)
		body.add_child(UIKit.cost_label(nxt, Kingdom.data["res"]))
		var up_err: = Kingdom.requirement_error(kind, lvl + 1)
		if lvl + 1 > int(bd["max_level"]):
			up_err = "Nível máximo"
		if not up_err.is_empty():
			body.add_child(UIKit.label(up_err, fs(17), Color("ff9a7a")))
		var btns: = UIKit.hbox(8)
		var up: = UIKit.button("Melhorar", "green", fs(20))
		up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up.custom_minimum_size = Vector2(0, 56)
		up.disabled = not up_err.is_empty() or not Kingdom.can_afford(nxt) or Kingdom.builders_busy() >= Kingdom.builder_limit()
		up.pressed.connect(func() -> void:
			var e: = Kingdom.upgrade(id)
			if e.is_empty():
				Sfx.play("build")
				hud.toast("Melhoria iniciada!", "info")
			else:
				hud.toast(e, "bad"))
		btns.add_child(up)
		if kind != "townhall":
			var mv: = UIKit.button("Mover", "blue", fs(20))
			mv.custom_minimum_size = Vector2(0, 56)
			mv.pressed.connect(func() -> void:
				hud.close_panel()
				if hud.view != null:
					hud.view.start_move(id))
			btns.add_child(mv)
			var sell: = UIKit.button("Vender", "red", fs(20))
			sell.custom_minimum_size = Vector2(0, 56)
			sell.pressed.connect(func() -> void:
				hud.confirm("Vender %s? Você recebe metade dos recursos." % bd["name"], func() -> void:
					Kingdom.sell(id)
					hud.close_panel()
					hud.toast("Prédio demolido", "info")))
			btns.add_child(sell)
		body.add_child(btns)

	func _gain_text(g: Dictionary) -> String:
		var parts: = PackedStringArray()
		for key: String in GameDB.RESOURCES:
			if g.has(key):
				parts.append("%s %s" % [GameDB.format_num(float(g[key])), GameDB.RES_NAME[key]])
		return ", ".join(parts)


class ArmyPanel extends GamePanel:
	func content() -> void:
		var used: = Kingdom.used_pop()
		var cap: = Kingdom.army_cap()
		var h: = UIKit.hbox(8)
		var l: = UIKit.label("Exército: %d / %d" % [used, cap], fs(20), Color.WHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UIKit.icon(GameDB.RES_ICON["food"], fs(26)))
		h.add_child(UIKit.label(GameDB.format_num(Kingdom.res("food")), fs(20), Color.WHITE))
		body.add_child(h)
		body.add_child(progress_bar(float(used) / maxf(1.0, float(cap)), Color("ff8a1f"), fs(240)))
		var training: Array = Kingdom.data["training"]
		if not training.is_empty():
			var tcard: = UIKit.vbox(4)
			var th: = UIKit.hbox(8)
			th.add_child(UIKit.label("Treinando (%d na fila)" % training.size(), fs(18), Color("ffe9a8")))
			var cancel: = UIKit.button("Cancelar último", "red", fs(15))
			cancel.custom_minimum_size = Vector2(0, 40)
			cancel.pressed.connect(func() -> void:
				Kingdom.cancel_train()
				_build())
			th.add_child(cancel)
			tcard.add_child(th)
			var icons: = UIKit.hbox(2)
			for i in range(mini(10, training.size())):
				icons.add_child(UIKit.icon(GameDB.TROOP_ICON[training[i]["type"]], fs(38)))
			tcard.add_child(icons)
			var first: Dictionary = training[0]
			var ratio: = 1.0 - float(first["left"]) / maxf(0.01, float(first["total"]))
			tcard.add_child(progress_bar(ratio, Color("62d63c"), fs(200)))
			tcard.add_child(UIKit.label("Próxima tropa em %s" % GameDB.format_time(float(first["left"])), fs(15), UIKit.C.cream))
			card(tcard, Color(0.2, 0.1, 0.04, 0.8))
		for type: String in GameDB.TROOP_ORDER:
			var t: Dictionary = GameDB.T[type]
			var unlocked: = Kingdom.troop_unlocked(type)
			var req: = ""
			if not unlocked:
				var r: Dictionary = t["req"]
				for k: String in r:
					req = "Requer %s nível %d" % [GameDB.building(k)["name"], r[k]]
			var have: = int(Kingdom.my_army().get(type, 0))
			var btns: = UIKit.vbox(4)
			var add1: = UIKit.button("+1", "green", fs(17))
			add1.custom_minimum_size = Vector2(64, 42)
			add1.disabled = not unlocked
			add1.pressed.connect(func() -> void: _train(type, 1))
			var add5: = UIKit.button("+5", "green", fs(17))
			add5.custom_minimum_size = Vector2(64, 42)
			add5.disabled = not unlocked
			add5.pressed.connect(func() -> void: _train(type, 5))
			btns.add_child(add1)
			btns.add_child(add5)
			var title: = "%s  x%d" % [t["name"], have]
			var sub: = req if not unlocked else "%s • %s" % [_cost(t["cost"]), GameDB.format_time(Kingdom.training_time(type))]
			card(icon_row(t["tex"], title, sub, btns), Color(0.2, 0.1, 0.04, 0.8) if unlocked else Color(0.14, 0.1, 0.08, 0.85))

	func _cost(cost: Dictionary) -> String:
		var parts: = PackedStringArray()
		for key: String in GameDB.RESOURCES:
			if cost.has(key):
				parts.append("%s %s" % [GameDB.format_num(float(cost[key])), GameDB.RES_NAME[key]])
		return "  ".join(parts)

	func _train(type: String, n: int) -> void:
		var done: = 0
		var last: = ""
		for i in range(n):
			var e: = Kingdom.train(type)
			if not e.is_empty():
				last = e
				break
			done += 1
		if done > 0:
			Sfx.play("train")
			hud.toast("Treinando %dx %s" % [done, GameDB.T[type]["name"]], "good")
		if not last.is_empty():
			Sfx.play("error")
			hud.toast(last, "bad")
		_build()


class HeroPanel extends GamePanel:
	func content() -> void:
		var hs: = Kingdom.hero_stats()
		var lvl: = int(Kingdom.data["hero"]["level"])
		var alive: = bool(Kingdom.data["hero"].get("alive", true))
		var locked: = Kingdom.temple_level() < 1
		icon_row(GameDB.HERO["tex"], "%s — Nível %d" % [GameDB.HERO["name"], lvl], GameDB.HERO["title"] + (" • Caído em batalha" if not alive else " • Pronto para batalha"))
		row("Vida", GameDB.format_num(hs["hp"]), Color("a6ff7a"))
		row("Dano", GameDB.format_num(hs["dmg"]), Color("ff9a7a"))
		row("Velocidade", "%d" % int(GameDB.HERO["speed"]))
		var xp_ratio: = clampf(float(Kingdom.data["hero"]["xp"]) / Kingdom.hero_xp_next(), 0.0, 1.0)
		body.add_child(UIKit.label("Experiência %d / %d" % [int(Kingdom.data["hero"]["xp"]), int(Kingdom.hero_xp_next())], fs(16), UIKit.C.gold_pale))
		body.add_child(progress_bar(xp_ratio, Color("3fa9f5"), fs(220)))
		row("Nível máximo", "%d (Templo nível %d)" % [Kingdom.hero_max_level(), Kingdom.temple_level()])
		card(UIKit.label("Habilidade: %s\n%s" % [GameDB.HERO["ability"], GameDB.HERO["ability_desc"]], fs(16), Color("e2c8ff"), 4))
		if locked:
			body.add_child(UIKit.label("Construa um Templo para desbloquear o Herói.", fs(18), Color("ffb35a")))
		elif not alive:
			var cost: Dictionary = GameDB.HERO["train_cost"]
			body.add_child(UIKit.cost_label(cost, Kingdom.data["res"]))
			var b: = UIKit.button("Reanimar Herói  (%d ouro)" % int(cost["gold"]), "gold", fs(20))
			b.custom_minimum_size = Vector2(0, 56)
			b.disabled = not Kingdom.can_afford(cost)
			b.pressed.connect(func() -> void:
				var e: = Kingdom.train_hero()
				if e.is_empty():
					Sfx.play("levelup")
					hud.toast("%s voltou!" % GameDB.HERO["name"], "level")
				else:
					hud.toast(e, "bad"))
			body.add_child(b)


class MissionsPanel extends GamePanel:
	func content() -> void:
		var list: = Kingdom.missions()
		for i in range(list.size()):
			var m: Dictionary = list[i]
			var done: = int(m["progress"]) >= int(m["goal"])
			var v: = UIKit.vbox(4)
			var h: = UIKit.hbox(8)
			var l: = UIKit.label(m["text"], fs(18), Color.WHITE)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			var btn: = UIKit.button("Resgatar", "gold", fs(16))
			btn.custom_minimum_size = Vector2(0, 42)
			btn.disabled = not done or bool(m["claimed"])
			if bool(m["claimed"]):
				btn.text = "Feita"
			var idx: = i
			btn.pressed.connect(func() -> void:
				var e: = Kingdom.claim_mission(idx)
				if e.is_empty():
					Sfx.play("levelup")
					hud.toast("Recompensa recebida!", "level")
				else:
					hud.toast(e, "bad")
				_build())
			h.add_child(btn)
			v.add_child(h)
			v.add_child(progress_bar(float(m["progress"]) / maxf(1.0, float(m["goal"])), Color("ffc83d"), fs(200)))
			v.add_child(UIKit.cost_label(m["reward"]))
			card(v, Color(0.2, 0.1, 0.04, 0.8) if not bool(m["claimed"]) else Color(0.12, 0.1, 0.08, 0.8))
		body.add_child(UIKit.label("Novas missões todo dia às 00h (horário de Brasília).", fs(14), UIKit.C.gold_pale, 4))


class ClanPanel extends GamePanel:
	var input: LineEdit
	var _chat_size: = -1

	func content() -> void:
		var clan: = Kingdom.clan()
		if not bool(clan.get("joined", false)):
			icon_row(preload("res://assets/art/icons/clan.png"), "Sem clã", "Junte-se a um clã para conversar, trocar tropas e competir.")
			var b: = UIKit.button("Entrar em um Clã", "green", fs(22))
			b.custom_minimum_size = Vector2(0, 58)
			b.pressed.connect(func() -> void:
				Kingdom.join_clan()
				Sfx.play("levelup")
				_build())
			body.add_child(b)
			return
		row("Clã", clan["name"], Color("ffe9a8"))
		row("Doações recebidas", "%d tropas" % int(clan.get("donations", 0)))
		var rein: = UIKit.button("Pedir Reforços  (10 gemas)", "blue", fs(18))
		rein.custom_minimum_size = Vector2(0, 50)
		rein.pressed.connect(func() -> void:
			var r: = Kingdom.request_reinforcements()
			if r.begins_with("Doações") or r.begins_with("Entre"):
				hud.toast(r, "bad")
				Sfx.play("error")
			else:
				hud.toast(r, "good")
				Sfx.play("train"))
		body.add_child(rein)
		var chat: Array = clan.get("chat", [])
		if chat.size() != _chat_size or input == null:
			_chat_size = chat.size()
			var v: = UIKit.vbox(4)
			for msg: Dictionary in chat.slice(maxi(0, chat.size() - 25)):
				var r: = RichTextLabel.new()
				r.bbcode_enabled = true
				r.fit_content = true
				r.scroll_active = false
				r.add_theme_font_override("normal_font", UIKit.bold())
				r.add_theme_font_size_override("normal_font_size", fs(15))
				r.add_theme_font_size_override("bold_font_size", fs(15))
				r.text = "[color=#ffd45c]%s:[/color] %s" % [str(msg["author"]).replace("[", "("), str(msg["text"]).replace("[", "(")]
				v.add_child(r)
			card(v, Color(0.1, 0.06, 0.03, 0.8))
		var h: = UIKit.hbox(6)
		input = LineEdit.new()
		input.placeholder_text = "Mensagem ao clã..."
		input.max_length = 120
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input.custom_minimum_size = Vector2(0, 50)
		input.add_theme_font_override("font", UIKit.bold())
		input.add_theme_font_size_override("font_size", fs(17))
		input.text_submitted.connect(func(t: String) -> void: _send(t))
		h.add_child(input)
		var send: = UIKit.button("Enviar", "green", fs(17))
		send.pressed.connect(func() -> void: _send(input.text))
		h.add_child(send)
		body.add_child(h)

	func _send(t: String) -> void:
		if t.strip_edges().is_empty():
			return
		Kingdom.send_clan_message(t)
		Sfx.play("confirm")
		input.text = ""
		_chat_size = -1
		_build()

	func _process(delta: float) -> void:
		if input != null and input.has_focus():
			return
		super(delta)


class RankingPanel extends GamePanel:
	func content() -> void:
		var entries: = Kingdom.leaderboard()
		var v: = UIKit.vbox(3)
		for i in range(entries.size()):
			var e: Dictionary = entries[i]
			var h: = UIKit.hbox(8)
			var pos: = UIKit.label("#%d" % (i + 1), fs(17), UIKit.C.gold if i < 3 else Color.WHITE, 4, UIKit.black())
			pos.custom_minimum_size = Vector2(fs(50), 0)
			h.add_child(pos)
			var n: = UIKit.label(e["name"], fs(16), Color("ffe9a8") if e["me"] else Color.WHITE, 4)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.clip_text = true
			h.add_child(n)
			h.add_child(UIKit.icon(preload("res://assets/art/icons/trophy.png"), fs(24)))
			h.add_child(UIKit.label(GameDB.format_num(float(e["trophies"])), fs(17), Color.WHITE))
			if e["me"]:
				var sb: = StyleBoxFlat.new()
				sb.bg_color = Color(1, 0.78, 0.24, 0.18)
				sb.set_corner_radius_all(8)
				var p: = PanelContainer.new()
				p.add_theme_stylebox_override("panel", sb)
				p.add_child(h)
				v.add_child(p)
			else:
				v.add_child(h)
		body.add_child(v)


class ReportsPanel extends GamePanel:
	func content() -> void:
		var reports: Array = Kingdom.data.get("reports", [])
		var warn: = Kingdom.seconds_to_horde()
		card(UIKit.label("Próxima horda bárbara em %s.\nDefesa atual: %d pontos." % [GameDB.format_time(warn), int(Kingdom.defense_power())], fs(17), Color("ffb35a"), 4), Color(0.25, 0.08, 0.04, 0.8))
		if reports.is_empty():
			body.add_child(UIKit.label("Nenhum relatório ainda. Atque aldeias no mapa!", fs(17), UIKit.C.gold_pale))
			return
		for r: Dictionary in reports:
			var v: = UIKit.vbox(2)
			var kind: String = r.get("kind", "attack")
			var title: = "Ataque"
			var col: = Color.WHITE
			if kind == "defense":
				title = "Defesa — Onda %d" % int(r.get("wave", 0))
				col = Color("a6ff7a") if r.get("won", false) else Color("ff9a7a")
			else:
				title = "Ataque a %s" % r.get("name", "aldeia")
				col = Color("a6ff7a") if int(r.get("stars", 0)) > 0 else Color("ff9a7a")
			v.add_child(UIKit.label(title, fs(18), col))
			if r.has("text"):
				var t: = UIKit.label(r["text"], fs(15), Color.WHITE, 4)
				t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(t)
			elif r.has("stars") != null and r.has("stars"):
				var loot: Dictionary = r.get("loot", { })
				var parts: = PackedStringArray()
				for key: String in GameDB.RESOURCES:
					if loot.has(key):
						parts.append("%s %s" % [GameDB.format_num(float(loot[key])), GameDB.RES_NAME[key]])
				v.add_child(UIKit.label("%d estrela(s) • saque: %s" % [int(r["stars"]), ", ".join(parts) if not parts.is_empty() else "nenhum"], fs(15), UIKit.C.gold_pale, 4))
			card(v)
