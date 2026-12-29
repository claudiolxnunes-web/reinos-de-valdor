extends Node
## Vida da vila: arvores e pedras, trabalhadores, soldados e a horda ao vivo.

signal raid_started(total: int)
signal raid_ended(won: bool)

const TREE_TIME := 3.0
const ROCK_TIME := 4.0
const RAID_TIME := 80.0
const SOLDIERS_PER_TYPE := 8

var view: IsoView
var astar := AStarGrid2D.new()
var props: Array = []
var workers: Array = []
var soldiers: Array = []
var raiders: Array = []
var shots: Array = []
var jobs: Array = []
var fx: FxDrawer
var raid_on := false
var raid_left := 0.0
var raid_loot: Dictionary = { }
var raid_total := 0
var _spawn_queue := 0
var _spawn_t := 0.0
var _spawn_side := 0
var _tower_cd: Dictionary = { }
var _army_sig := ""
var _build_sig := ""
var _t := 0.0
var _slow := 0.0


func _ready() -> void:
	Kingdom.ensure_nature()
	fx = FxDrawer.new()
	fx.life = self
	fx.z_index = 20
	view.world_root.add_child(fx)
	var list: Array = Kingdom.data["nature"]
	for i in range(list.size()):
		var p := Prop.new()
		p.index = i
		var c := Vector2(float(list[i]["c"][0]) + 0.5, float(list[i]["c"][1]) + 0.5)
		p.cell = c
		p.kind = str(list[i]["k"])
		p.seed_v = int(list[i].get("v", 0))
		p.position = IsoProjection.project(c)
		view.world_root.add_child(p)
		props.append(p)
	_refresh(true)


func _refresh(force: bool = false) -> void:
	var sig := PackedStringArray()
	for b: Dictionary in Kingdom.buildings():
		sig.append("%d%s%s%d%s" % [int(b["id"]), b["kind"], str(b["cell"]), int(b["level"]), "b" if b["building"] else ""])
	var s := "|".join(sig)
	if s != _build_sig or force:
		_build_sig = s
		_rebuild_paths()
		_sync_workers()
	var a := JSON.stringify(Kingdom.my_army()) + str(_hero_here())
	if (a != _army_sig or force) and not raid_on:
		_army_sig = a
		_sync_soldiers()


