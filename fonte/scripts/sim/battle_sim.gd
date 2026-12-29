class_name BattleSim
extends RefCounted



var village: Dictionary = { }
var buildings: Array = []
var units: Array = []
var projectiles: Array = []
var events: Array = []
var time_left: = GameDB.BATTLE_TIME
var finished: = false
var destruction: = 0.0
var army: Dictionary = { }
var hero_state: Dictionary = { }
var hero_pool: = 0
var hero_cd: = 0.0
var loot: = { "wood": 0.0, "stone": 0.0, "food": 0.0, "gold": 0.0 }
var rng: = RandomNumberGenerator.new()
var stats: = { "kills": 0, "lost": 0, "deployed": 0 }
var _grid: Array = []
var _step_count: = 0

## A velocidade das tropas esta em pixels; aqui vira casas por segundo.
const SPEED_SCALE: = 1.0 / 28.0
const SEPARATION: = 0.42
const HERO_ABILITY_RADIUS: = 3.2


func setup(village_data: Dictionary, player_army: Dictionary, hero_alive: bool, seed_value: int) -> void:
	village = village_data
	buildings = (village_data.get("buildings", []) as Array).duplicate(true)
	for b: Dictionary in buildings:
		b["alive"] = true
		b["cd"] = randf_range(0.5, 1.5)
	army = player_army.duplicate()
	rng.seed = seed_value
	var m: = GameDB.MAP_SIZE
	_grid = []
	_grid.resize(m * m)
	_grid.fill(-1)
	for b: Dictionary in buildings:
		_fill_grid(b)
	var bonus: = GameDB.troop_power_bonus(_king_level("academy"), _king_level("forge"))
	for d: Dictionary in village_data.get("defenders", []):
		var t: Dictionary = GameDB.T.get(d["type"], GameDB.T["spearman"]) as Dictionary
		var hp: = float(t["hp"]) * (0.7 + 0.12 * float(d["level"])) * 0.8
		units.append({
			"side": 1, "type": d["type"], "pos": d["pos"], "hp": hp, "max_hp": hp,
			"dmg": float(t["dmg"]) * (0.5 + 0.1 * float(d["level"])), "range": float(t["range"]),
			"rate": float(t["rate"]), "cd": rng.randf(), "speed": float(t["speed"]) * 0.8, "alive": true,
			"target": -1, "retarget": 0.0, "facing": -1.0, "moving": false, "heal": float(t.get("heal", 0.0)),
		})
	if hero_alive:
		hero_pool = 1
		var k: = TargetGen.kingdom()
		var hs: Dictionary = k.hero_stats() if k != null else { "hp": GameDB.HERO["hp"], "dmg": GameDB.HERO["dmg"] }
		hero_state = { "side": 0, "type": "hero", "hp": float(hs["hp"]), "max_hp": float(hs["hp"]),
			"dmg": float(hs["dmg"]) * bonus, "range": 0.9, "rate": 0.8, "cd": 0.0, "speed": 100.0, "alive": true,
			"target": -1, "retarget": 0.0, "facing": 1.0, "moving": false, "is_hero": true, "deployed": false }
	hero_cd = GameDB.HERO["ability_cd"] * 0.5
	_update_destruction()


func _king_level(kind: String) -> int:
	var k: = TargetGen.kingdom()
	if k == null:
		return 0
	return int(k.max_level_of(kind))


func _fill_grid(b: Dictionary) -> void:
	var m: = GameDB.MAP_SIZE
	var s: = int(b["size"])
	var origin: = Vector2i(floor(b["cell"].x - s / 2.0), floor(b["cell"].y - s / 2.0))
	for y in range(origin.y, origin.y + s):
		for x in range(origin.x, origin.x + s):
			if x >= 0 and y >= 0 and x < m and y < m:
				_grid[y * m + x] = int(b["idx"])


func cell_owner(cell: Vector2i) -> int:
	var m: = GameDB.MAP_SIZE
	if cell.x < 0 or cell.y < 0 or cell.x >= m or cell.y >= m:
		return -1
	return int(_grid[cell.y * m + cell.x])


func wall_at(pos: Vector2) -> int:
	var idx: = cell_owner(Vector2i(floor(pos.x), floor(pos.y)))
	if idx >= 0 and idx < buildings.size() and buildings[idx]["kind"] == "wall" and buildings[idx]["alive"]:
		return idx
	return -1


