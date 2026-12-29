extends Node



signal changed
signal notify(text: String, kind: String)
signal report_added(report: Dictionary)
signal celebration(text: String)

const SAVE_PATH: = "user://valdor_save.json"
const SAVE_VERSION: = 3
const HORDE_INTERVAL: = 900.0
const TRAIN_QUEUE_MAX: = 40

var data: Dictionary = { }
var _dirty: = false
var _save_timer: = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not load_game():
		new_game()


func _process(delta: float) -> void:
	if data.is_empty():
		return
	tick(delta)
	_save_timer += delta
	if _save_timer > 4.0:
		_save_timer = 0.0
		if _dirty:
			save_game()




func new_game(player_name: String = "Meu Reino") -> void:
	data = {
		"version": SAVE_VERSION,
		"player": player_name if not player_name.is_empty() else "Meu Reino",
		"res": { "wood": 900, "stone": 900, "food": 900, "gold": 450, "gem": 150 },
		"buildings": [],
		"next_id": 1,
		"queue": [],
		"training": [],
		"army": { },
		"hero": { "level": 1, "xp": 0.0, "alive": true },
		"trophies": 40,
		"xp": 0.0,
		"attacks": 0,
		"wins": 0,
		"stars_total": 0,
		"looted_total": { "wood": 0, "stone": 0, "food": 0, "gold": 0 },
		"reports": [],
		"clan": _new_clan_state(),
		"missions": { },
		"last_tick": now(),
		"horde_next": now() + HORDE_INTERVAL,
		"horde_wave": 0,
		"tutorial_step": 0,
		"leaderboard_seed": randi(),
	}
	_seed_village()
	_refresh_missions(true)
	save_game()
	changed.emit()


func _seed_village() -> void:
	var m: = GameDB.MAP_SIZE
	var c: = int(m / 2)
	_place("townhall", Vector2i(c - 1, c - 1), 1, false)
	_place("farm", Vector2i(c - 4, c + 1), 1, false)
	_place("lumber", Vector2i(c + 2, c - 4), 1, false)
	_place("quarry", Vector2i(c - 5, c - 3), 1, false)
	_place("goldmine", Vector2i(c + 3, c + 2), 1, false)
	_place("storage", Vector2i(c + 2, c - 1), 1, false)
	_place("barracks", Vector2i(c - 4, c - 4), 1, false)
	_place("house", Vector2i(c + 3, c + 5), 1, false)
	data["army"] = { "spearman": 6, "archer": 2 }


func _new_clan_state() -> Dictionary:
	return { "joined": false, "name": "", "members": [], "chat": [], "last_chat": 0.0, "donations": 0 }


func now() -> float:
	return Time.get_unix_time_from_system()


func _place(kind: String, cell: Vector2i, level: int, building: bool) -> int:
	var id: int = data["next_id"]
	data["next_id"] = id + 1
	var b: = {
		"id": id, "kind": kind, "cell": [cell.x, cell.y], "level": level,
		"target_level": level, "building": building, "build_left": 0.0, "build_total": 0.0,
		"pocket": { }, "acc": 0.0,
	}
	if building:
		b["build_left"] = GameDB.build_time(kind, level)
		b["build_total"] = b["build_left"]
		data["queue"].append(id)
	data["buildings"].append(b)
	return id




func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	var caps: = storage_caps()

	for b: Dictionary in data["buildings"]:
		if b.get("building", false):
			b["build_left"] = float(b["build_left"]) - delta
			if float(b["build_left"]) <= 0.0:
				_finish_build(b)
		var rate: = GameDB.prod_rate(b["kind"], int(b["level"]))
		if not rate.is_empty() and not b.get("building", false):
			var cap: = GameDB.pocket_cap(b["kind"], int(b["level"]))
			var pocket: Dictionary = b["pocket"]
			for key: String in rate:
				var have: = float(pocket.get(key, 0.0))
				if have < cap:
					pocket[key] = minf(cap, have + float(rate[key]) * delta)
	_tick_training(delta)
	data["last_tick"] = now()
	_dirty = true
	changed.emit()


func _finish_build(b: Dictionary) -> void:
	var kind: String = b["kind"]
	var target: int = int(b.get("target_level", b["level"]))
	var was_new: = int(b["level"]) <= 0
	b["level"] = target
	b["building"] = false
	b["build_left"] = 0.0
	data["queue"].erase(b["id"])
	var label: = GameDB.building(kind)["name"] as String
	if was_new:
		notify.emit("%s construída!" % label, "good")
	else:
		notify.emit("%s melhorada para o nível %d!" % [label, target], "good")
	_add_xp(12.0 * target)
	mission_event("build", 1)
	_dirty = true


