class_name BattleView
extends IsoView


signal finished(result: Dictionary)
signal retreat_pressed

const FX_TEX: = {
	"arrow": preload("res://assets/art/fx/arrow.png"),
	"rock": preload("res://assets/art/fx/rock.png"),
	"explosion": preload("res://assets/art/fx/explosion.png"),
	"dust": preload("res://assets/art/fx/dust.png"),
	"heal": preload("res://assets/art/fx/heal.png"),
}

var sim: BattleSim
var selected: = ""
var enemy_nodes: Array = []
var unit_nodes: Dictionary = { }
var dying: Array = []
var fx: Array = []
var proj: ProjectileDrawer
var hud: BattleHUD
var shake: = 0.0
var _finish_timer: = -1.0
var _intro: = 1.2
var _fade: ColorRect
var _base_offset: = Vector2.ZERO
var _next_uid: = 0


func _init() -> void:
	super()
	min_zoom = 0.32
	max_zoom = 1.8
	proj = ProjectileDrawer.new()
	proj.view = self
	world_root.add_child(proj)
	tile_tapped.connect(_on_tap)


func begin(village: Dictionary, army: Dictionary, hero_alive: bool, seed_value: int) -> void:
	sim = BattleSim.new()
	sim.setup(village, army, hero_alive, seed_value)
	for b: Dictionary in sim.buildings:
		var node: = BuildingNode.new()
		node.setup(b["kind"], int(b["size"]))
		node.show_hp = true
		var center: Vector2 = b["cell"]
		node.position = IsoProjection.project(center) + Vector2(0, float(b["size"]) * TILE_H * 0.5 * 0.92)
		world_root.add_child(node)
		enemy_nodes.append(node)
	center_camera()
	var ms: = float(GameDB.MAP_SIZE)
	var vp: = get_viewport_rect().size
	zoom = clampf(minf(vp.x / (ms * TILE_W * 1.06), vp.y / (ms * TILE_H * 1.8)), 0.45, 0.95)
	_update_camera()
	hud = BattleHUD.new()
	hud.view = self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var tw: = create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.5)
	hud.refresh()


func is_over() -> bool:
	return sim != null and sim.finished and _finish_timer == -2.0


func _process(delta: float) -> void:
	if sim == null:
		return
	var running: = not sim.finished
	if running:
		sim.step(delta)

	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 30.0)
		world_root.position += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
		if shake <= 0.0:
			_update_camera()
	_handle_events(sim.drain_events())
	_sync_units()
	_update_enemies()
	_update_fx(delta)
	proj.queue_redraw()
	if hud != null:
		hud.refresh()
	if sim.finished and _finish_timer < 0.0:
		_finish_timer = 1.4
		Sfx.play("star")
	if _finish_timer > 0.0:
		_finish_timer -= delta
		if _finish_timer <= 0.0:
			_finish_timer = -2.0
			var tw: = create_tween()
			tw.tween_property(_fade, "color:a", 1.0, 0.35)
			finished.emit(sim.result())


func _on_tap(cell: Vector2i, world: Vector2) -> void:
	if sim == null or sim.finished:
		return
	if sim.cell_owner(cell) >= 0:
		_spawn_fx("block", IsoProjection.project(Vector2(cell) + Vector2(0.5, 0.5)))
		Sfx.play("error")
		return
	if selected == "hero":
		if sim.hero_pool > 0 and sim.deploy_hero(world):
			selected = ""
			Sfx.play("horn")
			hud.refresh()
		return
	if selected != "" and sim.deploy(selected, world):
		Sfx.play("deploy", 0.1, -4.0)
		_spawn_fx("dust", world)
		if sim.available(selected) <= 0:
			selected = ""
		hud.refresh()


func select_type(type: String) -> void:
	selected = "" if selected == type else type
	hud.refresh()


func use_ability() -> void:
	if sim != null and sim.use_ability():
		Sfx.play("power")
		_spawn_fx("ability", sim.hero_state["pos"])
		shake = 7.0
		hud.refresh()




func _sync_units() -> void:
	var live: = { }
	for u: Dictionary in sim.units:
		if not u["alive"]:
			continue
		if not u.has("uid"):
			_next_uid += 1
			u["uid"] = _next_uid
		var key: int = int(u["uid"])
		live[key] = true
		var node: UnitNode = unit_nodes.get(key)
		if node == null:
			node = UnitNode.new()
			node.unit = u
			world_root.add_child(node)
			unit_nodes[key] = node
			node.spawn_pop()
		node.follow()
	for key: int in unit_nodes.keys():
		if not live.has(key):
			var node: UnitNode = unit_nodes[key]
			unit_nodes.erase(key)
			node.die()
			dying.append(node)


