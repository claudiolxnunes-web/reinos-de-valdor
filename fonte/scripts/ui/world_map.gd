class_name WorldMapScreen
extends Control



signal back
signal attack(node: Dictionary)

const TILE: = 56.0
const GRASS: Texture2D = preload("res://assets/art/terrain/world_grass.png")
const WATER: Texture2D = preload("res://assets/art/terrain/world_water.png")
const NODE_TEX: = {
	"barbarian": preload("res://assets/art/world/barbarian_camp.png"),
	"lord": preload("res://assets/art/world/npc_village.png"),
	"oasis": preload("res://assets/art/world/oasis.png"),
	"home": preload("res://assets/art/build/townhall.png"),
}

var map: Node2D
var ground_tex: Texture2D
var nodes_draw: NodesDraw
var cam: = Vector2.ZERO
var zoom: = 0.5
var nodes: Array = []
var selected: Dictionary = { }
var info: PanelContainer
var title: Label
var back_btn: Button
var hint: Label
var _dragging: = false
var _press: = Vector2.ZERO
var _last: = Vector2.ZERO
var _moved: = 0.0
var _touches: Dictionary = { }
var _pinch: = 0.0
var _pinch_c: = Vector2.ZERO
var _t: = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sea_bg: = ColorRect.new()
	sea_bg.name = "SeaBg"
	sea_bg.color = Color("164a78")
	sea_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sea_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sea_bg)
	_build_ground()
	map = Node2D.new()
	add_child(map)
	var bg: = Sprite2D.new()
	bg.texture = ground_tex
	bg.centered = false
	bg.position = - Vector2(ground_tex.get_size()) * 0.5 + Vector2(TILE, TILE) * 0.5
	map.add_child(bg)
	nodes_draw = NodesDraw.new()
	nodes_draw.screen = self
	map.add_child(nodes_draw)
	resized.connect(func() -> void:
		_update_map()
		_layout_info()
		hint.position = Vector2(0, size.y - 26 - UIKit.safe(self, "bottom")))
	_collect_nodes()
	cam = Vector2.ZERO
	zoom = 0.7
	_update_map()

	title = UIKit.title_label("Mapa de Valdor", 40, UIKit.C.gold)
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.position.y = 8 + UIKit.safe(self, "top")
	back_btn = UIKit.button("←  Vila", "green", 20)
	back_btn.custom_minimum_size = Vector2(110, 50)
	back_btn.pressed.connect(func() -> void: back.emit())
	add_child(back_btn)
	back_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back_btn.position = Vector2(10 + UIKit.safe(self, "left"), 10 + UIKit.safe(self, "top"))
	hint = UIKit.label("Arraste para explorar • Toque numa aldeia para atacar", 18, Color.WHITE, 7, UIKit.black())
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position.y = -16 - UIKit.safe(self, "bottom")
	add_child(hint)


func _collect_nodes() -> void:
	var r: = TargetGen.WORLD_RADIUS
	for y in range(- r, r + 1):
		for x in range(- r, r + 1):
			var n: = TargetGen.node_at(Vector2i(x, y))
			if not n.is_empty():
				nodes.append(n)


func _build_ground() -> void:
	var r: = TargetGen.WORLD_RADIUS
	var dim: = 2 * r + 1
	var t: = int(TILE)
	var img: = Image.create(dim * t, dim * t, false, Image.FORMAT_RGBA8)
	var water: = WATER.get_image()
	water.resize(t, t, Image.INTERPOLATE_BILINEAR)
	water.convert(Image.FORMAT_RGBA8)
	var grass: = GRASS.get_image()
	grass.convert(Image.FORMAT_RGBA8)
	var gsize: = grass.get_width()
	var rng: = RandomNumberGenerator.new()
	rng.seed = TargetGen.world_seed()
	var shore: = water.duplicate() as Image
	shore.blend_rect(grass, Rect2i(0, 0, t, t), Vector2i.ZERO)
	for y in range(dim):
		for x in range(dim):
			var cx: = x - r
			var cy: = y - r
			var cheb: = maxi(absi(cx), absi(cy))
			var pos: = Vector2i(x * t, y * t)
			if cheb > r:
				img.blit_rect(water, Rect2i(0, 0, t, t), pos)
				continue
			var edge: = cheb >= r - 1 and (cheb == r or rng.randf() < 0.55)
			if cheb == r - 2 and rng.randf() < 0.12:
				edge = true
			if edge:
				img.blit_rect(shore, Rect2i(0, 0, t, t), pos)
				continue
			var sx: = rng.randi_range(0, gsize - t)
			var sy: = rng.randi_range(0, gsize - t)
			img.blit_rect(grass, Rect2i(sx, sy, t, t), pos)
	var tex: = ImageTexture.create_from_image(img)
	ground_tex = tex