func _tick_training(delta: float) -> void:
	var queue: Array = data["training"]
	if queue.is_empty():
		return
	var first: Dictionary = queue[0]
	first["left"] = float(first.get("left", 0.0)) - delta
	if float(first["left"]) > 0.0:
		return
	queue.pop_front()
	var army: Dictionary = data["army"]
	army[first["type"]] = int(army.get(first["type"], 0)) + 1
	mission_event("train", 1)
	if not queue.is_empty():
		var nxt: Dictionary = queue[0]
		nxt["left"] = nxt["total"]
	_dirty = true




func buildings() -> Array:
	return data["buildings"]


func building_by_id(id: int) -> Dictionary:
	for b: Dictionary in data["buildings"]:
		if int(b["id"]) == id:
			return b
	return { }


func townhall_level() -> int:
	for b: Dictionary in data["buildings"]:
		if b["kind"] == "townhall":
			return int(b["level"]) if not b.get("building", false) else 0
	return 0


func max_level_of(kind: String) -> int:
	var best: = 0
	for b: Dictionary in data["buildings"]:
		if b["kind"] == kind and not b.get("building", false):
			best = maxi(best, int(b["level"]))
	return best


func count_of(kind: String) -> int:
	var n: = 0
	for b: Dictionary in data["buildings"]:
		if b["kind"] == kind:
			n += 1
	return n


func house_pop() -> int:
	var p: = 0
	for b: Dictionary in data["buildings"]:
		if b["kind"] == "house" and not b.get("building", false):
			p += 6 * int(b["level"])
	return p


func army_cap() -> int:
	return GameDB.army_cap(townhall_level(), max_level_of("barracks"), house_pop())


func population_cap() -> int:
	return GameDB.population_cap(townhall_level(), house_pop())


func used_pop() -> int:
	var used: = 0
	for type: String in data["army"]:
		used += int(data["army"][type]) * int(GameDB.T.get(type, { }).get("pop", 1))
	for item: Dictionary in data["training"]:
		used += int(GameDB.T.get(item["type"], { }).get("pop", 1))
	return used


func army_total() -> int:
	var n: = 0
	for type: String in data["army"]:
		n += int(data["army"][type])
	return n


func res(key: String) -> float:
	return float(data["res"].get(key, 0.0))


func storage_caps() -> Dictionary:
	var out: = { }
	for key: String in GameDB.RESOURCES:
		out[key] = 1500.0
	for b: Dictionary in data["buildings"]:
		if b["kind"] == "storage" and not b.get("building", false):
			var cap: = GameDB.storage_cap(int(b["level"]), 1)
			for key: String in out:
				out[key] = float(out[key]) + cap
	return out


func can_afford(cost: Dictionary, with_gems: bool = false) -> bool:
	for key: String in cost:
		if key == "gem":
			if not with_gems:
				continue
		if res(key) + 0.001 < float(cost[key]):
			return false
	return true


func _spend(cost: Dictionary) -> void:
	for key: String in cost:
		data["res"][key] = maxf(0.0, res(key) - float(cost[key]))


func _gain(key: String, amount: float) -> void:
	var caps: = storage_caps()
	var cap: = float(caps.get(key, 1500.0))
	if key == "gem":
		cap = 1000000000000.0
	data["res"][key] = minf(cap, res(key) + amount)


func player_level() -> int:
	return 1 + int(sqrt(float(data["xp"]) / 45.0))


func xp_progress() -> float:
	var lvl: = player_level()
	var base: = pow(float(lvl - 1), 2) * 45.0
	var nxt: = pow(float(lvl), 2) * 45.0
	return clampf((float(data["xp"]) - base) / maxf(1.0, nxt - base), 0.0, 1.0)


func _add_xp(amount: float) -> void:
	var before: = player_level()
	data["xp"] = float(data["xp"]) + amount
	var after: = player_level()
	if after > before:
		notify.emit("Você alcançou o nível %d!" % after, "level")
		celebration.emit("NÍVEL %d!" % after)




func footprint(kind: String, cell: Vector2i) -> Rect2i:
	var s: = GameDB.size_of(kind)
	return Rect2i(cell, Vector2i(s, s))


func cells_free(rect: Rect2i, ignore_id: int = -1) -> bool:
	if rect.position.x < 0 or rect.position.y < 0:
		return false
	if rect.end.x > GameDB.MAP_SIZE or rect.end.y > GameDB.MAP_SIZE:
		return false
	for b: Dictionary in data["buildings"]:
		if int(b["id"]) == ignore_id:
			continue
		var other: = footprint(b["kind"], Vector2i(b["cell"][0], b["cell"][1]))
		if other.intersects(rect):
			return false
	return true



