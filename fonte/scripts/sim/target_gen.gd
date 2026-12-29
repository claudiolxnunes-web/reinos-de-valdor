class_name TargetGen
extends RefCounted


const WORLD_RADIUS: = 18


static func _rng_for(seed_value: int) -> RandomNumberGenerator:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func kingdom() -> Node:
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Kingdom")


static func world_seed() -> int:
	var k: = kingdom()
	if k == null:
		return 1
	return int((k.get("data") as Dictionary).get("leaderboard_seed", 1))



static func node_at(cell: Vector2i) -> Dictionary:
	var cheb: = maxi(absi(cell.x), absi(cell.y))
	if cheb > WORLD_RADIUS:
		return { }
	var k: = kingdom()
	var base: = int((k.get("data") as Dictionary).get("leaderboard_seed", 1)) if k != null else 1
	var rng: = _rng_for(hash(Vector2i(cell.x * 73856093, cell.y * 19349663)) ^ base)
	if cell == Vector2i.ZERO:
		return { "cell": cell, "kind": "home" }
	var r: = rng.randf()
	var sea_edge: = 0.55 if cheb >= WORLD_RADIUS - 2 else 0.0
	if r < 0.8 + sea_edge:
		return { }
	if r < 0.73:
		return { "cell": cell, "kind": "oasis", "level": rng.randi_range(1, 5) }
	var lvl: = clampi(rng.randi_range(maxi(1, cheb - 7), mini(10, cheb + 2)), 1, 10)
	if r < 0.9:
		return { "cell": cell, "kind": "barbarian", "level": lvl }
	var names: = GameDB.LORD_NAMES
	return { "cell": cell, "kind": "lord", "level": lvl, "lord": names[rng.randi_range(0, names.size() - 1)] }


static func target_name(node: Dictionary) -> String:
	match node.get("kind", ""):
		"oasis":
			return "Oásis"
		"barbarian":
			return "Acampamento Bárbaro"
		"lord":
			return node.get("lord", "Lorde")
	return "?"


static func loot_preview(node: Dictionary) -> Dictionary:
	var lvl: = int(node.get("level", 1))
	var out: = { }
	match node.get("kind", ""):
		"oasis":
			out = { "wood": 0, "stone": 0, "food": lvl * 120, "gold": lvl * 110 }
		"barbarian":
			out = { "wood": lvl * 260, "stone": 0, "food": lvl * 300, "gold": lvl * 90 }
		"lord":
			out = { "wood": lvl * 300, "stone": lvl * 300, "food": lvl * 300, "gold": lvl * 220 }
	return out