func _blocking_wall(from: Vector2, to: Vector2) -> int:
	var delta: = to - from
	var dist: = delta.length()
	if dist < 0.5:
		return -1
	var steps: = int(dist / 0.3)
	for i in range(1, steps):
		var idx: = wall_at(from + delta * (float(i) / float(steps)))
		if idx >= 0:
			return idx
	return -1




func available(type: String) -> int:
	return int(army.get(type, 0))


func deploy(type: String, pos: Vector2) -> bool:
	if finished or available(type) <= 0:
		return false
	var m: = GameDB.MAP_SIZE
	pos = Vector2(clampf(pos.x, 0.5, m - 0.5), clampf(pos.y, 0.5, m - 0.5))
	if wall_at(pos) >= 0:
		return false
	army[type] = available(type) - 1
	var t: Dictionary = GameDB.T[type]
	var bonus: = GameDB.troop_power_bonus(_king_level("academy"), _king_level("forge"))
	var hp: = float(t["hp"]) * bonus
	units.append({
		"side": 0, "type": type, "pos": pos, "hp": hp, "max_hp": hp, "dmg": float(t["dmg"]) * bonus,
		"range": float(t["range"]), "rate": float(t["rate"]), "cd": rng.randf_range(0.2, 0.8),
		"speed": float(t["speed"]), "alive": true, "target": -1, "retarget": 0.0, "facing": 1.0,
		"moving": false, "heal": float(t.get("heal", 0.0)), "prefer": t.get("prefer", ""),
		"splash": float(t.get("splash", 0.0)), "support": bool(t.get("support", false)),
	})
	stats["deployed"] = int(stats["deployed"]) + 1
	events.append({ "type": "deploy", "pos": pos, "unit": type })
	return true


func deploy_hero(pos: Vector2) -> bool:
	if hero_pool <= 0 or finished:
		return false
	hero_pool = 0
	hero_state["pos"] = pos
	hero_state["deployed"] = true
	units.append(hero_state)
	events.append({ "type": "deploy", "pos": pos, "unit": "hero" })
	return true


func hero_deployed() -> bool:
	return bool(hero_state.get("deployed", false))




func ability_ready() -> bool:
	return hero_cd <= 0.0 and hero_deployed() and bool(hero_state.get("alive", false))


func use_ability() -> bool:
	if not ability_ready():
		return false
	hero_cd = float(GameDB.HERO["ability_cd"])
	var center: Vector2 = hero_state["pos"]
	for u: Dictionary in units:
		if not u["alive"]:
			continue
		var d: = (u["pos"] as Vector2).distance_to(center)
		if d > HERO_ABILITY_RADIUS:
			continue
		if int(u["side"]) == 1:
			var was_alive: = bool(u["alive"])
			_damage_unit(u, float(hero_state["dmg"]) * 3.4)
			if was_alive and not bool(u["alive"]):
				stats["hero_kills"] = int(stats.get("hero_kills", 0)) + 1
		elif int(u["side"]) == 0:
			u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + float(u["max_hp"]) * 0.18)
	events.append({ "type": "ability", "pos": center })
	return true




func step(dt: float) -> void:
	if finished:
		return
	_step_count += 1
	time_left -= dt
	hero_cd = maxf(0.0, hero_cd - dt)
	_step_projectiles(dt)
	_step_units(dt)
	_step_defenses(dt)
	for i in range(units.size() - 1, -1, -1):
		if not units[i]["alive"]:
			units.remove_at(i)
	if time_left <= 0.0 or destruction >= 0.999:
		_finish()
		return
	if not any_player_units() and not any_remaining_army() and not hero_pool > 0:
		_finish()


func any_remaining_army() -> bool:
	for type: String in army:
		if int(army[type]) > 0:
			return true
	return false


func any_player_units() -> bool:
	for u: Dictionary in units:
		if int(u["side"]) == 0 and u["alive"]:
			return true
	return false


func alive_units(side: int) -> Array:
	var out: Array = []
	for u: Dictionary in units:
		if u["alive"] and int(u["side"]) == side:
			out.append(u)
	return out


func _step_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var to: Vector2 = p["target_pos"]
		if p.has("unit") and (p["unit"] as Dictionary)["alive"]:
			to = p["unit"]["pos"]
		var delta: Vector2 = to - p["pos"]
		var dist: = delta.length()
		var travel: = float(p["speed"]) * dt
		p["angle"] = delta.angle()
		if dist <= travel or dist < 0.05:
			_impact(p)
			projectiles.remove_at(i)
		else:
			p["pos"] = (p["pos"] as Vector2) + delta / dist * travel