func _rebuild_paths() -> void:
	astar.region = Rect2i(0, 0, GameDB.MAP_SIZE, GameDB.MAP_SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for b: Dictionary in Kingdom.buildings():
		var size := GameDB.size_of(b["kind"])
		astar.fill_solid_region(Rect2i(int(b["cell"][0]), int(b["cell"][1]), size, size), true)


func _free_near(c: Vector2i) -> Vector2i:
	var m := GameDB.MAP_SIZE - 1
	c = Vector2i(clampi(c.x, 0, m), clampi(c.y, 0, m))
	for r in range(0, 8):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := c + Vector2i(x, y)
				if q.x >= 0 and q.y >= 0 and q.x <= m and q.y <= m and not astar.is_point_solid(q):
					return q
	return c


func path_to(from: Vector2, to: Vector2) -> Array:
	var a := _free_near(Vector2i(from.floor()))
	var b := _free_near(Vector2i(to.floor()))
	var out: Array = []
	for p: Vector2i in astar.get_id_path(a, b, true):
		out.append(Vector2(p) + Vector2(0.5, 0.5))
	if out.size() > 1:
		out.pop_front()
	return out


func _door(b: Dictionary) -> Vector2:
	var s := GameDB.size_of(b["kind"])
	return Vector2(_free_near(Vector2i(int(b["cell"][0]) + int(s / 2.0), int(b["cell"][1]) + s))) + Vector2(0.5, 0.5)


func _center(b: Dictionary) -> Vector2:
	var s := float(GameDB.size_of(b["kind"]))
	return Vector2(float(b["cell"][0]) + s * 0.5, float(b["cell"][1]) + s * 0.5)


func _find(kind: String) -> Dictionary:
	for b: Dictionary in Kingdom.buildings():
		if b["kind"] == kind and int(b["level"]) > 0:
			return b
	return { }


# ---------------------------------------------------------------- trabalhadores
func _sync_workers() -> void:
	var want: Dictionary = { }
	var th := _find("townhall")
	if not th.is_empty():
		for i in range(2 + int(Kingdom.townhall_level() / 3.0)):
			want["v%d" % i] = ["villager", int(th["id"])]
	for b: Dictionary in Kingdom.buildings():
		if int(b["level"]) <= 0:
			continue
		var role := ""
		match b["kind"]:
			"lumber": role = "lumber"
			"quarry": role = "quarry"
			"goldmine": role = "gold"
			"farm": role = "farm"
		if role != "":
			for i in range(1 + int(int(b["level"]) / 3.0)):
				want["%s%d_%d" % [role, int(b["id"]), i]] = [role, int(b["id"])]
	for i in range(workers.size() - 1, -1, -1):
		var w: Worker = workers[i]
		if not want.has(w.key):
			_drop_target(w)
			if w.job >= 0:
				jobs.push_front(w.job)
			w.queue_free()
			workers.remove_at(i)
		else:
			want.erase(w.key)
	for key: String in want:
		var home := Kingdom.building_by_id(int(want[key][1]))
		var w := Worker.new()
		w.key = key
		w.role = str(want[key][0])
		w.home = int(want[key][1])
		w.cell = _door(home) + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		w.wait = randf_range(0.2, 3.0)
		w.position = IsoProjection.project(w.cell)
		view.world_root.add_child(w)
		workers.append(w)


func _drop_target(w: Worker) -> void:
	if w.target >= 0 and w.target < props.size():
		(props[w.target] as Prop).busy = false
	w.target = -1


func prop_ready(i: int) -> bool:
	return i >= 0 and i < props.size() and (props[i] as Prop).visible and Kingdom.nature_ready(i)


## Toque do jogador numa arvore ou pedra. Devolve true se acertou alguma.
func tap(world: Vector2) -> bool:
	var p := IsoProjection.project(world)
	var best := -1
	var best_y := -INF
	for i in range(props.size()):
		var n: Prop = props[i]
		if not n.visible or not Kingdom.nature_ready(i):
			continue
		var r := Rect2(n.position + Vector2(-30, -84), Vector2(60, 96)) if n.kind == "tree" else Rect2(n.position + Vector2(-30, -36), Vector2(60, 50))
		if r.has_point(p) and n.position.y > best_y:
			best = i
			best_y = n.position.y
	if best < 0:
		return false
	var hit: Prop = props[best]
	if hit.marked:
		return true
	if jobs.size() >= 12:
		Sfx.play("error")
		Kingdom.notify.emit("Trabalhadores ocupados! Espere um pouco.", "info")
		return true
	hit.marked = true
	hit.shake = 0.3
	jobs.append(best)
	Sfx.play("click")
	return true


func _step_worker(w: Worker, delta: float) -> void:
	w.t += delta
	if raid_on and w.state != "hide":
		_drop_target(w)
		if w.job >= 0:
			jobs.push_front(w.job)
			w.job = -1
		w.carry = ""
		w.state = "hide"
		var home := Kingdom.building_by_id(w.home)
		if not home.is_empty():
			w.path = path_to(w.cell, _door(home))
	match w.state:
		"hide":
			_walk(w, 2.6, delta)
			if not raid_on:
				w.state = "idle"
				w.wait = randf_range(0.5, 2.0)
		"idle":
			w.working = false
			w.wait -= delta
			if (w.role == "villager" or w.role == "lumber") and not jobs.is_empty():
				var j := int(jobs.pop_front())
				if prop_ready(j):
					w.job = j
					w.target = j
					(props[j] as Prop).busy = true
					w.path = path_to(w.cell, (props[j] as Prop).cell)
					w.state = "go"
					return
				(props[j] as Prop).marked = false
			if w.wait <= 0.0:
				_next_task(w)
		"go":
			if _walk(w, 1.9, delta):
				w.state = "work"
				w.wait = _work_time(w)
				w.hit = 0.0
				if w.target >= 0:
					w.face = signf((props[w.target] as Prop).position.x - w.position.x)
		"work":
			w.working = true
			w.wait -= delta
			w.hit -= delta
			if w.target >= 0 and not prop_ready(w.target):
				_release(w)
				return
			if w.hit <= 0.0:
				w.hit = 0.55
				if w.target >= 0:
					(props[w.target] as Prop).shake = 0.22
					if w.job >= 0:
						Sfx.play("melee", 0.25, -14.0)
			if w.wait <= 0.0:
				_finish_work(w)
		"back":
			w.working = false
			if _walk(w, 1.5, delta):
				if w.carry == "log":
					Kingdom.add_pocket(w.home, "wood", 10.0)
				w.carry = ""
				w.state = "idle"
				w.wait = randf_range(1.0, 3.0)


func _release(w: Worker) -> void:
	if w.target >= 0:
		(props[w.target] as Prop).marked = false
	_drop_target(w)
	w.job = -1
	w.working = false
	w.state = "idle"
	w.wait = 0.5


func _work_time(w: Worker) -> float:
	if w.job >= 0:
		return TREE_TIME if (props[w.job] as Prop).kind == "tree" else ROCK_TIME
	return randf_range(4.0, 6.0)


func _next_task(w: Worker) -> void:
	var home := Kingdom.building_by_id(w.home)
	if home.is_empty():
		return
	# Aldeoes ajudam nas obras
	if w.role == "villager":
		for b: Dictionary in Kingdom.buildings():
			if b.get("building", false):
				w.path = path_to(w.cell, _door(b) + Vector2(randf_range(-1.2, 1.2), 0))
				w.state = "go"
				return
	if w.role == "lumber":
		var best := -1
		var bd := 999.0
		for i in range(props.size()):
			var n: Prop = props[i]
			if n.kind != "tree" or n.busy or n.marked or not prop_ready(i):
				continue
			var d := n.cell.distance_to(w.cell)
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			w.target = best
			(props[best] as Prop).busy = true
			w.path = path_to(w.cell, (props[best] as Prop).cell)
			w.state = "go"
			return
	if w.role == "quarry" or w.role == "gold" or w.role == "farm":
		w.path = path_to(w.cell, _around(home))
		w.state = "go"
		return
	w.path = path_to(w.cell, _around(home) + Vector2(randf_range(-2, 2), randf_range(-2, 2)))
	w.state = "back"


func _around(b: Dictionary) -> Vector2:
	var s := float(GameDB.size_of(b["kind"]))
	var c := _center(b)
	if randf() < 0.5:
		return c + Vector2(randf_range(-0.5, 0.5) * s, s * 0.5 + 0.5)
	return c + Vector2(s * 0.5 + 0.5, randf_range(-0.5, 0.5) * s)


func _finish_work(w: Worker) -> void:
	w.working = false
	var home := Kingdom.building_by_id(w.home)
	if w.target >= 0:
		var n: Prop = props[w.target]
		var gain := Kingdom.harvest(w.target, w.job >= 0)
		n.fall()
		n.marked = false
		if w.job >= 0:
			for key: String in gain:
				fx.text(n.position + Vector2(0, -50), "+%d" % int(gain[key]), key)
			Sfx.play("coin")
		w.carry = "log" if n.kind == "tree" else "rock"
		if w.job >= 0 and w.role != "lumber":
			w.carry = "" if n.kind == "rock" else "log"
	elif w.role == "quarry":
		w.carry = "rock"
	elif w.role == "gold":
		w.carry = "gold"
	elif w.role == "farm":
		w.carry = "food"
	_drop_target(w)
	w.job = -1
	w.state = "back"
	if w.role == "villager":
		w.carry = ""
		if not jobs.is_empty():
			w.state = "idle"
			w.wait = 0.2
			return
	var dest := home
	if w.role in ["quarry", "gold", "farm"]:
		var st := _find("storage")
		if not st.is_empty():
			dest = st
	if dest.is_empty():
		w.state = "idle"
		return
	w.path = path_to(w.cell, _door(dest))


func _walk(a: Actor, speed: float, delta: float) -> bool:
	if a.path.is_empty():
		a.moving = false
		return true
	var goal: Vector2 = a.path[0]
	var d := goal - a.cell
	var step := speed * delta
	a.moving = true
	var sx := IsoProjection.project(d).x
	if absf(sx) > 0.5:
		a.face = signf(sx)
	if d.length() <= step:
		a.cell = goal
		a.path.pop_front()
	else:
		a.cell += d.normalized() * step
	a.position = IsoProjection.project(a.cell) + Vector2(0, 4)
	if a.path.is_empty():
		a.moving = false
		return true
	return false


# --------------------------------------------------------------------- soldados
func _hero_here() -> bool:
	return Kingdom.temple_level() > 0 and bool(Kingdom.data["hero"].get("alive", true))


func _sync_soldiers() -> void:
	var want: Array = []
	var army := Kingdom.my_army()
	for type: String in GameDB.TROOP_ORDER:
		for i in range(mini(SOLDIERS_PER_TYPE, int(army.get(type, 0)))):
			want.append(type)
	if _hero_here():
		want.append("hero")
	var have: Array = soldiers.duplicate()
	soldiers.clear()
	var fresh: Array = []
	for type: String in want:
		var found: Soldier = null
		for s: Soldier in have:
			if s.type == type:
				found = s
				break
		if found != null:
			have.erase(found)
			soldiers.append(found)
		else:
			fresh.append(type)
	for s: Soldier in have:
		s.queue_free()
	var bar := _find("barracks")
	var th := _find("townhall")
	var origin := _door(bar) if not bar.is_empty() else (_door(th) if not th.is_empty() else Vector2(11, 14))
	for type: String in fresh:
		var s := Soldier.new()
		s.type = type
		s.cell = origin + Vector2(randf_range(-0.4, 0.4), randf_range(-0.2, 0.4))
		s.position = IsoProjection.project(s.cell)
		view.world_root.add_child(s)
		soldiers.append(s)
	_assign_posts()


func _assign_posts() -> void:
	var th := _find("townhall")
	var c := _center(th) if not th.is_empty() else Vector2(11, 11)
	var base := c + Vector2(-2.0, 4.0)
	for i in range(soldiers.size()):
		var s: Soldier = soldiers[i]
		var col := i % 6
		var row := int(i / 6.0)
		s.post = base + Vector2(float(col) * 1.05, float(row) * 1.05)
		s.post = Vector2(clampf(s.post.x, 0.6, 21.4), clampf(s.post.y, 0.6, 21.4))
		if astar.is_point_solid(Vector2i(s.post.floor())):
			s.post = Vector2(_free_near(Vector2i(s.post.floor()))) + Vector2(0.5, 0.5) + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		s.path = path_to(s.cell, s.post)
		s.path.append(s.post)
		s.wait = randf_range(6.0, 25.0)


func _step_soldier(s: Soldier, delta: float) -> void:
	s.cd -= delta
	if not raid_on:
		if _walk(s, 1.7, delta):
			s.wait -= delta
			if s.wait <= 0.0:
				s.wait = randf_range(10.0, 30.0)
				if s.patrol:
					s.patrol = false
					s.path = path_to(s.cell, s.post)
					s.path.append(s.post)
				else:
					s.patrol = true
					s.wait = randf_range(2.0, 5.0)
					s.path = path_to(s.cell, Vector2(randf_range(3, 19), randf_range(3, 19)))
		return
	if s.hp <= 0.0:
		return
	var data: Dictionary = GameDB.HERO if s.type == "hero" else GameDB.T[s.type]
	if bool(data.get("support", false)):
		var ally: Soldier = null
		for o: Soldier in soldiers:
			if o != s and o.hp > 0.0 and o.hp < o.max_hp * 0.95 and (ally == null or o.cell.distance_to(s.cell) < ally.cell.distance_to(s.cell)):
				ally = o
		if ally != null:
			if ally.cell.distance_to(s.cell) <= float(data["range"]):
				s.moving = false
				if s.cd <= 0.0:
					s.cd = float(data["rate"])
					ally.hp = minf(ally.max_hp, ally.hp + float(data["heal"]))
					fx.burst(ally.position + Vector2(0, -24), "heal", 26.0)
			else:
				_chase(s, ally.cell, 1.7, delta)
		return
	var foe := _nearest(raiders, s.cell)
	if foe == null:
		s.moving = false
		return
	var reach := maxf(0.9, float(data["range"]))
	if foe.cell.distance_to(s.cell) <= reach:
		s.moving = false
		s.face = signf(foe.position.x - s.position.x)
		if s.cd <= 0.0:
			s.cd = float(data["rate"])
			s.lunge = 0.2
			if reach > 1.5:
				shots.append({ "p": s.position + Vector2(0, -26), "to": foe, "dmg": s.dmg, "rock": s.type == "catapult" })
				Sfx.play("arrow", 0.1, -12.0)
			else:
				_hurt(foe, s.dmg)
				Sfx.play("melee", 0.1, -10.0)
	else:
		_chase(s, foe.cell, float(data["speed"]) / 36.0, delta)


func _chase(a: Actor, goal: Vector2, speed: float, delta: float) -> void:
	a.repath -= delta
	if a.repath <= 0.0 or a.path.is_empty():
		a.repath = randf_range(0.5, 0.9)
		a.path = path_to(a.cell, goal)
		if a.cell.distance_to(goal) < 1.6:
			a.path = [goal]
	_walk(a, speed, delta)


func _nearest(list: Array, from: Vector2) -> Soldier:
	var best: Soldier = null
	var bd := INF
	for r: Soldier in list:
		if r.hp <= 0.0:
			continue
		var d := r.cell.distance_squared_to(from)
		if d < bd:
			bd = d
			best = r
	return best


func _hurt(s: Soldier, dmg: float) -> void:
	if s.hp <= 0.0:
		return
	s.hp -= dmg
	s.flash = 0.12
	if s.hp <= 0.0:
		fx.burst(s.position + Vector2(0, -14), "dust", 50.0)
		Sfx.play("death", 0.1, -6.0)
		if s.enemy:
			raiders.erase(s)
			s.queue_free()
		else:
			s.visible = false


# ------------------------------------------------------------------------ horda
func start_raid() -> void:
	if raid_on:
		return
	raid_on = true
	raid_left = RAID_TIME
	raid_loot = { }
	var wave := int(Kingdom.data["horde_wave"]) + 1
	raid_total = mini(26, 3 + int(float(wave) * 1.5) + (Kingdom.townhall_level() - 1) * 2)
	_spawn_queue = raid_total
	_spawn_side = randi() % 4
	_spawn_t = 0.6
	var bonus := GameDB.troop_power_bonus(Kingdom.max_level_of("academy"), Kingdom.max_level_of("forge"))
	for s: Soldier in soldiers:
		var hero := Kingdom.hero_stats()
		s.max_hp = float(hero["hp"]) if s.type == "hero" else float(GameDB.T[s.type]["hp"]) * bonus
		s.dmg = float(hero["dmg"]) if s.type == "hero" else float(GameDB.T[s.type]["dmg"]) * bonus
		s.hp = s.max_hp
		s.path = []
	Sfx.play("horn")
	Sfx.play_music("battle")
	raid_started.emit(raid_total)


func _spawn_raider() -> void:
	var wave := int(Kingdom.data["horde_wave"]) + 1
	var m := float(GameDB.MAP_SIZE)
	var k := randf_range(3.0, m - 3.0)
	var pos: Vector2 = [Vector2(k, 0.5), Vector2(m - 0.5, k), Vector2(k, m - 0.5), Vector2(0.5, k)][_spawn_side]
	var r := Soldier.new()
	r.enemy = true
	r.type = "barbarian"
	if wave >= 3 and randf() < 0.25:
		r.type = "archer"
	if wave >= 6 and randf() < 0.15:
		r.type = "knight"
	r.cell = pos
	r.position = IsoProjection.project(pos)
	r.max_hp = float(GameDB.T[r.type]["hp"]) * (0.45 + 0.07 * float(wave))
	r.hp = r.max_hp
	r.dmg = float(GameDB.T[r.type]["dmg"]) * (0.4 + 0.05 * float(wave))
	view.world_root.add_child(r)
	raiders.append(r)
	fx.burst(r.position, "dust", 40.0)


func _step_raider(r: Soldier, delta: float) -> void:
	r.cd -= delta
	var foe := _nearest(soldiers, r.cell)
	var reach := maxf(0.9, float(GameDB.T[r.type]["range"]))
	if foe != null and foe.cell.distance_to(r.cell) < 4.0:
		if foe.cell.distance_to(r.cell) <= reach:
			r.moving = false
			r.face = signf(foe.position.x - r.position.x)
			if r.cd <= 0.0:
				r.cd = 1.0
				r.lunge = 0.2
				if reach > 1.5:
					shots.append({ "p": r.position + Vector2(0, -26), "to": foe, "dmg": r.dmg, "rock": false })
				else:
					_hurt(foe, r.dmg)
					Sfx.play("melee", 0.1, -10.0)
		else:
			_chase(r, foe.cell, 1.7, delta)
		return
	var best: Dictionary = { }
	var bd := INF
	for b: Dictionary in Kingdom.buildings():
		var d := _center(b).distance_to(r.cell) - float(GameDB.size_of(b["kind"])) * 0.5
		if b["kind"] == "wall":
			d += 6.0
		if d < bd:
			bd = d
			best = b
	if best.is_empty():
		return
	if bd <= 1.0:
		r.moving = false
		if r.cd <= 0.0:
			r.cd = 2.0
			r.lunge = 0.2
			var stolen := Kingdom.steal(6.0 + 2.0 * float(Kingdom.data["horde_wave"]))
			for key: String in stolen:
				raid_loot[key] = float(raid_loot.get(key, 0.0)) + float(stolen[key])
				fx.text(r.position + Vector2(0, -60), "-%d" % int(stolen[key]), key, Color("ff7b5a"))
			Sfx.play("melee", 0.1, -8.0)
	else:
		_chase(r, _center(best), 1.5, delta)


func _step_towers(delta: float) -> void:
	for b: Dictionary in Kingdom.buildings():
		var d: Dictionary = GameDB.building(b["kind"]).get("def", { })
		if not d.has("dmg") or int(b["level"]) <= 0 or b.get("building", false):
			continue
		var id := int(b["id"])
		_tower_cd[id] = float(_tower_cd.get(id, 0.0)) - delta
		if float(_tower_cd[id]) > 0.0:
			continue
		var c := _center(b)
		var foe := _nearest(raiders, c)
		if foe == null or foe.cell.distance_to(c) > float(d["range"]):
			continue
		_tower_cd[id] = float(d["rate"])
		shots.append({ "p": IsoProjection.project(c) + Vector2(0, -90), "to": foe,
			"dmg": float(d["dmg"]) * (1.0 + 0.25 * float(int(b["level"]) - 1)), "rock": d.get("proj", "") == "rock" })
		Sfx.play("cannon" if d.get("proj", "") == "rock" else "arrow", 0.1, -8.0)


func _end_raid(won: bool) -> void:
	raid_on = false
	for r: Soldier in raiders:
		r.queue_free()
	raiders.clear()
	shots.clear()
	_spawn_queue = 0
	for s: Soldier in soldiers:
		if s.hp <= 0.0:
			s.cell = Vector2(_free_near(Vector2i(s.post.floor()))) + Vector2(0.5, 0.5)
			s.path = []
		s.visible = true
		s.hp = s.max_hp
	_army_sig = ""
	Kingdom.finish_horde(won, raid_loot)
	Sfx.play("victory" if won else "defeat")
	Sfx.play_music("title")
	raid_ended.emit(won)


func _step_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Dictionary = shots[i]
		if not is_instance_valid(q["to"]) or (q["to"] as Soldier).hp <= 0.0:
			shots.remove_at(i)
			continue
		var goal: Vector2 = (q["to"] as Soldier).position + Vector2(0, -22)
		var d: Vector2 = goal - (q["p"] as Vector2)
		q["a"] = d.angle()
		var step := 520.0 * delta
		if d.length() <= step:
			_hurt(q["to"], float(q["dmg"]))
			if q["rock"]:
				fx.burst(goal, "explosion", 70.0)
			shots.remove_at(i)
		else:
			q["p"] = (q["p"] as Vector2) + d.normalized() * step


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_t += delta
	_slow += delta
	if _slow > 0.4:
		_slow = 0.0
		_refresh()
		for i in range(props.size()):
			var n: Prop = props[i]
			var c := Vector2i(n.cell.floor())
			n.visible = not astar.is_point_solid(c)
			n.set_ready(Kingdom.nature_ready(i))
			if not n.visible and n.marked:
				n.marked = false
				jobs.erase(i)
	for w: Worker in workers:
		_step_worker(w, delta)
	if raid_on:
		raid_left -= delta
		if _spawn_queue > 0:
			_spawn_t -= delta
			if _spawn_t <= 0.0:
				_spawn_t = 0.7
				_spawn_queue -= 1
				_spawn_raider()
		for r: Soldier in raiders.duplicate():
			if is_instance_valid(r) and r.hp > 0.0:
				_step_raider(r, delta)
		_step_towers(delta)
	for s: Soldier in soldiers:
		_step_soldier(s, delta)
	_step_shots(delta)
	if raid_on:
		if raiders.is_empty() and _spawn_queue <= 0:
			_end_raid(true)
		elif raid_left <= 0.0:
			_end_raid(false)
	elif Kingdom.seconds_to_horde() <= 0.0 and str(view.get("mode")) == "normal" and _t > 4.0:
		start_raid()
	fx.queue_redraw()


# =================================================================== desenhos
class Actor extends Node2D:
	var cell := Vector2.ZERO
	var path: Array = []
	var face := 1.0
	var moving := false
	var repath := 0.0
	var t := randf() * 5.0


class Prop extends Node2D:
	var index := 0
	var cell := Vector2.ZERO
	var kind := "tree"
	var seed_v := 0
	var ready_now := true
	var busy := false
	var marked := false
	var shake := 0.0
	var falling := -1.0
	var grow := 1.0
	var t := 0.0

	func set_ready(r: bool) -> void:
		if r and not ready_now:
			grow = 0.1
		if r != ready_now:
			ready_now = r
			queue_redraw()

	func fall() -> void:
		falling = 0.0
		ready_now = false
		queue_redraw()

	func _process(delta: float) -> void:
		if shake > 0.0 or falling >= 0.0 or grow < 1.0 or marked:
			t += delta
			shake = maxf(0.0, shake - delta)
			grow = minf(1.0, grow + delta * 1.5)
			if falling >= 0.0:
				falling += delta * 1.8
				if falling > 1.4:
					falling = -1.0
			queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.45))
		draw_circle(Vector2(0, 0), 22.0, Color(0.05, 0.08, 0.02, 0.28))
		if marked:
			draw_arc(Vector2.ZERO, 30.0 + sin(t * 6.0) * 3.0, 0, TAU, 28, Color("ffe14a"), 5.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sx := sin(shake * 50.0) * 3.0 if shake > 0.0 else 0.0
		if kind == "rock":
			_rock(sx)
			return
		if not ready_now:
			draw_rect(Rect2(-7, -10, 14, 12), Color("5a3517"))
			draw_set_transform(Vector2(0, -10), 0.0, Vector2(1, 0.5))
			draw_circle(Vector2.ZERO, 8.0, Color("d9a866"))
			draw_circle(Vector2.ZERO, 4.0, Color("b98446"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if ready_now or falling >= 0.0:
			var ang := 0.0
			var a := 1.0
			if falling >= 0.0 and not ready_now:
				ang = minf(1.0, falling * falling) * 1.45
				a = clampf(1.8 - falling * 1.6, 0.0, 1.0)
			var s := (0.9 + 0.08 * float(seed_v % 4)) * grow
			draw_set_transform(Vector2(sx, -4), ang, Vector2(s, s))
			if seed_v % 3 == 0:
				_oak(a)
			else:
				_pine(a)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _pine(a: float) -> void:
		draw_rect(Rect2(-5, -16, 10, 18), Color(0.36, 0.2, 0.09, a))
		var cols := [Color("1f5a24"), Color("2a7030"), Color("37883a")]
		for i in range(3):
			var y := -12.0 - float(i) * 20.0
			var w := 29.0 - float(i) * 6.5
			var dark := Color("123a17")
			dark.a = a
			draw_colored_polygon(PackedVector2Array([Vector2(-w - 2, y + 2), Vector2(w + 2, y + 2), Vector2(0, y - 36)]), dark)
			var c: Color = cols[i]
			c.a = a
			draw_colored_polygon(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(0, y - 33)]), c)
			var l := c.lightened(0.18)
			l.a = a
			draw_colored_polygon(PackedVector2Array([Vector2(-w, y), Vector2(-w * 0.25, y), Vector2(0, y - 33)]), l)

	func _oak(a: float) -> void:
		draw_rect(Rect2(-6, -26, 12, 28), Color(0.4, 0.23, 0.1, a))
		for q: Array in [[0, -48, 29, "1f4f16"], [-14, -42, 20, "347a22"], [14, -44, 19, "2c6b1c"], [0, -60, 21, "42922b"], [-7, -65, 11, "63b53f"]]:
			var c := Color(str(q[3]))
			c.a = a
			draw_circle(Vector2(q[0], q[1]), float(q[2]), c)

	func _rock(sx: float) -> void:
		if not ready_now:
			for q: Array in [[-10, 0, 5], [4, 3, 6], [12, -3, 4]]:
				draw_circle(Vector2(q[0], q[1]), float(q[2]), Color("7d786c"))
			return
		var o := Vector2(sx, 0)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-28, 4), o + Vector2(-22, -18), o + Vector2(-6, -32), o + Vector2(14, -26), o + Vector2(28, -6), o + Vector2(24, 7), o + Vector2(0, 11)]), Color("4e4a43"))
		draw_colored_polygon(PackedVector2Array([o + Vector2(-25, 3), o + Vector2(-20, -17), o + Vector2(-5, -29), o + Vector2(12, -24), o + Vector2(25, -5), o + Vector2(21, 5), o + Vector2(0, 8)]), Color("8d887c"))
		draw_colored_polygon(PackedVector2Array([o + Vector2(-20, -17), o + Vector2(-5, -29), o + Vector2(12, -24), o + Vector2(2, -13)]), Color("b9b4a6"))
		draw_colored_polygon(PackedVector2Array([o + Vector2(2, -13), o + Vector2(12, -24), o + Vector2(25, -5), o + Vector2(6, 7)]), Color("77726a"))


