class_name TitleScreen
extends Control


signal play_pressed(new_game: bool)
signal licenses_pressed

const BG: Texture2D = preload("res://assets/art/share/title_bg.jpg")

var menu: VBoxContainer
var logo: Label
var subtitle: Label
var sound_btn: Button
var bg: TextureRect
var shade: ColorRect
var _t: = 0.0
var howto: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = ColorRect.new()
	shade.color = Color(0.05, 0.025, 0.01, 1.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	bg = TextureRect.new()
	bg.texture = BG
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	bg.modulate.a = 0.0
	var tween0: = create_tween()
	tween0.tween_property(bg, "modulate:a", 1.0, 0.6)
	menu = UIKit.vbox(12)
	menu.alignment = BoxContainer.ALIGNMENT_END
	add_child(menu)
	var cont: = UIKit.button("Iniciar Jornada", "primary", 30)
	cont.custom_minimum_size = Vector2(360, 72)
	cont.pressed.connect(func() -> void:
		Sfx.play("confirm")
		play_pressed.emit(false))
	menu.add_child(cont)
	var row: = UIKit.hbox(10)
	var ng: = UIKit.button("Novo Reino", "wood", 20)
	ng.custom_minimum_size = Vector2(175, 58)
	ng.pressed.connect(_ask_new)
	row.add_child(ng)
	var how: = UIKit.button("Como Jogar", "blue", 20)
	how.custom_minimum_size = Vector2(175, 58)
	how.pressed.connect(_show_howto)
	row.add_child(how)
	menu.add_child(row)
	var lic: = UIKit.button("Licenças de código aberto", "wood", 14)
	lic.custom_minimum_size = Vector2(360, 40)
	lic.pressed.connect(func() -> void: licenses_pressed.emit())
	menu.add_child(lic)
	sound_btn = _circle_button("Som" if not Sfx.muted else "Off", 64)
	sound_btn.tooltip_text = "Som"
	sound_btn.pressed.connect(func() -> void:
		Sfx.toggle_mute()
		sound_btn.text = "Som" if not Sfx.muted else "Off")
	add_child(sound_btn)
	relayout()
	resized.connect(relayout)


func _circle_button(text: String, sz: int) -> Button:
	var b: = UIKit.button(text, "wood", 17)
	b.custom_minimum_size = Vector2(sz, sz)
	return b


func relayout() -> void:
	var portrait: = size.y > size.x * 1.1
	await get_tree().process_frame
	if bg == null or not is_instance_valid(bg):
		return
	var m: = 26.0
	menu.reset_size()
	var ms: = menu.get_combined_minimum_size()
	var aspect: = float(BG.get_width()) / float(maxi(1, BG.get_height()))
	if portrait:

		var art_h: = size.x / aspect
		if art_h > size.y * 0.62:
			art_h = size.y * 0.62
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.position = Vector2.ZERO
		bg.size = Vector2(size.x, art_h)
		menu.scale = Vector2.ONE * clampf((size.x - 2 * m) / ms.x, 0.5, 1.0)
		menu.position = Vector2((size.x - ms.x * menu.scale.x) * 0.5, art_h + (size.y - art_h - ms.y * menu.scale.y) * 0.5)
		menu.size = ms
	else:
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.position = Vector2.ZERO
		bg.size = size
		menu.scale = Vector2.ONE
		menu.position = Vector2(m + UIKit.safe(self, "left"), size.y - ms.y - 30 - UIKit.safe(self, "bottom"))
		menu.size = ms
	sound_btn.position = Vector2(m + UIKit.safe(self, "left"), m + UIKit.safe(self, "top"))


func _process(delta: float) -> void:
	_t += delta
	if bg != null and is_instance_valid(bg):
		bg.scale = Vector2.ONE * (1.0 + 0.012 * sin(_t * 0.8))
		bg.pivot_offset = bg.size * 0.5


func _ask_new() -> void:
	var d: = UIKit.dim_background(0.6)
	add_child(d)
	var p: = UIKit.wood_panel(16)
	d.add_child(p)
	var v: = UIKit.vbox(12)
	p.add_child(v)
	var l: = UIKit.label("Começar um novo reino?\nO progresso atual será apagado.", 20, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h: = UIKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var y: = UIKit.button("Novo Reino", "red", 20)
	y.pressed.connect(func() -> void:
		Sfx.play("confirm")
		d.queue_free()
		play_pressed.emit(true))
	var n: = UIKit.button("Cancelar", "wood", 20)
	n.pressed.connect(func() -> void:
		Sfx.play("cancel")
		d.queue_free())
	h.add_child(y)
	h.add_child(n)
	v.add_child(h)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH


func _show_howto() -> void:
	Sfx.play("click")
	if howto != null and is_instance_valid(howto):
		howto.queue_free()
	howto = UIKit.dim_background(0.7)
	add_child(howto)
	var p: = UIKit.wood_panel(18)
	howto.add_child(p)
	var v: = UIKit.vbox(10)
	p.add_child(v)
	v.add_child(UIKit.title_label("Como Jogar", 40))
	var text: = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(minf(520.0, size.x - 80.0), 0)
	text.add_theme_font_override("normal_font", UIKit.bold())
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_font_size_override("bold_font_size", 19)
	text.text = ("[color=#ffd45c]1.[/color] Colete [b]Madeira, Pedra, Alimento e Ouro[/b] tocando nas bolhas sobre os prédios.\n"
		+ "[color=#ffd45c]2.[/color] Use o botão [b]Construir[/b] para erguer prédios e evoluir seu reino.\n"
		+ "[color=#ffd45c]3.[/color] Treine tropas no [b]Quartel[/b] e construa o [b]Templo[/b] para liberar seu Herói.\n"
		+ "[color=#ffd45c]4.[/color] Abra o [b]Mapa[/b] e ataque acampamentos bárbaros e lordes inimigos.\n"
		+ "[color=#ffd45c]5.[/color] Envie tropas tocando no campo, use a [b]Fúria Real[/b] do herói e destrua a Prefeitura para ganhar 2 estrelas!\n"
		+ "[color=#ffd45c]6.[/color] Cuidado: a horda bárbara ataca seu reino a cada 15 minutos. Reforce torres e muralhas!\n\n"
		+ "[color=#c8ff8a]Dica: gire o celular para ver mais do reino. Use dois dedos para dar zoom.[/color]")
	v.add_child(text)
	var ok: = UIKit.button("Entendi!", "green", 22)
	ok.custom_minimum_size = Vector2(0, 58)
	ok.pressed.connect(func() -> void:
		howto.queue_free()
		howto = null)
	v.add_child(ok)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