func check_place(kind: String, cell: Vector2i, ignore_id: int = -1) -> String:
	var rect: = footprint(kind, cell)
	if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > GameDB.MAP_SIZE or rect.end.y > GameDB.MAP_SIZE:
		return "Fora dos limites do reino"
	if not cells_free(rect, ignore_id):
		return "Espaço ocupado"
	return ""


func requirement_error(kind: String, level: int) -> String:
	var b: = GameDB.building(kind)
	var req: Dictionary = b.get("req", { })
	for key: String in req:
		var need: = int(req[key])
		var have: = townhall_level() if key == "townhall" else max_level_of(key)
		if have < need:
			return "Requer %s nível %d" % [GameDB.building(key)["name"], need]
	if kind != "townhall" and level > 1 and level > townhall_level() and townhall_level() > 0:
		return "Requer Prefeitura nível %d" % level
	if kind == "townhall" and level > 2:
		pass
	return ""


func count_error(kind: String) -> String:
	var limit: = GameDB.max_count(kind, maxi(1, townhall_level()))
	if count_of(kind) >= limit:
		if GameDB.is_flat(kind):
			return "Limite de muralhas atingido"
		return "Limite: %d %s" % [limit, GameDB.building(kind)["name"]]
	return ""


func builders_busy() -> int:
	return data["queue"].size()


func builder_limit() -> int:
	return 2 + int(townhall_level() / 4.0)


func build(kind: String, cell: Vector2i) -> String:
	var place_err: = check_place(kind, cell)
	if not place_err.is_empty():
		return place_err
	var count_err: = count_error(kind)
	if not count_err.is_empty():
		return count_err
	var req_err: = requirement_error(kind, 1)
	if not req_err.is_empty():
		return req_err
	if data["queue"].size() >= builder_limit():
		return "Construtores ocupados"
	var cost: = GameDB.build_cost(kind, 1)
	if not can_afford(cost):
		return "Recursos insuficientes"
	_spend(cost)
	var id: = _place(kind, cell, 0, true)
	data["buildings"][data["buildings"].size() - 1]["target_level"] = 1

	mission_event("spend", 1)
	notify.emit("Construção iniciada: %s" % GameDB.building(kind)["name"], "info")
	_dirty = true
	changed.emit()
	return ""


func upgrade_cost(id: int) -> Dictionary:
	var b: = building_by_id(id)
	if b.is_empty():
		return { }
	return GameDB.build_cost(b["kind"], int(b["level"]) + 1)


func upgrade(id: int) -> String:
	var b: = building_by_id(id)
	if b.is_empty():
		return "Construção não encontrada"
	if b.get("building", false):
		return "Já está em construção"
	var lvl: = int(b["level"]) + 1
	var bd: = GameDB.building(b["kind"])
	if lvl > int(bd["max_level"]):
		return "Nível máximo atingido"
	var req_err: = requirement_error(b["kind"], lvl)
	if not req_err.is_empty():
		return req_err
	if data["queue"].size() >= builder_limit():
		return "Construtores ocupados"
	var cost: = GameDB.build_cost(b["kind"], lvl)
	if not can_afford(cost):
		return "Recursos insuficientes"
	_spend(cost)
	b["building"] = true
	b["target_level"] = lvl
	b["build_total"] = GameDB.build_time(b["kind"], lvl)
	b["build_left"] = b["build_total"]
	data["queue"].append(b["id"])
	notify.emit("Melhoria iniciada: %s" % bd["name"], "info")
	_dirty = true
	changed.emit()
	return ""


func gem_cost_for(id: int) -> int:
	var b: = building_by_id(id)
	if b.is_empty():
		return 0
	return GameDB.gem_cost(float(b.get("build_left", 0.0)))


func accelerate(id: int, free: bool = false) -> String:
	var b: = building_by_id(id)
	if b.is_empty() or not b.get("building", false):
		return "Nada para acelerar"
	var price: = GameDB.gem_cost(float(b["build_left"]))
	if not free:
		if res("gem") < price:
			return "Gemas insuficientes"
		data["res"]["gem"] = res("gem") - price
	b["build_left"] = 0.0
	_finish_build(b)
	changed.emit()
	return ""


func sell(id: int) -> String:
	var b: = building_by_id(id)
	if b.is_empty():
		return "Não encontrado"
	if b["kind"] == "townhall":
		return "A Prefeitura não pode ser vendida"
	var refund: = { }
	for key: String in GameDB.build_cost(b["kind"], maxi(1, int(b["level"]))):
		refund[key] = int(float(GameDB.build_cost(b["kind"], maxi(1, int(b["level"])))[key]) * 0.5)
	data["queue"].erase(b["id"])
	data["buildings"].erase(b)
	for key: String in refund:
		_gain(key, float(refund[key]))
	notify.emit("%s demolida. Devolvemos metade dos recursos." % GameDB.building(b["kind"])["name"], "info")
	_dirty = true
	changed.emit()
	return ""


