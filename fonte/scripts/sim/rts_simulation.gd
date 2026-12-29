class_name RtsSimulation
extends RefCounted



const STEP: = 0.1
const MAX_STEPS: = 2000



static func auto_resolve(village_data: Dictionary, army: Dictionary, hero_alive: bool, seed_value: int) -> Dictionary:
	var sim: = BattleSim.new()
	sim.setup(village_data, army, hero_alive, seed_value)
	var order: = ["spearman", "archer", "barbarian", "knight", "mage", "healer", "catapult"]
	var lane: = 0
	while not sim.finished and sim._step_count < MAX_STEPS:

		for type: String in order:
			while sim.available(type) > 0:
				var x: = 1.0 + float(lane % 6) * 0.9
				var y: = 1.0 + float((lane / 6) % 5) * 0.9
				if not sim.deploy(type, Vector2(x, y)):
					break
				lane += 1
		if not sim.hero_deployed() and sim.hero_pool > 0:
			sim.deploy_hero(Vector2(float(GameDB.MAP_SIZE) * 0.5, 2.5))
		if sim.hero_deployed() and sim.ability_ready():
			sim.use_ability()
		sim.step(STEP)
	return {
		"finished": sim.finished,
		"destruction": sim.destruction,
		"townhall": sim.townhall_destroyed(),
		"loot": sim.loot.duplicate(),
		"stats": sim.stats.duplicate(),
	}



static func estimate(village_data: Dictionary, army: Dictionary) -> float:
	var total: = 0.0
	for k: String in army:
		total += float(army[k])
	return clampf(total / 60.0, 0.0, 1.0)