class Worker extends Actor:
	var key := ""
	var role := "villager"
	var home := -1
	var state := "idle"
	var wait := 0.0
	var target := -1
	var job := -1
	var carry := ""
	var working := false
	var hit := 0.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var shirt: Color = { "villager": Color("3f7fc4"), "lumber": Color("b5392c"), "quarry": Color("8a8f98"), "gold": Color("d99a1e"), "farm": Color("5c9e36") }[role]
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.45))
		draw_circle(Vector2(0, 2), 12.0, Color(0.05, 0.03, 0.0, 0.32))
		var bob := absf(sin(t * 10.0)) * 3.0 if moving else 0.0
		draw_set_transform(Vector2(0, -bob), 0.0, Vector2(1.5 * face, 1.5))
		var ink := Color("2a1508")
		var leg := sin(t * 10.0) * 4.0 if moving else 0.0
		draw_line(Vector2(-3, -9), Vector2(-3 + leg, 0), ink, 5.0)
		draw_line(Vector2(3, -9), Vector2(3 - leg, 0), ink, 5.0)
		draw_rect(Rect2(-8, -23, 16, 15), ink)
		draw_rect(Rect2(-6.5, -21.5, 13, 12), shirt)
		draw_rect(Rect2(-6.5, -13, 13, 2.5), Color("5a3517"))
		draw_circle(Vector2(0, -28), 8.0, ink)
		draw_circle(Vector2(0, -28), 6.6, Color("f1c190"))
		draw_circle(Vector2(3, -28), 1.2, ink)
		if role == "farm":
			draw_line(Vector2(-11, -32), Vector2(11, -32), Color("e8c45a"), 4.0)
			draw_rect(Rect2(-5, -39, 10, 7), Color("e8c45a"))
		elif role == "gold" or role == "quarry":
			draw_rect(Rect2(-7, -37, 14, 6), Color("e6b422"))
			draw_circle(Vector2(5, -34), 2.4, Color("fff7c0"))
		else:
			draw_rect(Rect2(-7, -36, 14, 5), shirt.darkened(0.35))
		if working:
			var k := sin(clampf(hit / 0.55, 0.0, 1.0) * PI)
			var ang := -1.5 + (1.0 - k) * 1.5
			var hand := Vector2(6, -17)
			var tip := hand + Vector2(cos(ang), sin(ang)) * 19.0
			draw_line(hand, tip, Color("8a5a2b"), 3.5)
			var side := Vector2(cos(ang + PI * 0.5), sin(ang + PI * 0.5))
			draw_line(tip - side * 5.0, tip + side * 7.0, Color("cfd6dd"), 6.0)
		match carry:
			"log":
				draw_line(Vector2(-13, -25), Vector2(11, -21), ink, 10.0)
				draw_line(Vector2(-12, -25), Vector2(10, -21), Color("9a6232"), 7.0)
				draw_circle(Vector2(11, -21), 3.6, Color("e0b277"))
			"rock":
				draw_circle(Vector2(-7, -19), 7.0, ink)
				draw_circle(Vector2(-7, -19), 5.5, Color("a5a095"))
			"gold":
				draw_circle(Vector2(-7, -19), 7.0, ink)
				draw_circle(Vector2(-7, -19), 5.5, Color("ffc83d"))
			"food":
				draw_rect(Rect2(-14, -25, 11, 12), ink)
				draw_rect(Rect2(-12.5, -23.5, 8, 9), Color("e8c45a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class Soldier extends Actor:
	var type := "spearman"
	var enemy := false
	var hp := 1.0
	var max_hp := 1.0
	var dmg := 1.0
	var cd := randf()
	var post := Vector2.ZERO
	var patrol := false
	var wait := 5.0
	var flash := 0.0
	var lunge := 0.0

	func _process(delta: float) -> void:
		t += delta
		flash = maxf(0.0, flash - delta)
		lunge = maxf(0.0, lunge - delta)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.45))
		draw_circle(Vector2(0, 2), 17.0, Color(0.5, 0.0, 0.0, 0.4) if enemy else Color(0.05, 0.03, 0.0, 0.35))
		var tex: Texture2D = GameDB.TROOP_ICON[type]
		var h := 66.0
		if type == "hero":
			h = 88.0
		elif type == "knight":
			h = 78.0
		var w := h * float(tex.get_width()) / float(tex.get_height())
		var bob := absf(sin(t * 10.0)) * 4.0 if moving else sin(t * 2.0) * 0.8
		draw_set_transform(Vector2(lunge * 40.0 * face, -bob), sin(t * 10.0) * 0.06 if moving else 0.0, Vector2(face, 1))
		var col := Color(1.0, 0.62, 0.58) if enemy else Color.WHITE
		if flash > 0.0:
			col = Color(2.0, 1.6, 1.6)
		draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if hp < max_hp - 0.01:
			var p := Vector2(-18, -h - 10)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(40, 9)), Color(0.08, 0.03, 0.01, 0.9))
			draw_rect(Rect2(p, Vector2(36.0 * clampf(hp / max_hp, 0.0, 1.0), 5)), Color("e5342c") if enemy else Color("62e043"))


