class_name IsoView
extends Control


signal tile_tapped(cell: Vector2i, world_pos: Vector2)
signal camera_moved

const TILE_W: = 96.0
const TILE_H: = 48.0

var world_root: Node2D
var ground: Node2D
var fx_layer: Node2D
var map_size: = GameDB.MAP_SIZE
var cam: = Vector2(11.0, 11.0)
var zoom: = 0.85
var min_zoom: = 0.5
var max_zoom: = 1.7
var water_tint: = false
var live_nature: = false
var _dragging: = false
var _press_pos: = Vector2.ZERO
var _last_pos: = Vector2.ZERO
var _moved: = 0.0
var _touches: Dictionary = { }
var _pinch_dist: = 0.0
var _pinch_center: = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_root = Node2D.new()
	world_root.name = "World"
	world_root.y_sort_enabled = true
	add_child(world_root)
	ground = GroundDrawer.new()
	ground.name = "Ground"
	ground.owner_view = self
	world_root.add_child(ground)
	resized.connect(_update_camera)


func setup(size_tiles: int) -> void:
	map_size = size_tiles
	ground.map_size = size_tiles
	ground.queue_redraw()
	_update_camera()


func center_camera() -> void:
	cam = Vector2(map_size, map_size) * 0.5
	_update_camera()


func fit_zoom() -> void:
	if size.x <= 0.0:
		return
	var span: = Vector2(map_size, map_size)
	var px_w: = span.x * TILE_W
	var px_h: = span.y * TILE_H
	var fit: = size.x / (px_w * (0.62 if size.y > size.x * 1.1 else 0.88))
	zoom = clampf(minf(fit, size.y / (px_h * 1.05)), min_zoom, max_zoom)
	_update_camera()


static func project(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * TILE_W * 0.5, (cell.x + cell.y) * TILE_H * 0.5)