func move(id: int, cell: Vector2i) -> String:
	var b: = building_by_id(id)
	if b.is_empty():
		return "Não encontrado"
	var err: = check_place(b["kind"], cell, id)
	if not err.is_empty():
		return err
	b["cell"] = [cell.x, cell.y]
	_dirty = true
	changed.emit()
	return ""


func collect(id: int) -> Dictionary:
	var b: = building_by_id(id)
	if b.is_empty():
		return { }
	var pocket: Dictionary = b.get("pocket", { })
	var gained: = { }
	for key: String in pocket:
		var amount: float = floor(float(pocket[key]))
		if amount >= 1.0:
			_gain(key, amount)
			gained[key] = amount
			pocket[key] = float(pocket[key]) - amount
	if not gained.is_empty():
		var total: = 0.0
		for key: String in gained:
			total += float(gained[key])
		mission_event("collect", int(total / 20.0))
		_dirty = true
		changed.emit()
	return gained


func collect_all() -> Dictionary:
	var total: = { }
	for b: Dictionary in data["buildings"]:
		var g: = collect(b["id"])
		for key: String in g:
			total[key] = float(total.get(key, 0.0)) + float(g[key])
	return total


func pocket_of(b: Dictionary) -> float:
	var s: = 0.0
	for key: String in b.get("pocket", { }):
		s += float(b["pocket"][key])
	return s




func troop_unlocked(type: String) -> bool:
	var req: Dictionary = GameDB.T[type].get("req", { })
	for key: String in req:
		if max_level_of(key) < int(req[key]):
			return false
	return true


func train(type: String) -> String:
	if not troop_unlocked(type):
		var req: Dictionary = GameDB.T[type].get("req", { })
		for key: String in req:
			return "Requer %s nível %d" % [GameDB.building(key)["name"], req[key]]
		return "Bloqueado"
	var t: Dictionary = GameDB.T[type]
	if data["training"].size() >= TRAIN_QUEUE_MAX:
		return "Fila de treino cheia"
	if used_pop() + int(t["pop"]) > army_cap():
		return "Exército cheio"
	if not can_afford(t["cost"]):
		return "Recursos insuficientes"
	_spend(t["cost"])
	var time: = training_time(type)
	var item: = { "type": type, "total": time, "left": time }
	data["training"].append(item)
	if data["training"].size() == 1:
		item["left"] = time
	else:
		item["left"] = time + _queue_remaining_before(data["training"].size() - 1)
	_dirty = true
	changed.emit()
	return ""


func _queue_remaining_before(index: int) -> float:
	var s: = 0.0
	for i in range(index):
		s += float(data["training"][i]["total"])
	return s


func training_time(type: String) -> float:
	var base: = float(GameDB.T[type]["time"])
	return round(base / GameDB.troop_speed_mult(maxi(1, max_level_of("barracks"))))


func cancel_train() -> String:
	if data["training"].is_empty():
		return "Nada para cancelar"
	var item: Dictionary = data["training"].pop_back()
	var cost: Dictionary = GameDB.T[item["type"]]["cost"]
	for key: String in cost:
		data["res"][key] = res(key) + float(cost[key])
	_dirty = true
	changed.emit()
	return ""


func training_left_seconds() -> float:
	return float(data["training"][0]["left"]) if not data["training"].is_empty() else 0.0




func temple_level() -> int:
	return max_level_of("temple")


func hero_max_level() -> int:
	return maxi(1, temple_level() * 3)


func hero_stats() -> Dictionary:
	var lvl: = int(data["hero"]["level"])
	var bonus: = GameDB.troop_power_bonus(max_level_of("academy"), max_level_of("forge"))
	return {
		"hp": (GameDB.HERO["hp"] + GameDB.HERO["hp_per_level"] * float(lvl - 1)) * bonus,
		"dmg": (GameDB.HERO["dmg"] + GameDB.HERO["dmg_per_level"] * float(lvl - 1)) * bonus,
	}


func hero_xp_next() -> float:
	return float(GameDB.HERO["xp_next"]) * float(int(data["hero"]["level"])) * 0.8


func train_hero() -> String:
	if temple_level() < 1:
		return "Requer Templo nível 1"
	if bool(data["hero"].get("alive", true)):
		return "O Herói está saudável"
	if not can_afford(GameDB.HERO["train_cost"]):
		return "Ouro insuficiente"
	_spend(GameDB.HERO["train_cost"])
	data["hero"]["alive"] = true
	notify.emit("%s retornou à batalha!" % GameDB.HERO["name"], "level")
	_dirty = true
	changed.emit()
	return ""