func _update_enemies() -> void:
	for i in range(sim.buildings.size()):
		var b: Dictionary = sim.buildings[i]
		if i >= enemy_nodes.size():
			break
		var node: BuildingNode = enemy_nodes[i]
		if not b["alive"]:
			if node.visible:
				node.visible = false
			continue
		node.hp_ratio = float(b["hp"]) / maxf(1.0, float(b["max_hp"]))
		node.damaged = node.hp_ratio < 0.7
		node.queue_redraw()




func _handle_events(events: Array) -> void:
	for e: Dictionary in events:
		match e.get("type", ""):
			"deploy":
				_spawn_fx("dust", e["pos"])
			"unit_died":
				_spawn_fx("dust", e["pos"])
				Sfx.play("death")
			"destroy":
				var p: = IsoProjection.project(e["pos"]) + Vector2(0, -20)
				_spawn_fx("destroy", e["pos"])
				shake = maxf(shake, 5.0)
				Sfx.play("collapse")
				var _p: = p
			"boom":
				_spawn_fx("boom", e["pos"])
				shake = maxf(shake, 3.5)
				Sfx.play("cannon", 0.1, -3.0)
			"heal":
				_spawn_fx("heal", e["pos"])
				Sfx.play("heal", 0.1, -6.0)
			"melee":
				_spawn_fx("spark", e["pos"])
				Sfx.play("melee", 0.1, -8.0)
			"shoot":
				Sfx.play("arrow", 0.1, -10.0)
			"tower_shot":
				Sfx.play("cannon" if e.get("proj", "") == "rock" else "arrow", 0.1, -8.0)
			"ability":
				Sfx.play("magic")
			"hero_down":
				_spawn_fx("boom", e["pos"])
				shake = 8.0
				Sfx.play("defeat")


func _spawn_fx(kind: String, pos: Vector2) -> void:
	var p: = IsoProjection.project(pos) + Vector2(0, -14)
	match kind:
		"dust":
			fx.append({ "tex": "dust", "pos": p, "t": 0.0, "life": 0.5, "size": 34.0, "grow": 30.0 })
		"boom", "destroy":
			fx.append({ "tex": "explosion", "pos": p, "t": 0.0, "life": 0.7, "size": 70.0 if kind == "boom" else 120.0, "grow": 40.0 })
			fx.append({ "tex": "dust", "pos": p, "t": 0.0, "life": 0.8, "size": 50.0, "grow": 60.0 })
		"heal":
			fx.append({ "tex": "heal", "pos": p, "t": 0.0, "life": 0.7, "size": 30.0, "grow": 0.0, "rise": 26.0 })
		"spark":
			fx.append({ "kind": "spark", "pos": p + Vector2(0, 8), "t": 0.0, "life": 0.18, "size": 10.0, "grow": 0.0 })
		"block":
			fx.append({ "kind": "spark", "pos": p, "t": 0.0, "life": 0.4, "size": 14.0, "grow": 0.0, "red": true })
		"ability":
			fx.append({ "kind": "ring", "pos": p, "t": 0.0, "life": 0.9, "size": 20.0, "grow": 220.0 })
			fx.append({ "kind": "ring", "pos": p, "t": 0.15, "life": 0.9, "size": 20.0, "grow": 160.0, "gold": true })
			fx.append({ "tex": "explosion", "pos": p, "t": 0.0, "life": 0.6, "size": 90.0, "grow": 60.0 })


func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= float(f["life"]):
			fx.remove_at(i)
	for i in range(dying.size() - 1, -1, -1):
		var n: UnitNode = dying[i]
		n.die_t += delta
		n.modulate.a = clampf(1.0 - n.die_t * 2.5, 0.0, 1.0)
		n.scale = Vector2(0.8, 0.35).lerp(Vector2.ONE, clampf(n.die_t * 3.0, 0.0, 1.0))
		if n.die_t > 0.45:
			n.queue_free()
			dying.remove_at(i)
	proj.queue_redraw()




