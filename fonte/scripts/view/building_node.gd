class_name BuildingNode
extends Node2D



var id: = -1
var kind: = ""
var size: = 1
var tex: Texture2D
var w: = 170.0
var h: = 170.0
var t: = 0.0
var selected: = false
var building: = false
var build_ratio: = 0.0
var ghost: = false
var ghost_valid: = true
var damaged: = false
var hp_ratio: = 1.0
var show_hp: = false
var level: = 1
var pocket: = 0.0
var pocket_icon: Texture2D
var dim: = false


func setup(bk: String, footprint: int) -> void:
	kind = bk
	size = footprint
	tex = GameDB.building(bk)["tex"]
	var aspect: = float(tex.get_height()) / float(tex.get_width())
	w = float(size) * IsoView.TILE_W * (0.98 if GameDB.is_flat(bk) else 0.8)
	h = w * aspect


func bubble_pos() -> Vector2:
	return position + Vector2(0, - h * 0.92 - 8.0)


func _process(delta: float) -> void:
	t += delta
	if pocket > 0.0 or building or ghost or (show_hp and hp_ratio < 1.0):
		queue_redraw()


func _draw() -> void:
	var cs: = size
	var half_w: = float(cs) * IsoView.TILE_W * 0.5
	var half_h: = float(cs) * IsoView.TILE_H * 0.5

	var sh: = PackedVector2Array()
	var sc: = Vector2(0, 2)
	for i in range(24):
		var a: = TAU * float(i) / 24.0
		sh.append(sc + Vector2(cos(a) * half_w * 0.78, sin(a) * half_h * 0.7))
	for k in range(5):
		var soft: = PackedVector2Array()
		for q: Vector2 in sh:
			soft.append(q * (1.12 - 0.1 * float(k)) + Vector2(6, 3))
		draw_colored_polygon(soft, Color(0.06, 0.04, 0.02, 0.085))
	if selected:
		var d: = PackedVector2Array([Vector2(0, - half_h), Vector2(half_w, 0), Vector2(0, half_h), Vector2(- half_w, 0), Vector2(0, - half_h)])
		draw_colored_polygon(d, Color(1.0, 0.85, 0.2, 0.22))
		draw_polyline(d, Color("ffe14a"), 5.0, true)
		draw_polyline(d, Color(1, 1, 0.8, 0.7), 2.0, true)
	var rect: = Rect2(- w * 0.5, - h, w, h)
	var mod: = Color.WHITE
	if ghost:
		mod = Color(0.5, 1.0, 0.45, 0.75) if ghost_valid else Color(1.0, 0.35, 0.3, 0.7)
	elif building:
		mod = Color(0.85, 0.88, 1.0, 0.92)
	elif dim:
		mod = Color(0.55, 0.55, 0.6, 0.9)
	draw_texture_rect(tex, rect, false, mod)
	if damaged:
		var lines: = Color(0.12, 0.06, 0.03, 0.55)
		draw_line(rect.position + Vector2(w * 0.3, h * 0.35), rect.position + Vector2(w * 0.42, h * 0.52), lines, 5.0)
		draw_line(rect.position + Vector2(w * 0.42, h * 0.52), rect.position + Vector2(w * 0.34, h * 0.6), lines, 5.0)
		draw_line(rect.position + Vector2(w * 0.62, h * 0.6), rect.position + Vector2(w * 0.7, h * 0.74), lines, 4.0)
		draw_line(rect.position + Vector2(w * 0.7, h * 0.74), rect.position + Vector2(w * 0.66, h * 0.84), lines, 4.0)
	if building:

		var top: = rect.position + Vector2(w * 0.5, h * 0.12)
		var p: = clampf(build_ratio, 0.0, 1.0)
		var bar_w: = w * 0.7
		var bp: = top - Vector2(bar_w * 0.5, 26)
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(bar_w + 6, 18)), Color(0.12, 0.05, 0.02, 0.95))
		draw_rect(Rect2(bp, Vector2(bar_w, 12)), Color(0.25, 0.18, 0.12))
		var fill_col: = Color("ffe14a").lerp(Color("7cff5a"), p)
		draw_rect(Rect2(bp, Vector2(bar_w * p, 12)), fill_col)
		var shine: = fmod(t * 0.8, 1.0) * bar_w
		draw_rect(Rect2(bp + Vector2(shine, 0), Vector2(10, 12)), Color(1, 1, 1, 0.25))
	if show_hp and hp_ratio < 0.999:
		var bw: = w * 0.62
		var bpos: = Vector2(- bw * 0.5, - h - 10)
		draw_rect(Rect2(bpos - Vector2(2, 2), Vector2(bw + 4, 12)), Color(0.1, 0.04, 0.02, 0.95))
		draw_rect(Rect2(bpos, Vector2(bw, 8)), Color("3b120c"))
		var hr: = clampf(hp_ratio, 0.0, 1.0)
		var col: = Color("62e043") if hr > 0.5 else(Color("ffc83d") if hr > 0.25 else Color("e5342c"))
		draw_rect(Rect2(bpos, Vector2(bw * hr, 8)), col)
	if pocket > 0.0 and not building and not ghost:
		var bob: = sin(t * 3.2) * 4.0
		var c: = Vector2(0, - h * 0.92 - 22.0 + bob)
		var r: = 24.0
		draw_circle(c + Vector2(0, 4), r + 2.0, Color(0.1, 0.05, 0.02, 0.35))
		draw_circle(c, r, Color("fffaf0"))
		draw_arc(c, r, 0, TAU, 32, Color("d88a12"), 6.0, true)
		draw_circle(c + Vector2(-6, -8), 6.0, Color(1, 1, 1, 0.9))
		if pocket_icon != null:
			draw_texture_rect(pocket_icon, Rect2(c - Vector2(19, 19), Vector2(38, 38)), false)
		if pocket >= 50.0:
			var label: = GameDB.format_num(pocket)
			draw_string_outline(UIKit.black(), c + Vector2(-40, r + 24), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 22, 8, Color(0.15, 0.06, 0.02))
			draw_string(UIKit.black(), c + Vector2(-40, r + 24), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 22, Color.WHITE)
	if level > 1 and not ghost:
		var lc: = Vector2(- w * 0.42, - h * 0.3)
		draw_circle(lc, 17.0, Color(0.1, 0.05, 0.02, 0.85))
		draw_arc(lc, 17.0, 0, TAU, 24, Color("ffc83d"), 4.0, true)
		draw_string_outline(UIKit.black(), lc + Vector2(-17, 8), str(level), HORIZONTAL_ALIGNMENT_CENTER, 34, 22, 6, Color(0.15, 0.06, 0.02))
		draw_string(UIKit.black(), lc + Vector2(-17, 8), str(level), HORIZONTAL_ALIGNMENT_CENTER, 34, 22, Color("ffe9a8"))