func defense_power() -> float:
	var power: = 0.0
	for b: Dictionary in data["buildings"]:
		if b.get("building", false):
			continue
		var bd: = GameDB.building(b["kind"])
		var d: Dictionary = bd.get("def", { })
		if d.has("dmg"):
			power += float(d["dmg"]) * float(d["rate"]) * float(b["level"]) * 4.0
		elif d.has("hp"):
			power += float(d["hp"]) * float(b["level"]) * 0.08
		if b["kind"] == "townhall":
			power += 15.0 * float(b["level"])
	var bonus: = GameDB.troop_power_bonus(max_level_of("academy"), max_level_of("forge"))
	for type: String in data["army"]:
		var t: Dictionary = GameDB.T[type]
		power += (float(t["hp"]) * 0.25 + float(t["dmg"]) * 3.0) * float(data["army"][type]) * bonus
	if temple_level() > 0:
		var hstats: Dictionary = hero_stats()
		power += float(hstats["dmg"]) * 4.0
	return power


func horde_force() -> float:
	return 55.0 + 45.0 * float(maxi(1, townhall_level())) + 30.0 * float(data["horde_wave"])


func check_horde(t: float) -> void:
	if t < float(data["horde_next"]):
		return
	data["horde_next"] = t + HORDE_INTERVAL
	data["horde_wave"] = int(data["horde_wave"]) + 1
	var wave: = int(data["horde_wave"])
	var force: = horde_force()
	var defense: = defense_power()
	var won: = defense >= force
	var report: = { "kind": "defense", "time": t, "wave": wave, "won": won, "force": force, "defense": defense, "loot": { } }
	if won:
		_add_xp(25.0)
		_gain("gem", 5.0)
		report["text"] = "A horda bárbara atacou seu reino e foi repelida! Suas defesas resistiram."
		_add_report(report)
		notify.emit("Horda repelida! +5 gemas", "good")
	else:
		var ratio: = clampf((force - defense) / maxf(1.0, force), 0.15, 0.55)
		var loot: = { }
		for key: String in GameDB.RESOURCES:
			var lost: float = floor(res(key) * ratio)
			if lost >= 1.0:
				data["res"][key] = res(key) - lost
				loot[key] = lost
		report["loot"] = loot
		report["text"] = "A horda bárbara (onda %d) saqueou seu reino! Fortaleça suas torres e muralhas." % wave
		_add_report(report)
		notify.emit("Seu reino foi saqueado pela horda!", "bad")
	_save_dirty()


func finish_horde(won: bool, loot: Dictionary) -> void:
	data["horde_next"] = now() + HORDE_INTERVAL
	data["horde_wave"] = int(data["horde_wave"]) + 1
	var wave := int(data["horde_wave"])
	var report := { "kind": "defense", "time": now(), "wave": wave, "won": won, "force": 0.0, "defense": defense_power(), "loot": loot }
	if won:
		_add_xp(25.0 + 5.0 * float(wave))
		_gain("gem", 5.0)
		_gain("gold", 60.0 + 20.0 * float(wave))
		report["text"] = "Seu exército derrotou a horda! +5 gemas e +%d de ouro." % int(60.0 + 20.0 * float(wave))
		notify.emit("Horda derrotada! +5 gemas e ouro", "good")
	else:
		report["text"] = "A horda fugiu com parte dos seus recursos. Treine tropas e construa torres!"
		notify.emit("A horda fugiu com recursos do reino!", "bad")
	_add_report(report)
	save_game()


func steal(amount: float) -> Dictionary:
	var key: String = GameDB.RESOURCES[randi() % GameDB.RESOURCES.size()]
	var got: float = floor(minf(amount, res(key) * 0.05))
	if got < 1.0:
		return { }
	data["res"][key] = res(key) - got
	_dirty = true
	return { key: got }


func add_pocket(id: int, key: String, amount: float) -> void:
	var b := building_by_id(id)
	if b.is_empty() or b.get("building", false):
		return
	var cap := GameDB.pocket_cap(b["kind"], int(b["level"]))
	var pocket: Dictionary = b["pocket"]
	pocket[key] = maxf(float(pocket.get(key, 0.0)), minf(cap, float(pocket.get(key, 0.0)) + amount))
	_dirty = true


