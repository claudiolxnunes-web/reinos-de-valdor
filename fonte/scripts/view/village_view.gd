class_name VillageView
extends IsoView

const VillageLife = preload("res://scripts/view/village_life.gd")



signal building_tapped(id: int)
signal empty_tapped(cell: Vector2i)
signal collected(gained: Dictionary)
signal collected_all(total: Dictionary)
signal mode_changed(mode: String, reason: String)

var nodes: Dictionary = { }
var mode: = "normal"
var place_kind: = ""
var move_id: = -1
var sel_id: = -1
var ghost: BuildingNode
var overlay: GridOverlay
var _sig: = ""
var _structure_dirty: = true
var _all_bubble: BubbleDrawer
var life: Node


func _init() -> void:
	super()
	live_nature = true
	min_zoom = 0.38
	max_zoom = 1.9
	overlay = GridOverlay.new()
	overlay.view = self
	add_child(overlay)
	tile_tapped.connect(_on_tap)


func _ready() -> void:
	life = VillageLife.new()
	life.view = self
	add_child(life)
	center_camera()
	zoom = 0.62
	_update_camera()
	Kingdom.changed.connect(func() -> void: _structure_dirty = true)


func _process(delta: float) -> void:
	if _structure_dirty:
		_structure_dirty = false
		_sync()
	_update_dynamic()
	overlay.queue_redraw()
	if _all_bubble != null:
		_all_bubble.queue_redraw()


func _sync() -> void:
	var sig_parts: = PackedStringArray()
	for b: Dictionary in Kingdom.buildings():
		sig_parts.append("%d:%s:%d,%d:%d:%s:%d" % [b["id"], b["kind"], b["cell"][0], b["cell"][1],
			b["level"], "b" if b["building"] else "-", int(b.get("target_level", 0))])
	var s: = "|".join(sig_parts)
	if s == _sig and not nodes.is_empty():
		return
	_sig = s
	var keep: = { }
	for b: Dictionary in Kingdom.buildings():
		var id: = int(b["id"])
		keep[id] = true
		var node: BuildingNode = nodes.get(id)
		if node == null:
			node = BuildingNode.new()
			node.id = id
			node.setup(b["kind"], GameDB.size_of(b["kind"]))
			world_root.add_child(node)
			nodes[id] = node
		_place_node(node, b)
	for id: int in nodes.keys():
		if not keep.has(id):
			(nodes[id] as Node).queue_free()
			nodes.erase(id)


func _place_node(node: BuildingNode, b: Dictionary) -> void:
	var s: = GameDB.size_of(b["kind"])
	var center: = Vector2(b["cell"][0], b["cell"][1]) + Vector2(s, s) * 0.5
	node.position = IsoProjection.project(center) + Vector2(0, float(s) * TILE_H * 0.5 * 0.92)
	node.level = int(b["level"])
	node.building = bool(b.get("building", false))


func _update_dynamic() -> void:
	var t: = Time.get_ticks_msec() / 1000.0
	for b: Dictionary in Kingdom.buildings():
		var node: BuildingNode = nodes.get(int(b["id"]))
		if node == null:
			continue
		node.level = int(b["level"])
		node.building = bool(b.get("building", false))
		node.selected = int(b["id"]) == sel_id
		if node.building:
			var total: = float(b.get("build_total", 1.0))
			node.build_ratio = 1.0 - clampf(float(b["build_left"]) / maxf(0.01, total), 0.0, 1.0)
		var pocket: Dictionary = b.get("pocket", { })
		var amount: = Kingdom.pocket_of(b)
		node.pocket = amount if not node.building else 0.0
		var icon_key: = "wood"
		for key: String in GameDB.RESOURCES:
			if pocket.has(key):
				icon_key = key
				break
		node.pocket_icon = GameDB.RES_ICON[icon_key]
	var _t: = t


