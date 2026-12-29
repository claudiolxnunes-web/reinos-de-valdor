class_name GameDB
extends RefCounted



const MAP_SIZE: = 22
const RESOURCES: Array[String] = ["wood", "stone", "food", "gold"]
const RES_NAME: = { "wood": "Madeira", "stone": "Pedra", "food": "Alimento", "gold": "Ouro" }
const RES_ICON: = {
	"wood": preload("res://assets/art/icons/wood.png"),
	"stone": preload("res://assets/art/icons/stone.png"),
	"food": preload("res://assets/art/icons/food.png"),
	"gold": preload("res://assets/art/icons/gold.png"),
	"gem": preload("res://assets/art/icons/gem.png"),
}
const TROOP_ICON: = {
	"spearman": preload("res://assets/art/units/spearman.png"),
	"archer": preload("res://assets/art/units/archer.png"),
	"barbarian": preload("res://assets/art/units/barbarian.png"),
	"knight": preload("res://assets/art/units/knight.png"),
	"healer": preload("res://assets/art/units/healer.png"),
	"catapult": preload("res://assets/art/units/catapult.png"),
	"hero": preload("res://assets/art/units/hero.png"),
}

const BATTLE_TIME: = 180.0
const ARMY_BASE_CAP: = 24
const HERO_BASE_NAME: = "Sir Aldric"