func ensure_nature() -> void:
	if data.has("nature") and not (data["nature"] as Array).is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data.get("leaderboard_seed", 7))
	var list: Array = []
	var used: Dictionary = { }
	var m := GameDB.MAP_SIZE
	var tries := 0
	while list.size() < 58 and tries < 4000:
		tries += 1
		var c := Vector2i(rng.randi_range(0, m - 1), rng.randi_range(0, m - 1))
		var d := Vector2(c).distance_to(Vector2(m, m) * 0.5)
		if used.has(c) or d < 6.0 or rng.randf() > (d - 5.0) / 6.0:
			continue
		if not cells_free(Rect2i(c, Vector2i.ONE)):
			continue
		used[c] = true
		list.append({ "c": [c.x, c.y], "k": "rock" if list.size() % 5 == 4 else "tree", "v": rng.randi_range(0, 11), "r": 0.0 })
	data["nature"] = list
	_dirty = true


func nature_ready(i: int) -> bool:
	return float(data["nature"][i].get("r", 0.0)) <= now()


## Corta a arvore ou quebra a pedra. So rende na hora quando foi o jogador que mandou.
func harvest(i: int, reward: bool) -> Dictionary:
	var n: Dictionary = data["nature"][i]
	var tree: bool = str(n["k"]) == "tree"
	n["r"] = now() + (150.0 if tree else 240.0)
	_dirty = true
	if not reward:
		return { }
	var key := "wood" if tree else "stone"
	var amount := float(int((35.0 if tree else 30.0) * (1.0 + 0.2 * float(maxi(0, townhall_level() - 1)))))
	_gain(key, amount)
	mission_event("collect", 1)
	return { key: amount }


func seconds_to_horde() -> float:
	return maxf(0.0, float(data["horde_next"]) - now())




func _add_report(report: Dictionary) -> void:
	var reports: Array = data["reports"]
	reports.push_front(report)
	while reports.size() > 30:
		reports.pop_back()
	_dirty = true
	report_added.emit(report)
	changed.emit()


func add_battle_report(report: Dictionary) -> void:
	_add_report(report)




func on_battle_end(result: Dictionary) -> Dictionary:
	data["attacks"] = int(data["attacks"]) + 1
	var stars: = int(result.get("stars", 0))
	var summary: = { "stars": stars, "loot": { }, "trophies": 0, "hero_xp": 0.0, "level_up": false }

	var army: Dictionary = data["army"]
	var survivors: Dictionary = result.get("survivors", { })
	for type: String in GameDB.T:
		var remaining: = int(survivors.get(type, 0))
		if remaining > 0:
			army[type] = remaining
		else:
			army.erase(type)

	var loot: Dictionary = result.get("loot", { })
	for key: String in loot:
		if res(key) < storage_caps().get(key, 0.0):
			var before: = res(key)
			_gain(key, float(loot[key]))
			summary["loot"][key] = res(key) - before
			data["looted_total"][key] = int(data["looted_total"].get(key, 0)) + int(res(key) - before)

	var delta: = 0
	if stars > 0:
		delta = int(result.get("trophy_reward", 5)) + (stars - 1) * 2
		data["wins"] = int(data["wins"]) + 1
	else:
		delta = - maxi(1, int(float(result.get("trophy_reward", 5)) * 0.4))
	data["trophies"] = maxi(0, int(data["trophies"]) + delta)
	summary["trophies"] = delta
	data["stars_total"] = int(data["stars_total"]) + stars

	var xp: = 20.0 + 30.0 * float(stars) + float(int(result.get("destruction", 0))) * 0.4
	_add_xp(xp)

	if result.has("hero") and result["hero"].get("alive", true):
		var hero: Dictionary = data["hero"]
		if bool(hero.get("alive", true)):
			var hxp: = 15.0 + 25.0 * float(stars) + float(result["hero"].get("kills", 0)) * 3.0
			summary["hero_xp"] = hxp
			hero["xp"] = float(hero["xp"]) + hxp
			while float(hero["xp"]) >= hero_xp_next() and int(hero["level"]) < hero_max_level():
				hero["xp"] = float(hero["xp"]) - hero_xp_next()
				hero["level"] = int(hero["level"]) + 1
				summary["level_up"] = true
				notify.emit("%s chegou ao nível %d!" % [GameDB.HERO["name"], int(hero["level"])], "level")
	elif result.has("hero"):
		data["hero"]["alive"] = false

	mission_event("attack", 1)
	if stars >= 2:
		mission_event("stars2", 1)
	if stars >= 3:
		mission_event("stars3", 1)
	var loot_total: = 0.0
	for key: String in summary["loot"]:
		loot_total += float(summary["loot"][key])
	mission_event("loot", int(loot_total / 100.0))
	_dirty = true
	save_game()
	changed.emit()
	return summary


func my_army() -> Dictionary:
	return data["army"]




