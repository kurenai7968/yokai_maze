extends Node

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	print("=== Yokai Maze TD Wave Balance Simulation ===")

	var profiles := [
		{"name": "Zero Meta (Lv.0)", "prof": _make_profile(0, false, [])},
		{"name": "Mid Meta (Lv.3 + 1 Talisman)", "prof": _make_profile(3, false, ["karasu"])},
		{"name": "High Meta (Lv.6 + All Recipes + 2 Talismans)", "prof": _make_profile(6, true, ["kitsune", "karasu"])},
	]

	for entry in profiles:
		print("\n--- Profile: %s ---" % entry["name"])
		for mid in ["shrine_courtyard", "misty_bridge", "torii_labyrinth"]:
			var wins: int = 0
			var avg_wave: float = 0.0
			var avg_hp: float = 0.0
			var air_leaks: int = 0
			var boss_leaks: int = 0
			var seeds := [101, 202, 303, 404, 505]
			for s in seeds:
				var res := BalanceSimulator.simulate_run(mid, entry["prof"], s, 20)
				if res["victory"]:
					wins += 1
				avg_wave += float(res["reached_wave"])
				avg_hp += float(res["shrine_hp"])
				for wl in res["wave_logs"]:
					if wl["is_flying"] and int(wl["hp_lost"]) > 0:
						air_leaks += int(wl["hp_lost"])
					if wl["is_boss"] and int(wl["hp_lost"]) > 0:
						boss_leaks += int(wl["hp_lost"])
			print("  [%s] Wins: %d/%d | AvgWave: %.1f | AvgHP: %.1f | AirLeaks: %d | BossLeaks: %d" % [
				mid, wins, seeds.size(), avg_wave / seeds.size(), avg_hp / seeds.size(), air_leaks, boss_leaks
			])

	get_tree().quit(0)

func _make_profile(tower_lv: int, unlock_all: bool, talismans: Array[String]) -> MetaProfile:
	var p := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	for sid in GameDatabase.base_shikigami_ids:
		p.tower_upgrade_levels[sid] = tower_lv
	if unlock_all:
		for r in GameDatabase.recipes_ordered:
			if not p.unlocked_recipes.has(r.id):
				p.unlocked_recipes.append(r.id)
		p.talisman_slot_count = 2
		p.talisman_power_level = 2
		p.reroll_upgrade_level = 2
	p.set_equipped_talismans(talismans)
	return p