class UnitNode extends Node2D:
	var unit: Dictionary
	var sprite: Sprite2D
	var die_t: = -1.0
	var t: = 0.0
	var pop: = 0.0

	func _ready() -> void:
		var type: String = unit["type"]
		sprite = Sprite2D.new()
		sprite.texture = GameDB.TROOP_ICON[type]
		var h: = 64.0
		if type == "hero":
			h = 88.0
		elif type == "catapult":
			h = 68.0
		elif type == "knight":
			h = 76.0
		sprite.scale = Vector2.ONE * (h / float(sprite.texture.get_height()))
		sprite.position = Vector2(0, - h * 0.5)
		add_child(sprite)
		z_index = 0

	func spawn_pop() -> void:
		pop = 0.0
		scale = Vector2(0.4, 0.4)

	func follow() -> void:
		position = IsoProjection.project(unit["pos"]) + Vector2(0, 6)

	func _process(delta: float) -> void:
		t += delta
		if die_t >= 0.0:
			return
		follow()
		if pop < 1.0:
			pop = minf(1.0, pop + delta * 5.0)
			var s: = 1.0 - pow(1.0 - pop, 3.0)
			scale = Vector2.ONE * (0.4 + 0.75 * s)
		if sprite != null:
			sprite.flip_h = float(unit.get("facing", 1.0)) < 0.0
			var bob: = absf(sin(t * 11.0)) * 4.0 if bool(unit.get("moving", false)) else sin(t * 2.0) * 1.2
			sprite.position.y = - sprite.texture.get_height() * sprite.scale.y * 0.5 - bob
		queue_redraw()

	func die() -> void:
		die_t = 0.0

	func _draw() -> void:
		draw_set_transform(Vector2(0, 0), 0.0, Vector2(1, 0.5))
		draw_circle(Vector2(0, 4), 18.0, Color(0.05, 0.02, 0.0, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ratio: = float(unit["hp"]) / maxf(1.0, float(unit["max_hp"]))
		if ratio < 0.999 and die_t < 0.0:
			var w: = 36.0 if not unit.get("is_hero", false) else 56.0
			var top: = -96.0 if unit.get("is_hero", false) else -76.0
			var p: = Vector2(- w * 0.5, top)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(w + 4, 9)), Color(0.08, 0.03, 0.01, 0.9))
			draw_rect(Rect2(p, Vector2(w, 5)), Color("3b120c"))
			var col: = Color("62e043") if ratio > 0.5 else(Color("ffc83d") if ratio > 0.25 else Color("e5342c"))
			draw_rect(Rect2(p, Vector2(w * ratio, 5)), col)
		if unit.get("is_hero", false):
			draw_arc(Vector2(0, 2), 26.0, 0, TAU, 28, Color(1, 0.82, 0.2, 0.9), 4.0, true)
			draw_string_outline(UIKit.black(), Vector2(-40, -104), "Sir Aldric", HORIZONTAL_ALIGNMENT_CENTER, 80, 15, 5, Color(0.15, 0.05, 0.02))
			draw_string(UIKit.black(), Vector2(-40, -104), "Sir Aldric", HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color("ffe9a8"))