func _refresh_missions(force: bool = false) -> void:
	var t: = now()
	var day: = int(t / 86400.0)
	var missions: Dictionary = data.get("missions", { })
	if not force and int(missions.get("day", -1)) == day:
		return
	var pool: = [
		{ "id": "attack", "text": "Ataque 2 aldeias", "goal": 2, "reward": { "gem": 20, "gold": 200 }, "icon": "army" },
		{ "id": "train", "text": "Treine 15 tropas", "goal": 15, "reward": { "gem": 20, "food": 300 }, "icon": "build" },
		{ "id": "build", "text": "Conclua 2 construções", "goal": 2, "reward": { "gem": 25, "wood": 300 }, "icon": "build" },
		{ "id": "collect", "text": "Colete 40 lotes de recursos", "goal": 40, "reward": { "gem": 15, "stone": 250 }, "icon": "map" },
		{ "id": "loot", "text": "Saqueie 5.000 recursos", "goal": 50, "reward": { "gem": 30, "gold": 400 }, "icon": "trophy" },
		{ "id": "stars2", "text": "Faça 3 ataques com 2 estrelas", "goal": 3, "reward": { "gem": 30 }, "icon": "rank" },
		{ "id": "stars3", "text": "Destrua uma aldeia por completo", "goal": 1, "reward": { "gem": 40 }, "icon": "rank" },
		{ "id": "spend", "text": "Inicie 3 construções", "goal": 3, "reward": { "gem": 15, "gold": 200 }, "icon": "build" },
	]
	var rng: = RandomNumberGenerator.new()
	rng.seed = day * 7919 + 17
	var picks: Array = []
	while picks.size() < 3:
		var i: = rng.randi_range(0, pool.size() - 1)
		if not picks.has(i):
			picks.append(i)
	var list: Array = []
	for i: int in picks:
		var m: Dictionary = (pool[i] as Dictionary).duplicate(true)
		m["progress"] = 0
		m["claimed"] = false
		list.append(m)
	data["missions"] = { "day": day, "list": list }
	_dirty = true


func missions() -> Array:
	_refresh_missions()
	return data["missions"]["list"]


func mission_event(id: String, amount: int) -> void:
	_refresh_missions()
	for m: Dictionary in data["missions"]["list"]:
		if m["id"] == id and not m["claimed"]:
			m["progress"] = mini(int(m["goal"]), int(m["progress"]) + amount)


func claim_mission(index: int) -> String:
	var list: = missions()
	if index < 0 or index >= list.size():
		return "Missão inválida"
	var m: Dictionary = list[index]
	if m["claimed"]:
		return "Missão já resgatada"
	if int(m["progress"]) < int(m["goal"]):
		return "Missão incompleta"
	m["claimed"] = true
	var reward: Dictionary = m["reward"]
	for key: String in reward:
		_gain(key, float(reward[key]))
	notify.emit("Missão concluída: %s" % m["text"], "good")
	_dirty = true
	changed.emit()
	return ""




func clan() -> Dictionary:
	return data["clan"]


func join_clan() -> void:
	var clan: Dictionary = data["clan"]
	var rng: = RandomNumberGenerator.new()
	rng.seed = int(data["leaderboard_seed"])
	clan["joined"] = true
	clan["name"] = GameDB.CLAN_NAMES[rng.randi_range(0, GameDB.CLAN_NAMES.size() - 1)]
	var members: Array = []
	members.append({ "name": data["player"], "trophies": data["trophies"], "role": "Fundador", "level": player_level(), "me": true })
	for i in range(19):
		var nm: = GameDB.PLAYER_NAMES[rng.randi_range(0, GameDB.PLAYER_NAMES.size() - 1)] + " " + str(rng.randi_range(10, 99))
		members.append({ "name": nm, "trophies": rng.randi_range(20, 1800), "role": "Membro" if i > 3 else "Elder", "level": rng.randi_range(2, 22), "me": false })
	clan["members"] = members
	clan["chat"] = []
	_clan_chat(clan, "Lorde Vaelin", "Bem-vindo ao clã, %s! Juntos vamos dominar Valdor!" % data["player"])
	_clan_chat(clan, "Rowena 42", "Que bom ter um novo guerreiro. Peça reforço que a gente manda tropas!")
	notify.emit("Você entrou no clã %s!" % clan["name"], "good")
	_dirty = true
	changed.emit()


func _clan_chat(clan: Dictionary, author: String, text: String) -> void:
	var chat: Array = clan.get("chat", [])
	chat.append({ "author": author, "text": text, "time": now() })
	while chat.size() > 60:
		chat.pop_front()
	clan["chat"] = chat
	clan["last_chat"] = now()