func _impact(p: Dictionary) -> void:
	var pos: Vector2 = p["target_pos"]
	if p.has("unit") and (p["unit"] as Dictionary)["alive"]:
		_damage_unit(p["unit"], float(p["dmg"]))
	elif p.has("building") and (p["building"] as Dictionary)["alive"]:
		_damage_building(p["building"], float(p["dmg"]))
	if float(p.get("splash", 0.0)) > 0.0:
		var side: = int(p["side"])
		for u: Dictionary in units:
			if u["alive"] and int(u["side"]) != side and (u["pos"] as Vector2).distance_to(pos) <= float(p["splash"]):
				_damage_unit(u, float(p["dmg"]) * 0.5)
		events.append({ "type": "boom", "pos": pos, "scale": 1.0 + float(p["splash"]) })
	else:
		events.append({ "type": "hit", "pos": pos, "proj": p.get("sprite", "arrow") })


func _damage_unit(u: Dictionary, amount: float) -> void:
	if not u["alive"]:
		return
	u["hp"] = float(u["hp"]) - amount
	if float(u["hp"]) <= 0.0:
		u["alive"] = false
		if u.get("is_hero", false):
			events.append({ "type": "hero_down", "pos": u["pos"] })
		else:
			events.append({ "type": "unit_died", "pos": u["pos"] })
		if int(u["side"]) == 0:
			stats["lost"] = int(stats["lost"]) + 1
		else:
			stats["kills"] = int(stats["kills"]) + 1


func _damage_building(b: Dictionary, amount: float) -> void:
	if not b["alive"]:
		return
	b["hp"] = float(b["hp"]) - amount
	if float(b["hp"]) <= 0.0:
		b["alive"] = false
		for key: String in b.get("loot", { }):
			loot[key] = float(loot.get(key, 0.0)) + float(b["loot"][key])
		events.append({ "type": "destroy", "pos": b["cell"], "size": b["size"], "kind": b["kind"] })
		_update_destruction()


func _update_destruction() -> void:
	if buildings.is_empty():
		destruction = 0.0
		return
	var alive: = 0
	var total: = 0
	for b: Dictionary in buildings:
		if b["kind"] == "wall":
			continue
		total += 1
		if b["alive"]:
			alive += 1
	destruction = 1.0 - float(alive) / maxf(1.0, float(total))


func townhall_destroyed() -> bool:
	for b: Dictionary in buildings:
		if b["kind"] == "townhall":
			return not b["alive"]
	return false


func _pick_target(u: Dictionary) -> int:
	var best: = -1
	var best_score: = INF
	var pos: Vector2 = u["pos"]
	var prefer: String = u.get("prefer", "")
	for b: Dictionary in buildings:
		if not b["alive"] or b["kind"] == "wall":
			continue
		var d: = pos.distance_to(b["cell"])
		var score: = d
		var is_def: = bool(b.get("is_def", false))
		if prefer == "defense":
			score = d * (0.55 if is_def else 1.4)
		elif prefer == "loot":
			var is_loot: bool = b["kind"] in ["farm", "lumber", "quarry", "goldmine", "storage"]
			score = d * (0.5 if is_loot else 1.3)
		if is_def:
			score *= 0.9
		if score < best_score:
			best_score = score
			best = int(b["idx"])
	return best


func _step_units(dt: float) -> void:
	for u: Dictionary in units:
		if not u["alive"]:
			continue
		u["cd"] = float(u["cd"]) - dt
		u["retarget"] = float(u["retarget"]) - dt
		if int(u["side"]) == 0:
			_step_player_unit(u, dt)
		else:
			_step_enemy_unit(u, dt)
	_separate()