static func build_village(node: Dictionary) -> Dictionary:
	var lvl: = int(node.get("level", 1))
	var kind: String = node.get("kind", "barbarian")
	var cell: Vector2i = node.get("cell", Vector2i.ONE)
	var rng: = _rng_for(hash(Vector2i(cell.x * 83492791, cell.y * 2654435761)) ^ 99)
	var buildings: Array = []
	var m: = GameDB.MAP_SIZE
	var center: = int(m / 2)
	var taken: Array[Rect2i] = []

	var hp_mult: = 1.0 + 0.55 * float(lvl - 1)
	if kind == "oasis":
		hp_mult = 0.4

	var put: = func(bk: String, at: Vector2i, loot: Dictionary, extra: Dictionary = { }) -> void:
		var s: = GameDB.size_of(bk)
		var rect: = Rect2i(at - Vector2i(int(s / 2.0), int(s / 2.0)) if s > 1 else at, Vector2i(s, s))
		rect.position.x = clampi(rect.position.x, 0, m - s)
		rect.position.y = clampi(rect.position.y, 0, m - s)
		for t: Rect2i in taken:
			if t.intersects(rect):
				return
		taken.append(rect)
		var bd: = GameDB.building(bk)
		var hp: = 0.0
		match bk:
			"townhall": hp = 1200.0
			"storage": hp = 520.0
			"wall": hp = 260.0
			"tower_arrow", "tower_cannon": hp = float(bd.get("def", { }).get("hp", 400.0)) * (0.6 + 0.08 * float(lvl))
			_: hp = 420.0
		var b: = {
			"idx": buildings.size(), "kind": bk, "name": bd["name"], "cell": Vector2(rect.position) + Vector2(s, s) * 0.5,
			"size": s, "hp": hp * hp_mult, "max_hp": hp * hp_mult, "alive": true, "loot": loot,
			"is_def": bd.has("def"), "tex": bd["tex"],
		}
		var d: Dictionary = bd.get("def", { })
		if d.has("dmg"):
			b["range"] = float(d["range"]) + 0.08 * float(lvl)
			b["dmg"] = float(d["dmg"]) * (0.55 + 0.12 * float(lvl))
			b["rate"] = float(d["rate"])
			b["proj"] = d.get("proj", "arrow")
			b["splash"] = float(d.get("splash", 0.0))
		buildings.append(b)

	var loot_total: = loot_preview(node)
	var shares: = { }
	if kind == "oasis":

		for i in range(3):
			var angle: = rng.randf() * TAU
			var at: = Vector2i(center + int(cos(angle) * (4 + i * 2)), center + int(sin(angle) * (4 + i * 2)))
			put.call("house", at, { "food": loot_total["food"] / 3.0, "gold": loot_total["gold"] / 3.0 })
	else:
		put.call("townhall", Vector2i(center, center), { "wood": loot_total["wood"] * 0.1, "stone": loot_total["stone"] * 0.1, "food": loot_total["food"] * 0.1, "gold": loot_total["gold"] * 0.1 })
		var producers: = ["farm", "lumber", "quarry", "goldmine", "farm", "lumber", "quarry", "goldmine"]
		var pcount: = clampi(2 + lvl, 3, 8)
		var key_of: = { "farm": "food", "lumber": "wood", "quarry": "stone", "goldmine": "gold" }
		var total_prod: = 0.0
		for key: String in GameDB.RESOURCES:
			total_prod += float(loot_total[key]) * 0.7
		for i in range(pcount):
			var pk: String = producers[i % producers.size()]
			var angle: = (float(i) / float(pcount)) * TAU + rng.randf_range(-0.3, 0.3)
			var dist: = rng.randf_range(4.0, 8.0)
			var at: = Vector2i(center + int(cos(angle) * dist), center + int(sin(angle) * dist))
			var part: Dictionary = { }
			var key: String = key_of[pk]
			part[key] = float(loot_total[key]) * 0.7 / maxf(1.0, float(pcount) / 4.0)
			put.call(pk, at, part)
		for i in range(maxi(1, lvl / 3 + 1)):
			var angle2: = rng.randf() * TAU
			var at2: = Vector2i(center + int(cos(angle2) * 6.0), center + int(sin(angle2) * 6.0))
			var part2: Dictionary = { }
			for key2: String in GameDB.RESOURCES:
				part2[key2] = float(loot_total[key2]) * 0.2 / float(maxi(1, lvl / 3 + 1))
			put.call("storage", at2, part2)
		var towers: = clampi(1 + int(lvl / 2), 1, 4)
		for i in range(towers):
			var angle3: = (float(i) / float(towers)) * TAU + 0.6
			var dist3: = 5.0 + (1.0 if i % 2 == 0 else 2.0)
			put.call("tower_arrow", Vector2i(center + int(cos(angle3) * dist3), center + int(sin(angle3) * dist3)), { })
		if lvl >= 4:
			for i in range(1 if lvl < 7 else 2):
				var angle4: = PI * 0.25 + float(i) * PI
				put.call("tower_cannon", Vector2i(center + int(cos(angle4) * 7.0), center + int(sin(angle4) * 7.0)), { })
		if lvl >= 3:
			var radius: = 8 + int(lvl / 4)
			var ring: Array[Vector2i] = []
			for step in range(- radius, radius + 1):
				ring.append(Vector2i(center + step, center - radius))
				ring.append(Vector2i(center + step, center + radius))
				ring.append(Vector2i(center - radius, center + step))
				ring.append(Vector2i(center + radius, center + step))
			for wc: Vector2i in ring:
				if rng.randf() < 0.16:
					continue
				if wc.x < 0 or wc.y < 0 or wc.x >= m or wc.y >= m:
					continue
				put.call("wall", wc, { })
		put.call("house", Vector2i(center - 6, center - 1), { })
		put.call("house", Vector2i(center + 5, center + 4), { })
		put.call("barracks", Vector2i(center - 5, center + 5), { })


	for i in range(buildings.size()):
		buildings[i]["idx"] = i


	var defenders: Array = []
	var dcount: = 0
	match kind:
		"barbarian": dcount = mini(12, lvl)
		"lord": dcount = mini(14, lvl + 2)
		"oasis": dcount = mini(4, 1 + lvl / 2)
	for i in range(dcount):
		var type: = "barbarian"
		if kind == "lord":
			type = ["archer", "spearman", "knight"][i % 3]
		var angle5: = rng.randf() * TAU
		var at5: = Vector2(center, center) + Vector2(cos(angle5), sin(angle5)) * rng.randf_range(3.0, 9.0)
		defenders.append({ "type": type, "pos": at5, "level": lvl })
	return { "buildings": buildings, "defenders": defenders, "kind": kind, "level": lvl, "node": node }