const B: = {
	"townhall": {
		"name": "Prefeitura", "size": 3, "max_level": 10, "max_count": 1,
		"cost": { "wood": 0, "stone": 0, "gold": 0 }, "growth": 1.0, "time": 1.0, "time_growth": 1.0,
		"req": { }, "tex": preload("res://assets/art/build/townhall.png"),
		"desc": "O coração do reino. Seu nível limita o nível das outras construções e aumenta a população máxima.",
	},
	"farm": {
		"name": "Fazenda", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 120 }, "growth": 1.6, "time": 25.0, "time_growth": 1.75,
		"req": { }, "tex": preload("res://assets/art/build/farm.png"), "prod": { "food": 0.55 },
		"desc": "Produz alimento. Alimento é usado para treinar tropas.",
	},
	"lumber": {
		"name": "Serraria", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 80, "gold": 30 }, "growth": 1.6, "time": 25.0, "time_growth": 1.75,
		"req": { }, "tex": preload("res://assets/art/build/lumber.png"), "prod": { "wood": 0.5 },
		"desc": "Corta madeira nas florestas ao redor do reino.",
	},
	"quarry": {
		"name": "Pedreira", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 150 }, "growth": 1.6, "time": 30.0, "time_growth": 1.75,
		"req": { }, "tex": preload("res://assets/art/build/quarry.png"), "prod": { "stone": 0.45 },
		"desc": "Extrai pedra das montanhas para muralhas e fortificações.",
	},
	"goldmine": {
		"name": "Mina de Ouro", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 200, "stone": 80 }, "growth": 1.65, "time": 40.0, "time_growth": 1.75,
		"req": { }, "tex": preload("res://assets/art/build/goldmine.png"), "prod": { "gold": 0.38 },
		"desc": "Escava ouro para pagar melhorias e tropas de elite.",
	},
	"storage": {
		"name": "Armazém", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 300, "stone": 250 }, "growth": 1.7, "time": 50.0, "time_growth": 1.8,
		"req": { }, "tex": preload("res://assets/art/build/storage.png"),
		"desc": "Guarda seus recursos. Melhore para armazenar mais saque.",
	},
	"barracks": {
		"name": "Quartel", "size": 3, "max_level": 10, "max_count": 1,
		"cost": { "wood": 350, "stone": 150, "gold": 80 }, "growth": 1.8, "time": 90.0, "time_growth": 1.9,
		"req": { }, "tex": preload("res://assets/art/build/barracks.png"),
		"desc": "Treina Lanceiros, Arqueiros, Bárbaros e Cavaleiros. Cada nível acelera o treino.",
	},
	"academy": {
		"name": "Academia", "size": 3, "max_level": 10, "max_count": 1,
		"cost": { "wood": 450, "stone": 400, "gold": 200 }, "growth": 1.8, "time": 150.0, "time_growth": 1.9,
		"req": { "townhall": 2, "barracks": 2 }, "tex": preload("res://assets/art/build/academy.png"),
		"desc": "Desbloqueia Curandeiras e Catapultas e fortalece todas as tropas.",
	},
	"forge": {
		"name": "Ferreiro", "size": 2, "max_level": 10, "max_count": 1,
		"cost": { "wood": 550, "stone": 500, "gold": 250 }, "growth": 1.85, "time": 200.0, "time_growth": 1.9,
		"req": { "townhall": 3 }, "tex": preload("res://assets/art/build/forge.png"),
		"desc": "Forja armas e armaduras: cada nível aumenta o dano e a vida das suas tropas.",
	},
	"temple": {
		"name": "Templo", "size": 3, "max_level": 10, "max_count": 1,
		"cost": { "wood": 700, "stone": 700, "gold": 450 }, "growth": 1.85, "time": 240.0, "time_growth": 1.9,
		"req": { "townhall": 3 }, "tex": preload("res://assets/art/build/temple.png"),
		"desc": "Casa o seu Herói. Melhorar o Templo aumenta o nível máximo do Herói.",
	},
	"tower_arrow": {
		"name": "Torre de Flechas", "size": 2, "max_level": 10, "max_count": 4,
		"cost": { "wood": 250, "stone": 150 }, "growth": 1.7, "time": 70.0, "time_growth": 1.8,
		"req": { "townhall": 2 }, "tex": preload("res://assets/art/build/tower_arrow.png"),
		"def": { "range": 5.5, "dmg": 9.0, "rate": 1.1, "hp": 380.0, "proj": "arrow" },
		"desc": "Defesa rápida: dispara flechas contra as tropas invasoras.",
	},
	"tower_cannon": {
		"name": "Torre de Canhão", "size": 2, "max_level": 10, "max_count": 2,
		"cost": { "wood": 300, "stone": 450, "gold": 180 }, "growth": 1.75, "time": 120.0, "time_growth": 1.8,
		"req": { "townhall": 4 }, "tex": preload("res://assets/art/build/tower_cannon.png"),
		"def": { "range": 7.0, "dmg": 34.0, "rate": 2.4, "hp": 550.0, "proj": "rock", "splash": 0.9 },
		"desc": "Defesa pesada: dispara balas de pedra com dano em área.",
	},
	"wall": {
		"name": "Muralha", "size": 1, "max_level": 10, "max_count": 80,
		"cost": { "stone": 90 }, "growth": 1.8, "time": 12.0, "time_growth": 1.6,
		"req": { "townhall": 2 }, "tex": preload("res://assets/art/build/wall.png"), "flat": true,
		"def": { "hp": 260.0 },
		"desc": "Atrapalha o avanço das tropas. Use para cercar o reino.",
	},
	"house": {
		"name": "Chalé", "size": 2, "max_level": 10, "max_count": 0,
		"cost": { "wood": 180, "food": 60 }, "growth": 1.6, "time": 35.0, "time_growth": 1.75,
		"req": { }, "tex": preload("res://assets/art/build/house.png"),
		"desc": "Cada chalé aumenta a população máxima do reino.",
	},
}

const BUILD_ORDER: Array[String] = ["townhall", "farm", "lumber", "quarry", "goldmine", "storage",
	"barracks", "academy", "forge", "temple", "tower_arrow", "tower_cannon", "wall", "house"]