static func unproject(p: Vector2) -> Vector2:
	var a: = p.x / (TILE_W * 0.5)
	var b: = p.y / (TILE_H * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


func world_to_screen(cell: Vector2) -> Vector2:
	return world_root.transform * project(cell)


func screen_to_world(p: Vector2) -> Vector2:
	return unproject(world_root.transform.affine_inverse() * p)


func _update_camera() -> void:
	if size.x <= 0.0:
		return
	_clamp_cam()
	world_root.scale = Vector2(zoom, zoom)
	world_root.position = size * 0.5 - project(cam) * zoom
	camera_moved.emit()


func _clamp_cam() -> void:
	var margin: = 3.0
	cam.x = clampf(cam.x, - margin, map_size + margin)
	cam.y = clampf(cam.y, - margin, map_size + margin)


func set_zoom_at(new_zoom: float, anchor_screen: Vector2) -> void:
	var before: = screen_to_world(anchor_screen)
	zoom = clampf(new_zoom, min_zoom, max_zoom)
	world_root.scale = Vector2(zoom, zoom)
	var after: = screen_to_world(anchor_screen)
	cam += before - after
	_update_camera()


func _pan(delta: Vector2) -> void:
	cam -= delta / zoom
	_update_camera()


func _is_emulated(event: InputEvent) -> bool:
	return event.device == -1 and (event is InputEventMouseButton or event is InputEventMouseMotion)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not _is_emulated(event):
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom_at(zoom * 1.12, mb.position)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom_at(zoom / 1.12, mb.position)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_press(mb.position)
			else:
				_end_press(mb.position)
			accept_event()
			return
	elif event is InputEventMouseMotion and not _is_emulated(event):
		var mm: = event as InputEventMouseMotion
		if _dragging:
			_drag_to(mm.position)
		else:
			on_hover(mm.position)
		accept_event()
	elif event is InputEventScreenTouch:
		var st: = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_begin_press(st.position)
			elif _touches.size() == 2:
				_dragging = false
				var pts: = _touches.values()
				_pinch_dist = (pts[0] as Vector2).distance_to(pts[1])
				_pinch_center = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		else:
			_touches.erase(st.index)
			if _touches.is_empty():
				_end_press(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd: = event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts2: = _touches.values()
			var dist: = (pts2[0] as Vector2).distance_to(pts2[1])
			var center: = ((pts2[0] as Vector2) + (pts2[1] as Vector2)) * 0.5
			if _pinch_dist > 1.0:
				set_zoom_at(zoom * dist / _pinch_dist, center)
			_pan(center - _pinch_center)
			_pinch_dist = dist
			_pinch_center = center
		elif _dragging:
			_drag_to(sd.position)
		accept_event()


func _begin_press(pos: Vector2) -> void:
	_dragging = true
	_moved = 0.0
	_press_pos = pos
	_last_pos = pos


func _drag_to(pos: Vector2) -> void:
	var delta: = pos - _last_pos
	_moved += delta.length()
	_last_pos = pos
	if _moved > 10.0:
		_pan(delta)
		on_drag(pos, delta)


func _end_press(pos: Vector2) -> void:
	var was_drag: = _dragging and _moved > 10.0
	_dragging = false
	if not was_drag:
		var w: = screen_to_world(pos)
		var cell: = Vector2i(floor(w.x), floor(w.y))
		tile_tapped.emit(cell, w)
	else:
		on_drag_end(pos)


func is_panning() -> bool:
	return _dragging and _moved > 10.0




func on_hover(_pos: Vector2) -> void:
	pass


func on_drag(_pos: Vector2, _delta: Vector2) -> void:
	pass


func on_drag_end(_pos: Vector2) -> void:
	pass




class GroundDrawer extends Node2D:
	const Art = preload("res://scripts/view/art.gd")
	## Retangulo do mundo coberto pelo terreno renderizado.
	const LAND := Rect2(-1900, -647, 3800, 2350)
	var owner_view: IsoView
	var map_size: = 22
	const GRASS: Texture2D = preload("res://assets/art/terrain/grass_tile.png")
	const WATER: Texture2D = preload("res://assets/art/terrain/world_water.png")

	func _ready() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var m: = map_size
		var tl: = TILE_W
		var th: = TILE_H
		var c: = Vector2(tl * 0.5, th * 0.5)
		var water: = owner_view != null and owner_view.water_tint

		var far: = 9000.0
		var land: Texture2D = null if water or m != GameDB.MAP_SIZE else Art.tex("terreno")
		if land != null:
			draw_rect(Rect2(Vector2(- far, - far), Vector2(far * 2.0, far * 2.0)), Color("1a2a12"))
			draw_texture_rect(land, LAND, false)
			return
		if water:
			draw_rect(Rect2(Vector2(- far, - far), Vector2(far * 2.0, far * 2.0)), Color("2a6a8a"))
		else:
			draw_rect(Rect2(Vector2(- far, - far), Vector2(far * 2.0, far * 2.0)), Color("0f2408"))
		var a: = IsoProjection.project(Vector2(0, 0)) + c
		var b: = IsoProjection.project(Vector2(m, 0)) + c
		var cc: = IsoProjection.project(Vector2(m, m)) + c
		var d: = IsoProjection.project(Vector2(0, m)) + c

		var rim: = 26.0
		var rim_col: = Color("2a5c74") if water else Color("4a2c12")
		draw_polygon(PackedVector2Array([d, a, a + Vector2(0, -6), d + Vector2(0, -6)]), PackedColorArray([rim_col, rim_col, Color("1d1408"), Color("1d1408")]))
		draw_polygon(PackedVector2Array([a, b, b + Vector2(0, -6), a + Vector2(0, -6)]), PackedColorArray([rim_col, rim_col, Color("1d1408"), Color("1d1408")]))

		var cliff_l: = PackedVector2Array([d, cc, cc + Vector2(0, rim), d + Vector2(0, rim)])
		var cliff_r: = PackedVector2Array([cc, b, b + Vector2(0, rim), cc + Vector2(0, rim)])
		if water:
			draw_polygon(cliff_l, PackedColorArray([Color("2f6f88"), Color("1f5468"), Color("1b4a5c"), Color("2f6f88")]))
			draw_polygon(cliff_r, PackedColorArray([Color("1f5468"), Color("2f6f88"), Color("2f6f88"), Color("1b4a5c")]))
		else:
			draw_polygon(cliff_l, PackedColorArray([Color("6b4420"), Color("4a2c12"), Color("3a220d"), Color("5a3a1a")]))
			draw_polygon(cliff_r, PackedColorArray([Color("4a2c12"), Color("6b4420"), Color("5a3a1a"), Color("3a220d")]))

			var fringe_l: = PackedVector2Array([d, cc, cc + Vector2(0, 9), d + Vector2(0, 9)])
			var fringe_r: = PackedVector2Array([cc, b, b + Vector2(0, 9), cc + Vector2(0, 9)])
			draw_polygon(fringe_l, PackedColorArray([Color("3f7a1e"), Color("3f7a1e"), Color("3f7a1e"), Color("3f7a1e")]))
			draw_polygon(fringe_r, PackedColorArray([Color("356b18"), Color("356b18"), Color("356b18"), Color("356b18")]))

		var rng: = RandomNumberGenerator.new()
		for y in range(m):
			for x in range(m):
				rng.seed = x * 92821 + y * 68917
				var u0: = rng.randf() * 0.75
				var v0: = rng.randf() * 0.75
				var s: = 0.5
				var cell: = Vector2(x, y)
				var pts: = PackedVector2Array([
					IsoProjection.project(cell), IsoProjection.project(cell + Vector2(1, 0)),
					IsoProjection.project(cell + Vector2(1, 1)), IsoProjection.project(cell + Vector2(0, 1))
				])
				var shade: = 0.94 - 0.03 * float((x * 7 + y * 3) % 3)
				var col: = Color(shade, shade, shade)
				draw_polygon(pts, PackedColorArray([col, col, col, col]),
					PackedVector2Array([Vector2(u0, v0), Vector2(u0 + s, v0), Vector2(u0 + s, v0 + s), Vector2(u0, v0 + s)]), GRASS)
		_draw_decor(rng)

	func _draw_decor(rng: RandomNumberGenerator) -> void:
		var m: = map_size
		var c: = Vector2(TILE_W * 0.5, TILE_H * 0.5)
		for y in range(m):
			for x in range(m):
				rng.seed = x * 31337 + y * 7919 + 5
				var r: = rng.randf()
				if r > 0.42 or (r < 0.22 and owner_view != null and owner_view.live_nature):
					continue
				var base: = IsoProjection.project(Vector2(x, y)) + c
				var p: = base + Vector2(rng.randf_range(-24, 24), rng.randf_range(-6, 6))
				if r < 0.12:

					var s: = rng.randf_range(0.8, 1.3)
					draw_circle(p + Vector2(0, 6), 14.0 * s, Color(0.1, 0.15, 0.05, 0.25))
					draw_circle(p, 13.0 * s, Color("2f6b1a"))
					draw_circle(p + Vector2(-6, -5) * s, 9.0 * s, Color("3f8a22"))
					draw_circle(p + Vector2(7, -2) * s, 8.0 * s, Color("35781c"))
					draw_circle(p + Vector2(-3, -9) * s, 5.0 * s, Color("5aa62e"))
				elif r < 0.22:

					draw_circle(p + Vector2(0, 3), 9.0, Color(0.1, 0.1, 0.05, 0.2))
					draw_circle(p, 8.0, Color("8a8578"))
					draw_circle(p + Vector2(-2, -2), 5.5, Color("a8a395"))
				elif r < 0.33:

					for i in range(4):
						var fp: = p + Vector2(rng.randf_range(-18, 18), rng.randf_range(-8, 8))
						var fc: Color = [Color("ff5a7a"), Color("ffd23a"), Color("ffffff"), Color("b27aff")][rng.randi() % 4]
						draw_circle(fp, 3.2, fc)
						draw_circle(fp + Vector2(0.6, 0.6), 1.4, fc.lightened(0.5))
				else:

					for i in range(3):
						var gp: = p + Vector2(float(i) * 6.0 - 6.0, rng.randf_range(-4, 4))
						draw_line(gp, gp + Vector2(rng.randf_range(-3, 3), -8), Color("2c6a14"), 2.0)
