class_name Battlefield
extends BattleView




var encounter: Dictionary = { }


func begin(village: Dictionary, army: Dictionary, hero_alive: bool, seed_value: int) -> void:
	super.begin(village, army, hero_alive, seed_value)
	encounter = { "seed": seed_value, "army": army.duplicate(), "started": Time.get_unix_time_from_system() }