func send_clan_message(text: String) -> void:
	var clan: Dictionary = data["clan"]
	if not clan.get("joined", false):
		return
	text = text.strip_edges()
	if text.is_empty():
		return
	if text.length() > 120:
		text = text.substr(0, 120)
	_clan_chat(clan, data["player"], text)
	_dirty = true
	changed.emit()


func maybe_clan_chatter(delta: float) -> void:
	var clan: Dictionary = data["clan"]
	if not clan.get("joined", false):
		return
	if now() - float(clan.get("last_chat", 0.0)) < 25.0 + randf() * 20.0:
		return
	var lines: = [
		"Alguém viu um lorde rico perto do oásis?",
		"Estou juntando tropas para a horda da noite.",
		"Mais alguém melhorando a Prefeitura?",
		"Recompensas de missão estão ótimas hoje!",
		"Cavaleiros + catapultas = vitória garantida!",
		"Vou atacar o acampamento bárbaro nível 5, me desejem sorte.",
		"Quem tem armazém nível 5 já? Preciso de ouro!",
		"O rei Aldric está com fome de batalha!",
	]
	var author: String = GameDB.PLAYER_NAMES[randi() % GameDB.PLAYER_NAMES.size()] + " " + str(randi_range(10, 99))
	_clan_chat(clan, author, lines[randi() % lines.size()])
	changed.emit()


func request_reinforcements() -> String:
	var clan: Dictionary = data["clan"]
	if not clan.get("joined", false):
		return "Entre em um clã primeiro"
	if res("gem") < 10:
		return "Doações exigem 10 gemas"
	data["res"]["gem"] = res("gem") - 10
	var army: Dictionary = data["army"]
	var given: = 0
	var cap: = army_cap() - used_pop()
	var donations: = [["spearman", 6], ["archer", 4], ["knight", 2], ["barbarian", 4]]
	for pair: Array in donations:
		var type: String = pair[0]
		var n: int = mini(int(pair[1]), cap)
		if n <= 0:
			break
		army[type] = int(army.get(type, 0)) + n
		cap -= n
		given += n
	clan["donations"] = int(clan.get("donations", 0)) + given
	_clan_chat(clan, "Rowena 42", "Enviando tropas para %s! Boa batalha!" % data["player"])
	_dirty = true
	changed.emit()
	return "%d tropas recebidas do clã" % given




func leaderboard() -> Array:
	var rng: = RandomNumberGenerator.new()
	rng.seed = int(data["leaderboard_seed"])
	var entries: Array = []
	for i in range(39):
		var nm: String = GameDB.PLAYER_NAMES[rng.randi_range(0, GameDB.PLAYER_NAMES.size() - 1)]
		entries.append({ "name": nm + " de " + GameDB.CLAN_NAMES[rng.randi_range(0, 2)], "trophies": 3000 - i * 62 + rng.randi_range(-40, 40), "me": false })
	entries.append({ "name": data["player"], "trophies": int(data["trophies"]), "me": true })
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["trophies"]) > int(b["trophies"]))
	return entries




func _save_dirty() -> void:
	_dirty = true


func save_game() -> void:
	if data.is_empty():
		return
	data["last_tick"] = now()
	var f: = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	_dirty = false


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f: = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary) or not (parsed as Dictionary).has("buildings"):
		return false
	data = parsed
	_migrate()
	var elapsed: = clampf(now() - float(data.get("last_tick", now())), 0.0, 86400.0)
	if elapsed > 1.0:
		_simulate_offline(elapsed)
	return true


func _migrate() -> void:
	var defaults: = { "gem": 0, "xp": 0.0, "attacks": 0, "wins": 0, "stars_total": 0, "horde_wave": 0, "tutorial_step": 0,
		"leaderboard_seed": randi(), "looted_total": { }, "reports": [], "missions": { }, "clan": _new_clan_state(),
		"hero": { "level": 1, "xp": 0.0, "alive": true }, "training": [], "queue": [], "army": { } }
	for key: String in defaults:
		if not data.has(key):
			data[key] = defaults[key]
	data["version"] = SAVE_VERSION


func _simulate_offline(elapsed: float) -> void:

	var remaining: = elapsed
	while remaining > 0.0:
		var step: = minf(remaining, 5.0)
		tick(step)
		remaining -= step

	# No maximo uma horda enquanto o jogador esta fora.
	if elapsed > 1800.0:
		check_horde(now())
	var minutes: = int(elapsed / 60.0)
	if minutes >= 1:
		notify.emit("Enquanto você estava fora, seu reino produziu recursos por %s." % GameDB.format_time(elapsed), "info")
	save_game()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func reset() -> void:
	data = { }
	new_game()


func tutorial_step() -> int:
	return int(data.get("tutorial_step", 0))


func set_tutorial_step(step: int) -> void:
	data["tutorial_step"] = step
	_dirty = true