func _building_at(cell: Vector2i) -> int:
	for b: Dictionary in Kingdom.buildings():
		var s: = GameDB.size_of(b["kind"])
		var r: = Rect2i(Vector2i(b["cell"][0], b["cell"][1]), Vector2i(s, s))
		if r.has_point(cell):
			return int(b["id"])
	return -1


func _bubble_hit(world: Vector2) -> int:
	for b: Dictionary in Kingdom.buildings():
		if b.get("building", false):
			continue
		var node: BuildingNode = nodes.get(int(b["id"]))
		if node == null or node.pocket < 1.0:
			continue
		if world.distance_to(node.bubble_pos()) < 0.95:
			return int(b["id"])
	return -1


func _on_tap(cell: Vector2i, world: Vector2) -> void:
	match mode:
		"placing":
			_try_place(world)
		"moving":
			_try_move(world)
		_:
			var bubble: = _bubble_hit(world)
			if bubble >= 0:
				var gained: = Kingdom.collect(bubble)
				if not gained.is_empty():
					Sfx.play("coin")
					collected.emit(gained)
				return
			var id: = _building_at(cell)
			if id >= 0:
				sel_id = id
				building_tapped.emit(id)
			else:
				sel_id = -1
				empty_tapped.emit(cell)
				if life != null:
					life.tap(world)




func set_selected(id: int) -> void:
	sel_id = id


func start_place(kind: String) -> void:
	_cancel_modes()
	mode = "placing"
	place_kind = kind
	sel_id = -1
	ghost = BuildingNode.new()
	ghost.setup(kind, GameDB.size_of(kind))
	ghost.ghost = true
	world_root.add_child(ghost)
	var s: = GameDB.size_of(kind)
	var cell: = _cell_for_place(Vector2(map_size, map_size) * 0.5 - Vector2(3, 3), s)
	_move_ghost(cell)
	mode_changed.emit(mode, "")


func start_move(id: int) -> void:
	_cancel_modes()
	var b: = Kingdom.building_by_id(id)
	if b.is_empty():
		return
	mode = "moving"
	move_id = id
	sel_id = -1
	ghost = BuildingNode.new()
	ghost.setup(b["kind"], GameDB.size_of(b["kind"]))
	ghost.ghost = true
	world_root.add_child(ghost)
	_move_ghost(Vector2i(b["cell"][0], b["cell"][1]))
	mode_changed.emit(mode, "")


func cancel_mode() -> void:
	if mode == "normal":
		return
	_cancel_modes()
	mode_changed.emit(mode, "")


func _cancel_modes() -> void:
	if ghost != null:
		ghost.queue_free()
		ghost = null
	mode = "normal"
	place_kind = ""
	move_id = -1
	overlay.queue_redraw()


func _cell_for_place(w: Vector2, s: int) -> Vector2i:
	return Vector2i(int(floor(w.x - float(s - 1) * 0.5 + 0.001)), int(floor(w.y - float(s - 1) * 0.5 + 0.001)))


func _move_ghost(cell: Vector2i) -> void:
	if ghost == null:
		return
	var s: = GameDB.size_of(place_kind if mode == "placing" else Kingdom.building_by_id(move_id).get("kind", "farm"))
	var center: = Vector2(cell) + Vector2(s, s) * 0.5
	ghost.position = IsoProjection.project(center) + Vector2(0, float(s) * TILE_H * 0.5 * 0.92)
	var err: = ""
	if mode == "placing":
		err = Kingdom.check_place(place_kind, cell)
	else:
		err = Kingdom.check_place(Kingdom.building_by_id(move_id).get("kind", "farm"), cell, move_id)
	ghost.ghost_valid = err.is_empty()
	overlay.ghost_cell = cell
	overlay.ghost_size = s
	overlay.ghost_valid = err.is_empty()
	overlay.queue_redraw()
	mode_changed.emit(mode, err)