func _step_player_unit(u: Dictionary, dt: float) -> void:
	var pos: Vector2 = u["pos"]

	if bool(u.get("support", false)):
		var ally: Dictionary = _hurt_ally(pos, float(u["range"]))
		if not ally.is_empty() and float(u["cd"]) <= 0.0:
			ally["hp"] = minf(float(ally["max_hp"]), float(ally["hp"]) + float(u["heal"]))
			u["cd"] = float(u["rate"])
			events.append({ "type": "heal", "pos": ally["pos"] })
		var follow: Dictionary = _hurt_ally(pos, 9.0)
		if not follow.is_empty():
			var d: = pos.distance_to(follow["pos"])
			if d > float(u["range"]) - 0.4:
				_move_towards(u, follow["pos"], dt)
		return
	# Inimigo por perto: luta com ele antes de voltar aos predios.
	var foe: Dictionary = _near_enemy(pos, maxf(3.0, float(u["range"])))
	if not foe.is_empty():
		var fd: = pos.distance_to(foe["pos"])
		if fd <= maxf(0.8, float(u["range"])):
			u["moving"] = false
			if float(u["cd"]) <= 0.0:
				u["cd"] = float(u["rate"])
				if float(u["range"]) > 1.5:
					projectiles.append({ "pos": pos, "target_pos": foe["pos"], "speed": 9.0, "dmg": u["dmg"],
						"sprite": "rock" if u["type"] == "catapult" else "arrow", "side": 0, "unit": foe,
						"splash": float(u.get("splash", 0.0)) })
					events.append({ "type": "shoot", "unit": u["type"] })
				else:
					_damage_unit(foe, float(u["dmg"]))
					if u.get("is_hero", false) and not foe["alive"]:
						stats["hero_kills"] = int(stats.get("hero_kills", 0)) + 1
					events.append({ "type": "melee", "pos": pos })
		else:
			_move_towards(u, foe["pos"], dt)
		return
	var tidx: = int(u["target"])
	if u["retarget"] <= 0.0 or tidx < 0 or tidx >= buildings.size() or not buildings[tidx]["alive"]:
		tidx = _pick_target(u)
		u["target"] = tidx
		u["retarget"] = 0.8
	if tidx < 0:
		return
	var wall: = _blocking_wall(pos, buildings[tidx]["cell"])
	if wall >= 0:
		tidx = wall
	var target: Dictionary = buildings[tidx]
	var d: = pos.distance_to(target["cell"]) - float(target["size"]) * 0.45
	if d <= float(u["range"]):
		u["moving"] = false
		if float(u["cd"]) <= 0.0:
			u["cd"] = float(u["rate"])
			u["facing"] = signf(target["cell"].x - pos.x) if absf(target["cell"].x - pos.x) > 0.01 else u["facing"]
			if float(u["range"]) > 1.5:
				projectiles.append({ "pos": pos, "target_pos": target["cell"], "speed": 9.0, "dmg": u["dmg"],
					"sprite": "rock" if u["type"] == "catapult" else "arrow", "side": 0, "building": target,
					"splash": float(u.get("splash", 0.0)) })
				events.append({ "type": "shoot", "unit": u["type"] })
			else:
				_damage_building(target, float(u["dmg"]))
				events.append({ "type": "melee", "pos": pos })
	else:
		_move_towards(u, target["cell"], dt)


func _near_enemy(pos: Vector2, radius: float) -> Dictionary:
	var best: Dictionary = { }
	var bd: = radius
	for f: Dictionary in units:
		if f["alive"] and int(f["side"]) == 1:
			var d: = (f["pos"] as Vector2).distance_to(pos)
			if d <= bd:
				bd = d
				best = f
	return best


func _step_enemy_unit(u: Dictionary, dt: float) -> void:
	var foes: = alive_units(0)
	if foes.is_empty():
		u["moving"] = false
		return
	var nearest: Dictionary = foes[0]
	for f: Dictionary in foes:
		if (f["pos"] as Vector2).distance_to(u["pos"]) < (nearest["pos"] as Vector2).distance_to(u["pos"]):
			nearest = f
	var d: = (u["pos"] as Vector2).distance_to(nearest["pos"])
	if d <= float(u["range"]):
		u["moving"] = false
		if float(u["cd"]) <= 0.0:
			u["cd"] = float(u["rate"])
			if float(u["range"]) > 1.5:
				projectiles.append({ "pos": u["pos"], "target_pos": nearest["pos"], "speed": 8.0, "dmg": u["dmg"],
					"sprite": "arrow", "side": 1, "unit": nearest, "splash": 0.0 })
			else:
				_damage_unit(nearest, float(u["dmg"]))
				events.append({ "type": "melee", "pos": u["pos"] })
	else:
		_move_towards(u, nearest["pos"], dt)


func _hurt_ally(pos: Vector2, radius: float) -> Dictionary:
	var best: Dictionary = { }
	var best_ratio: = 0.96
	for u: Dictionary in units:
		if not u["alive"] or int(u["side"]) != 0 or bool(u.get("support", false)):
			continue
		var ratio: = float(u["hp"]) / maxf(1.0, float(u["max_hp"]))
		if ratio < best_ratio and (u["pos"] as Vector2).distance_to(pos) <= radius:
			best_ratio = ratio
			best = u
	return best