class ProjectileDrawer extends Node2D:
	var view: BattleView

	func _draw() -> void:
		if view == null or view.sim == null:
			return
		for p: Dictionary in view.sim.projectiles:
			var pos: = IsoProjection.project(p["pos"]) + Vector2(0, -18)
			var ang: = float(p.get("angle", 0.0))
			var tex: Texture2D = FX_TEX["rock"] if p.get("sprite", "arrow") == "rock" else FX_TEX["arrow"]
			var s: = 0.17 if p.get("sprite", "arrow") == "rock" else 0.12
			draw_set_transform(pos, ang, Vector2(s, s))
			draw_texture(tex, - tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for f: Dictionary in view.fx:
			var k: = float(f["t"]) / float(f["life"])
			if f.has("tex"):
				var tex2: Texture2D = FX_TEX[f["tex"]]
				var sz: = float(f["size"]) + float(f["grow"]) * k
				var sc: = sz / 220.0
				var rise: = float(f.get("rise", 0.0)) * k
				draw_set_transform(f["pos"] + Vector2(0, - rise), 0.0, Vector2(sc, sc))
				var a: = 1.0 - k
				draw_texture(tex2, - tex2.get_size() * 0.5, Color(1, 1, 1, a))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif f.get("kind", "") == "spark":
				var r: = float(f["size"]) * (1.0 - k)
				var col: = Color(1, 0.3, 0.2, 1.0 - k) if f.get("red", false) else Color(1, 0.95, 0.6, 1.0 - k)
				draw_line(f["pos"] - Vector2(r, r), f["pos"] + Vector2(r, r), col, 3.0)
				draw_line(f["pos"] - Vector2(r, - r), f["pos"] + Vector2(r, - r), col, 3.0)
			elif f.get("kind", "") == "ring":
				var rr: = float(f["size"]) + float(f["grow"]) * k
				var c: = Color("ffc83d") if f.get("gold", false) else Color("a45cf0")
				c.a = 1.0 - k
				draw_set_transform(f["pos"], 0.0, Vector2(1, 0.5))
				draw_arc(Vector2.ZERO, rr, 0, TAU, 64, c, 10.0, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class BattleHUD extends Control:
	var view: BattleView
	var top: PanelContainer
	var top_label: Label
	var stars_box: HBoxContainer
	var pct_label: Label
	var time_label: Label
	var cards: Dictionary = { }
	var card_counts: Dictionary = { }
	var hero_btn: Button
	var hero_count: Label
	var ability_btn: Button
	var hint: Label
	var retreat: Button
	var _t: = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(_layout)
		_build()
		_layout()

	func _layout() -> void:
		if top == null:
			return
		var portrait: = size.y > size.x * 1.1
		for c: Control in [top, retreat, bar, ability_btn, hint]:
			c.reset_size()
		top.position = Vector2((size.x - top.size.x) * 0.5, 10 + UIKit.safe(self, "top"))
		retreat.position = Vector2(10 + UIKit.safe(self, "left"), 10 + UIKit.safe(self, "top"))
		if portrait:
			retreat.position.y = top.position.y + top.size.y + 8
		bar.position = Vector2((size.x - bar.size.x) * 0.5, size.y - bar.size.y - 12 - UIKit.safe(self, "bottom"))
		hint.size.x = size.x
		hint.position = Vector2(0, bar.position.y - 40)
		ability_btn.position = Vector2(size.x - ability_btn.size.x - 16 - UIKit.safe(self, "right"), bar.position.y - ability_btn.size.y - 16)

	var bar: PanelContainer

	func _build() -> void:
		var portrait: = get_viewport_rect().size.y > get_viewport_rect().size.x * 1.1
		top = UIKit.wood_panel(10)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v: = UIKit.vbox(2)
		var h: = UIKit.hbox(10)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		top_label = UIKit.label("", 22, UIKit.C.gold_pale)
		h.add_child(top_label)
		time_label = UIKit.label("3:00", 22, UIKit.C.cream)
		h.add_child(time_label)
		v.add_child(h)
		stars_box = UIKit.hbox(6)
		stars_box.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in range(3):
			stars_box.add_child(UIKit.star(32, false))
		pct_label = UIKit.label("0%", 20, UIKit.C.cream)
		stars_box.add_child(pct_label)
		v.add_child(stars_box)
		top.add_child(v)
		add_child(top)
		retreat = UIKit.button("Desistir", "red", 18)
		retreat.custom_minimum_size = Vector2(110, 44)
		retreat.pressed.connect(func() -> void:
			Sfx.play("click")
			view.retreat_pressed.emit())
		add_child(retreat)
		bar = UIKit.wood_panel(8)
		add_child(bar)
		var row: = UIKit.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		bar.add_child(row)
		var army: Dictionary = Kingdom.my_army()
		var card_size: = 64 if portrait else 80
		for type: String in GameDB.TROOP_ORDER:
			if int(army.get(type, 0)) <= 0:
				continue
			var card: = _make_card(GameDB.T[type]["name"], GameDB.TROOP_ICON[type], card_size)
			var tp: = type
			card.pressed.connect(func() -> void:
				Sfx.play("click")
				view.select_type(tp))
			row.add_child(card)
			cards[type] = card
			var cnt: = UIKit.label("0", 22, Color.WHITE, 7, UIKit.black())
			cnt.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			cnt.position = Vector2(4, 0)
			card.add_child(cnt)
			card_counts[type] = cnt
		if Kingdom.temple_level() > 0 and bool(Kingdom.data["hero"].get("alive", true)):
			hero_btn = _make_card("Herói", GameDB.TROOP_ICON["hero"], card_size, Color("a45cf0"))
			hero_btn.pressed.connect(func() -> void:
				Sfx.play("click")
				view.select_type("hero"))
			row.add_child(hero_btn)
			hero_count = UIKit.label("1", 22, Color.WHITE, 7, UIKit.black())
			hero_count.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			hero_count.position = Vector2(4, 0)
			hero_btn.add_child(hero_count)
		ability_btn = UIKit.button("", "gold", 16)
		ability_btn.icon = preload("res://assets/art/units/hero.png")
		ability_btn.custom_minimum_size = Vector2(120, 58)
		ability_btn.tooltip_text = GameDB.HERO["ability"]
		ability_btn.visible = false
		ability_btn.pressed.connect(func() -> void: view.use_ability())
		add_child(ability_btn)
		hint = UIKit.label("Toque numa tropa e depois no campo para enviá-la!", 20, Color.WHITE, 8, UIKit.black())
		add_child(hint)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)


	func _make_card(title: String, tex: Texture2D, sz: int, accent: Color = UIKit.C.gold) -> Button:
		var card: = Button.new()
		card.custom_minimum_size = Vector2(sz, sz)
		card.focus_mode = Control.FOCUS_NONE
		card.tooltip_text = title
		var base: = StyleBoxFlat.new()
		base.bg_color = Color(0.28, 0.14, 0.06, 0.95)
		base.border_color = accent
		base.set_border_width_all(3)
		base.set_corner_radius_all(12)
		var sel: = base.duplicate() as StyleBoxFlat
		sel.bg_color = Color("4a7a22")
		sel.border_color = Color("d8ff7a")
		sel.set_border_width_all(5)
		card.add_theme_stylebox_override("normal", base)
		card.add_theme_stylebox_override("hover", sel)
		card.add_theme_stylebox_override("pressed", sel)
		var icon: = UIKit.icon(tex, int(sz * 0.8))
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4
		card.add_child(icon)
		return card

	func refresh() -> void:
		_t += get_process_delta_time()
		if view == null or view.sim == null or top_label == null:
			return
		var sim: = view.sim
		top_label.text = "%s  Nv %d" % [TargetGen.target_name(sim.village.get("node", { })), int(sim.village.get("level", 1))]
		time_label.text = GameDB.format_time(sim.time_left)
		pct_label.text = "%d%%" % int(sim.destruction * 100.0)
		var st: = sim.stars()
		for i in range(3):
			(stars_box.get_child(i) as UIKit.StarShape).filled = i < st
			(stars_box.get_child(i) as UIKit.StarShape).queue_redraw()
		for type: String in cards:
			var n: = sim.available(type)
			(card_counts[type] as Label).text = str(n)
			var card: Button = cards[type]
			var sb: = card.get_theme_stylebox("normal") as StyleBoxFlat
			sb.bg_color = Color(0.28, 0.14, 0.06, 0.95) if view.selected != type else Color("4a7a22")
			sb.border_color = UIKit.C.gold if view.selected != type else Color("d8ff7a")
			card.modulate = Color.WHITE if n > 0 else Color(0.6, 0.6, 0.6, 0.7)
		if hero_btn != null:
			if sim.hero_pool > 0:
				hero_count.text = "1"
			elif sim.hero_deployed() and bool(sim.hero_state.get("alive", false)):
				hero_count.text = "!"
			else:
				hero_count.text = "0"
			hero_btn.modulate = Color.WHITE if sim.hero_pool > 0 else Color(0.65, 0.6, 0.7)
			var hsb: = hero_btn.get_theme_stylebox("normal") as StyleBoxFlat
			hsb.bg_color = Color("4a2a7a") if view.selected != "hero" else Color("4a7a22")
		var show_ab: = sim.hero_deployed() and bool(sim.hero_state.get("alive", false)) and not sim.finished
		ability_btn.visible = show_ab
		if show_ab:
			var ready: = sim.ability_ready()
			ability_btn.text = GameDB.HERO["ability"] if ready else "%ds" % int(ceil(sim.hero_cd))
			ability_btn.disabled = not ready
			ability_btn.modulate = Color.WHITE if ready else Color(0.8, 0.8, 0.85)
			ability_btn.scale = Vector2.ONE * (1.0 + 0.06 * sin(_t * 8.0)) if ready else Vector2.ONE
		if hint.visible:
			hint.text = ("Toque no campo para enviar o HERÓI!" if view.selected == "hero"
				else("Toque numa tropa e depois no campo para enviá-la!" if view.selected == "" else "Toque no campo para enviar %s" % GameDB.T[view.selected]["name"]))
		if sim.stats["deployed"] > 0 and not sim.finished:
			hint.modulate.a = maxf(0.0, hint.modulate.a - get_process_delta_time() * 0.5)