func home_pos() -> Vector2:
	return Vector2.ZERO


func _update_map() -> void:
	if map == null:
		return
	map.scale = Vector2(zoom, zoom)
	map.position = size * 0.5 - cam * zoom


func _clamp_cam() -> void:
	var r: = TargetGen.WORLD_RADIUS + 1
	cam.x = clampf(cam.x, - r, r)
	cam.y = clampf(cam.y, - r, r)


func _to_cell(p: Vector2) -> Vector2i:
	var w: = (p - size * 0.5) / zoom + cam
	return Vector2i(roundi(w.x), roundi(w.y))


func _node_at(cell: Vector2i) -> Dictionary:
	var best: = { }
	var best_d: = 1.0
	for n: Dictionary in nodes:
		var c: Vector2i = n["cell"]
		var d: = Vector2(c).distance_to(Vector2(cell))
		if d <= best_d:
			best_d = d
			best = n
	return best


func select(n: Dictionary) -> void:
	selected = n
	_show_info(n)
	_nodes_redraw()


func _nodes_redraw() -> void:
	if nodes_draw != null:
		nodes_draw.queue_redraw()


func _unhandled_key_input(_e: InputEvent) -> void:
	pass


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not (event.device == -1):
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(zoom * 1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(zoom / 1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin(mb.position)
			else:
				_end(mb.position)
			accept_event()
	elif event is InputEventMouseMotion and not (event.device == -1):
		var mm: = event as InputEventMouseMotion
		if _dragging:
			_drag(mm.position)
		accept_event()
	elif event is InputEventScreenTouch:
		var st: = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_begin(st.position)
			elif _touches.size() == 2:
				_dragging = false
				var pts: = _touches.values()
				_pinch = (pts[0] as Vector2).distance_to(pts[1])
				_pinch_c = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		else:
			_touches.erase(st.index)
			if _touches.is_empty():
				_end(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd: = event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts2: = _touches.values()
			var dist: = (pts2[0] as Vector2).distance_to(pts2[1])
			var c: = ((pts2[0] as Vector2) + (pts2[1] as Vector2)) * 0.5
			if _pinch > 1.0:
				zoom_at(zoom * dist / _pinch, c)
			cam -= (c - _pinch_c) / zoom
			_clamp_cam()
			_update_map()
			_pinch = dist
			_pinch_c = c
		elif _dragging:
			_drag(sd.position)
		accept_event()


func _begin(p: Vector2) -> void:
	_dragging = true
	_moved = 0.0
	_press = p
	_last = p


func _drag(p: Vector2) -> void:
	var d: = p - _last
	_moved += d.length()
	_last = p
	if _moved > 10.0:
		cam -= d / zoom
		_clamp_cam()
		_update_map()
		_nodes_redraw()


func _end(p: Vector2) -> void:
	var dragged: = _dragging and _moved > 10.0
	_dragging = false
	if dragged:
		return
	var n: = _node_at(_to_cell(p))
	if n.is_empty():
		_hide_info()
		_nodes_redraw()
	else:
		Sfx.play("click")
		select(n)


func zoom_at(nz: float, anchor: Vector2) -> void:
	var before: = (anchor - size * 0.5) / zoom + cam
	zoom = clampf(nz, 0.2, 1.4)
	cam = before - (anchor - size * 0.5) / zoom
	_clamp_cam()
	_update_map()
	_nodes_redraw()
	_update_hint()


func _update_hint() -> void:
	if hint != null:
		hint.visible = zoom > 0.28


func center_home() -> void:
	cam = Vector2.ZERO
	zoom = 0.7 if size.x > size.y else 0.55
	_update_map()


func _process(delta: float) -> void:
	_t += delta
	_nodes_redraw()




func _show_info(n: Dictionary) -> void:
	_hide_info()
	var kind: String = n["kind"]
	if kind == "home":
		return
	info = UIKit.wood_panel(12)
	add_child(info)
	var v: = UIKit.vbox(6)
	info.add_child(v)
	var h: = UIKit.hbox(10)
	var tex: Texture2D = NODE_TEX[kind]
	h.add_child(UIKit.icon(tex, 76))
	var vt: = UIKit.vbox(0)
	vt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vt.add_child(UIKit.label(TargetGen.target_name(n), 22, UIKit.C.gold_pale))
	vt.add_child(UIKit.label("Nível %d" % int(n.get("level", 1)), 19, Color.WHITE))
	var close: = UIKit.button("X", "red", 16)
	close.custom_minimum_size = Vector2(40, 40)
	close.pressed.connect(func() -> void:
		_hide_info()
		_nodes_redraw())
	h.add_child(close)
	h.add_child(vt)
	v.add_child(h)
	var loot: = TargetGen.loot_preview(n)
	var lh: = UIKit.hbox(8)
	lh.alignment = BoxContainer.ALIGNMENT_CENTER
	for key: String in GameDB.RESOURCES:
		if int(loot.get(key, 0)) <= 0:
			continue
		var it: = UIKit.hbox(2)
		it.add_child(UIKit.icon(GameDB.RES_ICON[key], 28))
		it.add_child(UIKit.label(GameDB.format_num(float(loot[key])), 18, Color.WHITE))
		lh.add_child(it)
	v.add_child(lh)
	var troph: = int(GameDB.TARGET_KIND[kind]["trophies"] * int(n.get("level", 1)))
	var threat: = _threat(n)
	var th: = UIKit.hbox(8)
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_child(UIKit.icon(preload("res://assets/art/icons/trophy.png"), 24))
	th.add_child(UIKit.label("Troféus: +%d   •   Ameaça: %s" % [troph, threat[0]], 17, threat[1]))
	v.add_child(th)

	var sim: = RtsSimulation.auto_resolve(TargetGen.build_village(n), Kingdom.my_army(), bool(Kingdom.data["hero"].get("alive", true)), 7)
	var pct: = int(round(float(sim["destruction"]) * 100.0))
	var verdict: = "Vitória provável" if pct >= 60 or bool(sim["townhall"]) else("Ataque arriscado" if pct >= 25 else "Muito perigoso")
	var vcol: = Color("a6ff7a") if verdict == "Vitória provável" else(Color("ffe066") if verdict == "Ataque arriscado" else Color("ff7b5a"))
	var sl: = UIKit.label("Simulação: %d%% destruído • %s" % [pct, verdict], 16, vcol)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sl)
	var atk: = UIKit.button("Atacar!", "primary", 26)
	atk.custom_minimum_size = Vector2(0, 60)
	var node: = n
	atk.pressed.connect(func() -> void:
		if Kingdom.army_total() <= 0:
			Kingdom.notify.emit("Seu exército está vazio! Treine tropas no Quartel.", "bad")
			Sfx.play("error")
			return
		attack.emit(node))
	v.add_child(atk)
	info.reset_size()
	_layout_info()


func _layout_info() -> void:
	if info == null or not is_instance_valid(info):
		return
	info.reset_size()
	var portrait: = size.y > size.x * 1.1
	if portrait:
		info.position = Vector2(8, size.y - info.size.y - 10 - UIKit.safe(self, "bottom"))
	else:
		info.position = Vector2(size.x - info.size.x - 14 - UIKit.safe(self, "right"), (size.y - info.size.y) * 0.5 + 20)


func _hide_info() -> void:
	if info != null and is_instance_valid(info):
		info.queue_free()
	info = null
	selected = { }


func _threat(n: Dictionary) -> Array:
	var lvl: = int(n.get("level", 1))
	match n.get("kind", ""):
		"oasis":
			return ["Baixa", Color("a6ff7a")]
		"barbarian":
			return (["Média", Color("ffe066")] if lvl < 5 else["Alta", Color("ff9a7a")])
	return (["Alta", Color("ff9a7a")] if lvl < 7 else["Letal", Color("ff5a4a")])


static func level_color(lvl: int) -> Color:
	if lvl <= 2:
		return Color("5fc23a")
	if lvl <= 4:
		return Color("3fa9f5")
	if lvl <= 6:
		return Color("a45cf0")
	if lvl <= 8:
		return Color("ff8a1f")
	return Color("e5342c")


class NodesDraw extends Node2D:
	var screen: WorldMapScreen


	func _draw() -> void:
		if screen == null:
			return
		var z: float = screen.zoom
		var t: float = Time.get_ticks_msec() / 1000.0

		var half: = screen.size * 0.5 / z
		var view: = Rect2(screen.cam - half, half * 2.0).grow(2.0)
		for n: Dictionary in screen.nodes:
			var cell: Vector2 = Vector2(n["cell"])
			if not view.has_point(cell):
				continue
			var is_sel: bool = screen.selected.get("cell", Vector2i(999, 999)) == n["cell"]
			var kind: String = n["kind"]
			var sz: = 0.42 if kind == "home" else 0.22
			if z < 0.35 and kind != "home":
				sz = 0.3
			var tex: Texture2D = WorldMapScreen.NODE_TEX[kind]
			var bob: = 0.0 if kind == "home" else sin(t * 2.0 + float(cell.x + cell.y)) * 0.03
			var off: = Vector2(0, 0.32)
			var px: = sz * float(tex.get_width())
			var rect: = Rect2((cell + off + Vector2(0, - bob * 4.0)) * float(WorldMapScreen.TILE) - Vector2(px * 0.5, px * 0.92), Vector2(px, px))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var s: = Vector2(px * 0.38, px * 0.14)
			var base: = (cell + Vector2(0, 0.38)) * float(WorldMapScreen.TILE)
			draw_circle(base, s.x * 0.5, Color(0.05, 0.1, 0.02, 0.35))
			if is_sel:
				var k: = fmod(t, 1.0)
				draw_arc(base, s.x * 0.5 + k * 30.0, 0, TAU, 40, Color(1, 0.85, 0.25, 1.0 - k), 6.0 / z, true)
				draw_arc(base, s.x * 0.55, 0, TAU, 40, Color("ffe14a"), 6.0 / z, true)
			draw_texture_rect(tex, rect, false)
			if kind == "home":
				var label: = str(Kingdom.data["player"])
				_draw_tag(cell, label, "★ %d" % int(Kingdom.data["trophies"]), Color("3fa9f5"), z, true)
			else:
				_draw_tag(cell, "", "", WorldMapScreen.level_color(int(n.get("level", 1))), z, false, int(n.get("level", 1)))
				if z >= 0.5 and kind == "lord":
					var name: = str(n.get("lord", ""))
					draw_string_outline(UIKit.black(), (cell + Vector2(0, 0.62)) * WorldMapScreen.TILE + Vector2(-60, 0), name, HORIZONTAL_ALIGNMENT_CENTER, 120, int(15.0 / maxf(z, 0.5)), int(5.0 / maxf(z, 0.5)), Color(0.1, 0.04, 0.02))
					draw_string(UIKit.black(), (cell + Vector2(0, 0.62)) * WorldMapScreen.TILE + Vector2(-60, 0), name, HORIZONTAL_ALIGNMENT_CENTER, 120, int(15.0 / maxf(z, 0.5)), Color("ffe9a8"))

		draw_arc(Vector2.ZERO, 34.0, 0, TAU, 48, Color(0.4, 0.8, 1.0, 0.5 + 0.3 * sin(t * 3.0)), 5.0 / z, true)

	func _draw_tag(cell: Vector2, label: String, sub: String, col: Color, z: float, home: bool, level: int = 0) -> void:
		var base: = (cell + Vector2(0, 0.62)) * WorldMapScreen.TILE
		if home:
			var w: = 120.0
			draw_set_transform(base, 0.0, Vector2(0.8, 0.8))
			draw_rect(Rect2(Vector2(- w * 0.5, -10), Vector2(w, 34)), Color(0.1, 0.2, 0.4, 0.85))
			draw_string(UIKit.bold(), Vector2(- w * 0.5, 15), label, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var r: = 15.0
		var c: = base + Vector2(r + 2, - r - 2)
		draw_circle(c, r + 2.0, Color(0.1, 0.05, 0.02, 0.8))
		draw_circle(c, r, col)
		draw_string(UIKit.black(), c + Vector2(- r, r * 0.42), str(level), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(19), Color.WHITE)