const T = {
	"spearman": {
		"name": "Lanceiro", "cost": { "food": 30, "gold": 6 }, "time": 7.0, "hp": 62.0, "dmg": 11.0,
		"speed": 62.0, "range": 0.75, "rate": 1.0, "pop": 1, "req": { "barracks": 1 },
		"role": "Guerreiro barato e resistente. Ataca qualquer alvo próximo.",
		"tex": preload("res://assets/art/units/spearman.png"),
	},
	"archer": {
		"name": "Arqueiro", "cost": { "food": 45, "gold": 14 }, "time": 9.0, "hp": 38.0, "dmg": 10.0,
		"speed": 70.0, "range": 4.4, "rate": 0.9, "pop": 1, "req": { "barracks": 2 },
		"role": "Ataca à distância. Ótimo atrás da linha de frente.",
		"tex": preload("res://assets/art/units/archer.png"),
	},
	"barbarian": {
		"name": "Bárbaro", "cost": { "food": 65, "gold": 22 }, "time": 12.0, "hp": 95.0, "dmg": 17.0,
		"speed": 84.0, "range": 0.75, "rate": 0.9, "pop": 1, "req": { "barracks": 3 }, "prefer": "loot",
		"role": "Rápido e selvagem. Prefere saquear produtores e armazéns.",
		"tex": preload("res://assets/art/units/barbarian.png"),
	},
	"knight": {
		"name": "Cavaleiro", "cost": { "food": 110, "gold": 42 }, "time": 20.0, "hp": 180.0, "dmg": 26.0,
		"speed": 104.0, "range": 0.8, "rate": 0.95, "pop": 2, "req": { "barracks": 4 }, "prefer": "defense",
		"role": "Cavalaria veloz que destrói torres. Ocupa 2 espaços de exército.",
		"tex": preload("res://assets/art/units/knight.png"),
	},
	"healer": {
		"name": "Curandeira", "cost": { "food": 95, "gold": 65 }, "time": 18.0, "hp": 52.0, "dmg": 0.0,
		"heal": 14.0,
		"speed": 58.0, "range": 2.6, "rate": 1.0, "pop": 1, "req": { "academy": 1 }, "support": true,
		"role": "Cura as tropas aliadas próximas. Não ataca.",
		"tex": preload("res://assets/art/units/healer.png"),
	},
	"catapult": {
		"name": "Catapulta", "cost": { "food": 160, "gold": 110 }, "time": 28.0, "hp": 115.0, "dmg": 48.0,
		"speed": 34.0, "range": 5.8, "rate": 3.0, "pop": 3, "req": { "academy": 2 }, "prefer": "defense",
		"splash": 0.9,
		"role": "Cerco pesado de longo alcance com dano em área. Ocupa 3 espaços.",
		"tex": preload("res://assets/art/units/catapult.png"),
	},
}

const TROOP_ORDER: Array[String] = ["spearman", "archer", "barbarian", "knight", "healer", "catapult"]

const HERO: = {
	"name": HERO_BASE_NAME, "title": "Defensor de Valdor",
	"hp": 480.0, "hp_per_level": 70.0, "dmg": 30.0, "dmg_per_level": 7.0, "speed": 100.0, "range": 0.9,
	"rate": 0.8, "pop": 0, "xp_next": 120.0,
	"ability": "Fúria Real", "ability_cd": 18.0,
	"ability_desc": "Golpe de energia que causa dano pesado em área e cura as tropas aliadas próximas.",
	"tex": preload("res://assets/art/units/hero.png"),
	"train_cost": { "gold": 400 }, "train_time": 0.0,
}

const TARGET_KIND: = {
	"barbarian": { "name": "Acampamento Bárbaro", "icon": preload("res://assets/art/world/barbarian_camp.png"), "trophies": 4.0 },
	"lord": { "name": "Aldeia de Lorde", "icon": preload("res://assets/art/world/npc_village.png"), "trophies": 6.0 },
	"oasis": { "name": "Oásis", "icon": preload("res://assets/art/world/oasis.png"), "trophies": 0.0 },
}

const LORD_NAMES: Array[String] = ["Lorde Kravan", "Lady Isolde", "Barão Morgath", "Duque Haral", "Príncipe Rovan",
	"Condessa Lyra", "Rei Torvak", "Lady Seraphine", "Lorde Vaelin", "Duquesa Mirren", "Barão Draven", "Lady Nyx",
	"Lorde Cormac", "Príncipe Kael", "Condessa Ilsa", "Lorde Baldric", "Lady Rowena", "Barão Halvard"]