func _try_place(world: Vector2) -> void:
	var s: = GameDB.size_of(place_kind)
	var cell: = _cell_for_place(world, s)
	var err: = Kingdom.build(place_kind, cell)
	if err.is_empty():
		Sfx.play("build")
		_structure_dirty = true
		var keep: = place_kind == "wall"
		var kind: = place_kind
		_cancel_modes()
		if keep:
			start_place(kind)
		else:
			mode_changed.emit(mode, "")
	else:
		Sfx.play("error")
		mode_changed.emit(mode, err)


func _try_move(world: Vector2) -> void:
	var b: = Kingdom.building_by_id(move_id)
	if b.is_empty():
		cancel_mode()
		return
	var s: = GameDB.size_of(b["kind"])
	var cell: = _cell_for_place(world, s)
	var err: = Kingdom.move(move_id, cell)
	if err.is_empty():
		Sfx.play("build")
		sel_id = move_id
		_cancel_modes()
		mode_changed.emit(mode, "")
	else:
		Sfx.play("error")
		mode_changed.emit(mode, err)


func on_hover(pos: Vector2) -> void:
	if mode == "normal" or ghost == null:
		return
	var w: = screen_to_world(pos)
	var kind: String = place_kind if mode == "placing" else str(Kingdom.building_by_id(move_id).get("kind", "farm"))
	_move_ghost(_cell_for_place(w, GameDB.size_of(kind)))


func on_drag(pos: Vector2, _delta: Vector2) -> void:
	if mode != "normal":
		on_hover(pos)


func focus_on(id: int) -> void:
	var b: = Kingdom.building_by_id(id)
	if b.is_empty():
		return
	var s: = GameDB.size_of(b["kind"])
	cam = Vector2(b["cell"][0], b["cell"][1]) + Vector2(s, s) * 0.5
	_update_camera()


func set_zoom_fit() -> void:
	var prev_min: = min_zoom
	min_zoom = 0.3
	fit_zoom()
	min_zoom = prev_min



func show_collect_pulse() -> void:
	_all_bubble = BubbleDrawer.new()
	_all_bubble.view = self
	world_root.add_child(_all_bubble)
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if is_instance_valid(_all_bubble):
			_all_bubble.queue_free()
			_all_bubble = null)


class GridOverlay extends Node2D:
	var view: VillageView
	var ghost_cell: = Vector2i(-1, -1)
	var ghost_size: = 1
	var ghost_valid: = true

	func _draw() -> void:
		if view == null or view.mode == "normal":
			return
		var m: = GameDB.MAP_SIZE
		var col: = Color(1, 1, 1, 0.1)
		for i in range(m + 1):
			var a: = IsoProjection.project(Vector2(0, i))
			var b: = IsoProjection.project(Vector2(m, i))
			draw_line(a, b, col, 2.0)
			var c: = IsoProjection.project(Vector2(i, 0))
			var d: = IsoProjection.project(Vector2(i, m))
			draw_line(c, d, col, 2.0)
		var o: = Vector2(ghost_cell)
		var s: = Vector2(ghost_size, ghost_size)
		var pts: = PackedVector2Array([IsoProjection.project(o), IsoProjection.project(o + Vector2(s.x, 0)),
			IsoProjection.project(o + s), IsoProjection.project(o + Vector2(0, s.y))])
		var fill: = Color(0.3, 1, 0.35, 0.28) if ghost_valid else Color(1, 0.25, 0.2, 0.32)
		draw_colored_polygon(pts, fill)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("a6ff7a") if ghost_valid else Color("ff5a4a"), 4.0, true)


class BubbleDrawer extends Node2D:
	var view: VillageView
	var t: = 0.0

	func _draw() -> void:
		if view == null:
			return
		t = Time.get_ticks_msec() / 1000.0
		var k: = fmod(t, 0.6) / 0.6
		var r: = 40.0 + k * 260.0
		var c: = Vector2(IsoView.TILE_W, IsoView.TILE_H) * GameDB.MAP_SIZE * 0.5
		draw_arc(c, r, 0, TAU, 64, Color(1, 0.85, 0.25, (1.0 - k) * 0.7), 8.0, true)
