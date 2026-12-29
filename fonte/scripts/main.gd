extends Node


const OpenSourceLicenses = preload("res://scripts/manus/open_source_licenses.gd")

var layer: CanvasLayer
var ui: Control
var fade: ColorRect
var current: Control
var state: = "title"
var hud: GameHUD
var village: VillageView
var world: WorldMapScreen
var battle: BattleView
var battle_node: Dictionary = { }
var guide_timer: = 0.0
var collecting: = 0
var attacking: = false

const GUIDE: = [
	"Toque nas BOLHAS para coletar, e numa ÁRVORE ou PEDRA para cortar e quebrar!",
	"Abra CONSTRUIR (ícone de martelo) e erga uma segunda Fazenda.",
	"Toque na Prefeitura e melhore-a para o Nível 2!",
	"Abra EXÉRCITO e treine 5 Lanceiros no Quartel.",
	"Abra o MAPA (ícone do mapa) e ataque um Acampamento Bárbaro!",
	"Ótimo! Ganhe troféus, construa o Templo e libere o Herói!",
]


func _ready() -> void:
	layer = CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.name = "UI"
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	get_viewport().size_changed.connect(_fit_root)
	_fit_root()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	show_title()
	Kingdom.changed.connect(_on_kingdom_changed)
	Kingdom.notify.connect(_hud_toast)


func _fit_root() -> void:
	_adapt_base()
	var vs: = get_viewport().get_visible_rect().size
	ui.position = Vector2.ZERO
	ui.size = vs
	if fade != null:
		fade.position = Vector2.ZERO



func _adapt_base() -> void:
	var fs: = DisplayServer.window_get_size()
	if fs.x <= 0 or fs.y <= 0:
		return
	var want_portrait: = fs.y > fs.x
	var target: = Vector2i(720, 1280) if want_portrait else Vector2i(1280, 720)
	var win: = get_window()
	if win.content_scale_size != target:
		win.content_scale_size = target


func _on_kingdom_changed() -> void:
	guide_timer += 1.0
	if guide_timer < 15.0:
		return
	guide_timer = 0.0
	_check_guide()


func _swap(new_control: Control, fade_time: float = 0.35) -> void:
	state = new_control.get_meta("state", state)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var old: = current
	current = new_control

	ui.add_child(new_control)
	ui.move_child(new_control, fade.get_index())
	var tw: = create_tween()
	tw.tween_property(fade, "color:a", 1.0, fade_time)
	await tw.finished
	if old != null and is_instance_valid(old):
		old.queue_free()
	var tw2: = create_tween()
	tw2.tween_property(fade, "color:a", 0.0, fade_time)
	await tw2.finished
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE




func show_title() -> void:
	Sfx.play_music("title")
	var t: = TitleScreen.new()
	t.set_meta("state", "title")
	t.play_pressed.connect(func(fresh: bool) -> void:
		if fresh:
			Kingdom.reset()
			collecting = 0
		open_village())
	t.licenses_pressed.connect(func() -> void: OpenSourceLicenses.open(self))
	_swap(t)




func open_village() -> void:
	Sfx.play_music("title")
	world = null
	battle = null
	var host: = Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	village = VillageView.new()
	host.add_child(village)
	village.setup(GameDB.MAP_SIZE)
	hud = GameHUD.new()
	host.add_child(hud)
	hud.attach_view(village)
	host.set_meta("state", "village")
	village.collected.connect(func(_g: Dictionary) -> void:
		collecting += 1)
	hud.go_map.connect(open_map)
	hud.collect_all.connect(func() -> void:
		var total: = Kingdom.collect_all()
		var s: = 0.0
		for key: String in total:
			s += float(total[key])
		if s >= 1.0:
			Sfx.play("coin")
			hud.toast("+" + hud._gain_text(total), "good")
			village.show_collect_pulse())
	hud.guide_skip.connect(func() -> void: _advance_guide(true))
	await _swap(host)
	await get_tree().create_timer(0.15).timeout
	if village != null and is_instance_valid(village):
		village.set_zoom_fit()
		village.center_camera()
	_refresh_guide()