const CLAN_NAMES: Array[String] = ["Os Falcões de Valdor", "Irmandade do Aço", "Lobos do Norte", "Guardiões de Éldora", "Legião Dourada"]
const PLAYER_NAMES: Array[String] = ["Thiago", "Mariana", "Lucas", "Beatriz", "Rafael", "Juliana", "Pedro", "Camila",
	"Gabriel", "Larissa", "Bruno", "Isabela", "Felipe", "Sofia", "André", "Helena", "Diego", "Aline", "Vitor", "Carolina",
	"Eduardo", "Natália", "Rodrigo", "Fernanda", "Marcos", "Gabriela", "Paulo", "Renata", "Gustavo", "Bianca"]


static func building(kind: String) -> Dictionary:
	return B.get(kind, { })


static func size_of(kind: String) -> int:
	return int(B.get(kind, { }).get("size", 1))


static func is_flat(kind: String) -> bool:
	return bool(B.get(kind, { }).get("flat", false))



static func build_cost(kind: String, level: int) -> Dictionary:
	var b: Dictionary = B.get(kind, { })
	var base: Dictionary = b.get("cost", { })
	var g: float = float(b.get("growth", 1.6))
	var mult: = pow(g, maxi(0, level - 1))
	var out: = { }
	for key: String in base:
		var v: = int(round(float(base[key]) * mult / 5.0) * 5.0)
		if v > 0:
			out[key] = v
	return out


static func build_time(kind: String, level: int) -> float:
	var b: Dictionary = B.get(kind, { })
	var t: float = float(b.get("time", 30.0)) * pow(float(b.get("time_growth", 1.7)), maxi(0, level - 1))
	return round(t)


static func gem_cost(seconds_left: float) -> int:
	return maxi(1, int(ceil(seconds_left / 45.0)))


static func prod_rate(kind: String, level: int) -> Dictionary:
	var b: Dictionary = B.get(kind, { })
	var base: Dictionary = b.get("prod", { })
	var out: = { }
	for key: String in base:
		out[key] = float(base[key]) * (1.0 + 0.85 * float(level - 1))
	return out


static func pocket_cap(kind: String, level: int) -> float:
	var b: Dictionary = B.get(kind, { })
	if b.get("prod", { }).is_empty():
		return 0.0
	return 250.0 + 180.0 * float(level)


static func storage_cap(level: int, count: int) -> float:
	return 2500.0 + float(maxi(0, count)) * (2400.0 + 2200.0 * float(maxi(0, level - 1)))


static func max_count(kind: String, th_level: int) -> int:
	var b: Dictionary = B.get(kind, { })
	var fixed: = int(b.get("max_count", 0))
	if fixed > 0:
		return fixed
	match kind:
		"farm", "lumber", "quarry", "goldmine":
			return 1 + th_level
		"storage":
			return 1 + int(th_level / 3)
		"house":
			return 2 + th_level
	return 99


static func troop_speed_mult(barracks_level: int) -> float:
	return 1.0 + 0.04 * float(maxi(0, barracks_level - 1))


static func troop_power_bonus(academy_level: int, forge_level: int) -> float:
	return 1.0 + 0.06 * float(maxi(0, academy_level - 1)) + 0.09 * float(maxi(0, forge_level - 1))


static func army_cap(th_level: int, barracks_level: int, house_pop: int) -> int:
	return ARMY_BASE_CAP + 6 * th_level + 4 * maxi(0, barracks_level) + house_pop


static func population_cap(th_level: int, house_pop: int) -> int:
	return 30 + 15 * th_level + house_pop


static func format_num(value: float) -> String:
	var v: = int(floor(value))
	if v >= 1000000:
		return "%.1fM" % (v / 1000000.0)
	if v >= 10000:
		return "%dk" % int(v / 1000)
	var s: = str(v)
	if s.length() >= 5:
		var p: = PackedStringArray()
		var count: = 0
		for i in range(s.length() - 1, -1, -1):
			p.append(s[i])
			count += 1
			if count % 3 == 0 and i > 0:
				p.append(".")
		p.reverse()
		return "".join(p)
	return s


static func format_time(seconds: float) -> String:
	var s: = int(ceil(maxf(0.0, seconds)))
	if s >= 3600:
		return "%dh %02dmin" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%dmin %02ds" % [s / 60, s % 60]
	return "%ds" % s