class FxDrawer extends Node2D:
	var life: Node
	var items: Array = []
	const TEX := {
		"arrow": preload("res://assets/art/fx/arrow.png"),
		"rock": preload("res://assets/art/fx/rock.png"),
		"explosion": preload("res://assets/art/fx/explosion.png"),
		"dust": preload("res://assets/art/fx/dust.png"),
		"heal": preload("res://assets/art/fx/heal.png"),
	}

	func text(p: Vector2, s: String, res_key: String, col: Color = Color("fff2a8")) -> void:
		items.append({ "p": p, "s": s, "i": res_key, "c": col, "t": 0.0, "l": 1.3 })

	func burst(p: Vector2, tex: String, size: float) -> void:
		items.append({ "p": p, "x": tex, "z": size, "t": 0.0, "l": 0.6 })

	func _process(delta: float) -> void:
		for i in range(items.size() - 1, -1, -1):
			items[i]["t"] = float(items[i]["t"]) + delta
			if float(items[i]["t"]) >= float(items[i]["l"]):
				items.remove_at(i)

	func _draw() -> void:
		for q: Dictionary in life.shots:
			var tex: Texture2D = TEX["rock" if q["rock"] else "arrow"]
			var s := 0.17 if q["rock"] else 0.12
			draw_set_transform(q["p"], float(q.get("a", 0.0)), Vector2(s, s))
			draw_texture(tex, -tex.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for f: Dictionary in items:
			var k := float(f["t"]) / float(f["l"])
			if f.has("x"):
				var tx: Texture2D = TEX[f["x"]]
				var z := float(f["z"]) * (0.7 + k * 0.7)
				draw_texture_rect(tx, Rect2((f["p"] as Vector2) - Vector2(z, z) * 0.5, Vector2(z, z)), false, Color(1, 1, 1, 1.0 - k))
			else:
				var p: Vector2 = (f["p"] as Vector2) + Vector2(0, -46.0 * k)
				var c: Color = f["c"]
				c.a = clampf(2.0 - k * 2.0, 0.0, 1.0)
				draw_texture_rect(GameDB.RES_ICON[f["i"]], Rect2(p + Vector2(-40, -26), Vector2(34, 34)), false, Color(1, 1, 1, c.a))
				draw_string_outline(UIKit.black(), p, str(f["s"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 9, Color(0.15, 0.06, 0.02, c.a))
				draw_string(UIKit.black(), p, str(f["s"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, c)