func _hud_toast(text: String, kind: String) -> void:
	if kind == "info" and text.begins_with("Construção iniciada"):
		return
	if hud != null and is_instance_valid(hud) and hud.is_inside_tree():
		hud.toast(text, kind)


func _check_guide() -> void:
	var step: = Kingdom.tutorial_step()
	if step >= GUIDE.size():
		return
	match step:
		0:
			if collecting >= 3:
				_advance_guide(false)
		1:
			if Kingdom.count_of("farm") >= 2:
				_advance_guide(false)
		2:
			if Kingdom.townhall_level() >= 2:
				_advance_guide(false)
		3:
			if int(Kingdom.my_army().get("spearman", 0)) >= 11:
				_advance_guide(false)
		4:
			if int(Kingdom.data["attacks"]) > 0 and state == "village":
				_advance_guide(false)


func _advance_guide(skipped: bool) -> void:
	var step: = Kingdom.tutorial_step()
	if step >= GUIDE.size():
		return
	Kingdom.set_tutorial_step(step + 1)
	if not skipped and step > 0:
		Sfx.play("star")
		_hud_toast("Objetivo concluído!", "good")
	_refresh_guide()


func _refresh_guide() -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var step: = Kingdom.tutorial_step()
	if step >= GUIDE.size():
		hud.set_guide("")
		return
	hud.set_guide("Objetivo: " + GUIDE[step])




func open_map() -> void:
	Sfx.play("click")
	var w: = WorldMapScreen.new()
	w.set_meta("state", "map")
	w.back.connect(func() -> void: open_village())
	w.attack.connect(func(node: Dictionary) -> void: start_battle(node))
	await _swap(w)
	world = w
	village = null
	hud = null




func start_battle(node: Dictionary) -> void:
	if attacking:
		return
	attacking = true
	battle_node = node
	var village_data: = TargetGen.build_village(node)
	Sfx.play_music("boss" if node.get("kind", "") == "lord" and int(node.get("level", 1)) >= 6 else "battle")
	Sfx.play("horn")
	var b: = Battlefield.new()
	b.set_meta("state", "battle")
	b.begin(village_data, Kingdom.my_army(), Kingdom.temple_level() > 0 and bool(Kingdom.data["hero"].get("alive", true)), randi())
	b.finished.connect(_on_battle_finished)
	b.retreat_pressed.connect(func() -> void:
		_hud_confirm_battle())
	battle = b
	_swap(b, 0.4)
	world = null
	attacking = false