func _move_towards(u: Dictionary, goal: Vector2, dt: float) -> void:
	var delta: Vector2 = goal - u["pos"]
	var dist: = delta.length()
	if dist < 0.001:
		return
	u["facing"] = signf(delta.x) if absf(delta.x) > 0.01 else u["facing"]
	u["pos"] = (u["pos"] as Vector2) + delta / dist * minf(dist, float(u["speed"]) * SPEED_SCALE * dt)
	u["moving"] = true


func _separate() -> void:
	var n: = units.size()
	for i in range(n):
		var a: Dictionary = units[i]
		if not a["alive"]:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = units[j]
			if not b["alive"]:
				continue
			var delta: Vector2 = (a["pos"] as Vector2) - (b["pos"] as Vector2)
			var d: = delta.length()
			if d < SEPARATION and d > 0.0001:
				var push: = delta / d * (SEPARATION - d) * 0.5
				a["pos"] = a["pos"] + push
				b["pos"] = b["pos"] - push

	for u: Dictionary in units:
		if not u["alive"] or int(u["side"]) == 1:
			continue
		var idx: = cell_owner(Vector2i(floor(u["pos"].x), floor(u["pos"].y)))
		if idx >= 0 and idx < buildings.size() and buildings[idx]["alive"]:
			var c: Vector2 = buildings[idx]["cell"]
			var away: Vector2 = (u["pos"] as Vector2) - c
			if away.length() < 0.01:
				away = Vector2(1, 0)
			u["pos"] = c + away.normalized() * (float(buildings[idx]["size"]) * 0.75)


func _step_defenses(dt: float) -> void:
	var foes: = alive_units(0)
	if foes.is_empty():
		return
	for b: Dictionary in buildings:
		if not b["alive"] or not b.has("dmg"):
			continue
		b["cd"] = float(b["cd"]) - dt
		var best: Dictionary = { }
		var best_d: = float(b["range"])
		for f: Dictionary in foes:
			var d: = (f["pos"] as Vector2).distance_to(b["cell"])
			if d <= best_d:
				best_d = d
				best = f
		if best.is_empty() or float(b["cd"]) > 0.0:
			continue
		b["cd"] = float(b["rate"])
		var from: Vector2 = b["cell"]
		var lead: Vector2 = best["pos"]
		projectiles.append({ "pos": from, "target_pos": lead, "speed": 10.0 if b["proj"] == "arrow" else 7.0,
			"dmg": b["dmg"], "sprite": b["proj"], "side": 1, "unit": best, "splash": float(b.get("splash", 0.0)) })
		events.append({ "type": "tower_shot", "pos": from, "proj": b["proj"] })


func _finish() -> void:
	if finished:
		return
	finished = true
	time_left = maxf(0.0, time_left)
	_update_destruction()
	events.append({ "type": "finished" })



func retreat() -> void:
	time_left = 0.0
	_finish()


func stars() -> int:
	var s: = 0
	if destruction >= 0.5:
		s += 1
	if townhall_destroyed():
		s += 1
	if destruction >= 0.999:
		s += 1
	return s


func survivors() -> Dictionary:
	var out: = { }
	for u: Dictionary in units:
		if u["alive"] and int(u["side"]) == 0 and not u.get("is_hero", false):
			out[u["type"]] = int(out.get(u["type"], 0)) + 1
	for type: String in army:
		if int(army[type]) > 0:
			out[type] = int(out.get(type, 0)) + int(army[type])
	return out


func result() -> Dictionary:
	var node: Dictionary = village.get("node", { })
	var trophy_reward: float = float(GameDB.TARGET_KIND.get(village.get("kind", "barbarian"), { }).get("trophies", 4.0)) * float(village.get("level", 1))
	var looted: = { }
	for key: String in loot:
		if float(loot[key]) >= 1.0:
			looted[key] = floor(float(loot[key]))
	var hero_result: = { "alive": true }
	if not hero_state.is_empty():
		hero_result = { "alive": bool(hero_state.get("alive", false)), "kills": int(stats.get("hero_kills", 0)) }
	return {
		"stars": stars(), "destruction": destruction, "loot": looted, "trophy_reward": int(trophy_reward),
		"survivors": survivors(), "hero": hero_result, "node": node, "kind": village.get("kind", ""),
		"level": int(village.get("level", 1)), "name": TargetGen.target_name(node),
		"kills": stats["kills"], "lost": stats["lost"], "time_used": GameDB.BATTLE_TIME - time_left,
	}


func drain_events() -> Array:
	var out: = events.duplicate()
	events.clear()
	return out