func _hud_confirm_battle() -> void:
	if battle == null or not is_instance_valid(battle) or battle.sim.finished:
		return
	var d: = UIKit.dim_background(0.55)
	battle.add_child(d)
	var p: = UIKit.wood_panel(16)
	d.add_child(p)
	var v: = UIKit.vbox(12)
	p.add_child(v)
	var l: = UIKit.label("Desistir da batalha?\nVocê perde troféus!", 20, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h: = UIKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var y: = UIKit.button("Desistir", "red", 20)
	y.pressed.connect(func() -> void:
		d.queue_free()
		if battle != null and is_instance_valid(battle):
			battle.sim.retreat())
	var n: = UIKit.button("Continuar", "green", 20)
	n.pressed.connect(func() -> void: d.queue_free())
	h.add_child(y)
	h.add_child(n)
	v.add_child(h)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH


func _on_battle_finished(result: Dictionary) -> void:
	var summary: = Kingdom.on_battle_end(result)
	var node: Dictionary = battle_node
	var report: = { "kind": "attack", "time": Kingdom.now(), "name": result.get("name", "Aldeia"), "stars": result["stars"],
		"loot": summary["loot"], "trophies": summary["trophies"], "node": node }
	Kingdom.add_battle_report(report)
	var stars: = int(result["stars"])
	if stars > 0:
		Sfx.play("victory")
	else:
		Sfx.play("defeat")
	_check_guide.call_deferred()
	var overlay: = ResultScreen.new()
	overlay.result = result
	overlay.summary = summary
	overlay.can_retry = Kingdom.army_total() > 0
	overlay.village.connect(func() -> void:
		Sfx.play("click")
		open_village())
	overlay.retry.connect(func() -> void:
		Sfx.play("click")
		start_battle(node))
	if battle != null and is_instance_valid(battle):
		battle.add_child(overlay)




class ResultScreen extends Control:
	signal village
	signal retry

	var result: Dictionary
	var summary: Dictionary
	var can_retry: = false

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var dim: = UIKit.dim_background(0.72)
		add_child(dim)
		var portrait: = size.y > size.x * 1.1
		var p: = UIKit.wood_panel(18)
		add_child(p)
		var v: = UIKit.vbox(8)
		p.add_child(v)
		var stars: = int(result.get("stars", 0))
		var title: = UIKit.title_label("VITÓRIA!" if stars > 0 else "DERROTA", 56 if not portrait else 46,
			Color("ffd23a") if stars > 0 else Color("ff7b6a"))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(title)
		var sub: = UIKit.label("%s (Nv %d) • %d%% destruído" % [result.get("name", "Aldeia"), int(result.get("level", 1)), int(float(result.get("destruction", 0.0)) * 100.0)],
			19, UIKit.C.cream)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
		var sh: = UIKit.hbox(18)
		sh.alignment = BoxContainer.ALIGNMENT_CENTER
		var star_nodes: Array = []
		for i in range(3):
			var s: = UIKit.star(70 if not portrait else 58, i < stars)
			star_nodes.append(s)
			sh.add_child(s)
		v.add_child(sh)
		var loot: Dictionary = summary.get("loot", { })
		var lh: = UIKit.hbox(10)
		lh.alignment = BoxContainer.ALIGNMENT_CENTER
		for key: String in GameDB.RESOURCES:
			if float(loot.get(key, 0)) <= 0.5:
				continue
			var it: = UIKit.hbox(2)
			it.add_child(UIKit.icon(GameDB.RES_ICON[key], 30))
			it.add_child(UIKit.label(GameDB.format_num(float(loot[key])), 20, Color.WHITE))
			lh.add_child(it)
		if lh.get_child_count() == 0:
			lh.add_child(UIKit.label("Sem saque", 18, UIKit.C.cream))
		v.add_child(lh)
		var tr: = int(summary.get("trophies", 0))
		var info: = UIKit.label("Troféus: %s%d   •   Abates: %d   •   Perdas: %d" % ["+" if tr >= 0 else "", tr, int(result.get("kills", 0)), int(result.get("lost", 0))],
			17, Color("a6ff7a") if tr >= 0 else Color("ff9a7a"))
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(info)
		if float(summary.get("hero_xp", 0.0)) > 0.0:
			var hx: = UIKit.label("Sir Aldric: +%d XP%s" % [int(summary["hero_xp"]), " — SUBIU DE NÍVEL!" if summary.get("level_up", false) else ""], 17, Color("d8a6ff"))
			hx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(hx)
		elif result.has("hero") and not result["hero"].get("alive", true):
			var hd: = UIKit.label("Seu Herói caiu em batalha! Reanime-o no Templo.", 17, Color("ff9a7a"))
			hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(hd)
		var btns: = UIKit.hbox(10)
		btns.alignment = BoxContainer.ALIGNMENT_CENTER
		var back: = UIKit.button("Voltar à Vila", "green", 22)
		back.custom_minimum_size = Vector2(220, 62)
		back.pressed.connect(func() -> void: village.emit())
		btns.add_child(back)
		if can_retry:
			var again: = UIKit.button("Atacar Novamente", "primary", 22)
			again.custom_minimum_size = Vector2(240, 62)
			again.pressed.connect(func() -> void: retry.emit())
			btns.add_child(again)
		v.add_child(btns)
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
		title.modulate.a = 0.0
		var tw: = create_tween()
		tw.tween_property(title, "modulate:a", 1.0, 0.3)
		for i in range(star_nodes.size()):
			var s: Control = star_nodes[i]
			if i < stars:
				var t2: = create_tween()
				t2.tween_interval(0.35 + 0.25 * i)
				t2.tween_callback(func() -> void:
					s.scale = Vector2(1.8, 1.8)
					Sfx.play("star"))
				t2.tween_property(s, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
