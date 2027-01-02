class_name TestDataAndConfigSuite
extends TestSuiteBase

func run() -> void:
	_test_config_and_repositories()
	_test_all_maps_and_pathfinder()
	_test_random_map_generator_and_modes()

func _test_config_and_repositories() -> void:
	print("[Test] Config Layer, JSON Repositories & AppRouter")
	var bal := BalanceConfig.load_from_json(AppConfig.BALANCE_CONFIG_JSON_PATH)
	assert_eq(bal.standard_max_wave, 20, "BalanceConfig loads standard_max_wave=20 from JSON")
	assert_eq(bal.starting_spirit, 60, "BalanceConfig loads starting_spirit=60 from JSON")
	assert_eq(bal.lantern_remove_cost, 15, "BalanceConfig loads lantern_remove_cost=15")
	assert_eq(bal.get_summon_upgrade_cost(1), 35, "BalanceConfig summon upgrade Lv.1 cost is 35")
	assert_eq(bal.get_tower_infuse_cost(0), 25, "BalanceConfig tower infuse Lv.0 cost is 25")
	assert_eq(bal.get_spirit_reroll_cost(0), 20, "BalanceConfig first spirit reroll cost is 20")

	var repo := GameDataRepository.new(bal)
	repo.load_all()
	assert_eq(repo.maps_ordered.size(), 4, "GameDataRepository loads 4 maps from maps.json")
	assert_eq(repo.base_shikigami_ids.size(), 6, "GameDataRepository loads 6 base shikigami from shikigami.json")
	assert_eq(repo.recipes_ordered.size(), 8, "GameDataRepository loads 8 recipes from recipes.json")
	assert_eq(repo.standard_waves.size(), 20, "GameDataRepository loads 20 standard waves from waves.json")
	assert_eq(repo.get_wave(5).is_boss, true, "Wave 5 from JSON is Boss wave")
	assert_eq(repo.get_wave(7).is_flying, true, "Wave 7 from JSON is Flying wave")
	assert_eq(repo.get_wave(25).is_boss, true, "Endless Wave 25 generated dynamically as Boss")

	var router := AppRouter.new(null)
	assert_eq(router.route_to_path(AppRouter.Route.MAIN_MENU), AppConfig.MAIN_MENU_SCENE_PATH, "AppRouter resolves MAIN_MENU path")
	assert_eq(router.route_to_path(AppRouter.Route.BATTLE), AppConfig.BATTLE_SCENE_PATH, "AppRouter resolves BATTLE path")
	router.pending_random_seed = 654321
	assert_eq(router.consume_random_seed(), 654321, "AppRouter consumes random seed once")
	assert_eq(router.consume_random_seed(), 0, "AppRouter clears consumed random seed")

func _test_all_maps_and_pathfinder() -> void:
	print("[Test] All 4 MapData Maps & GridPathfinder")
	assert_eq(App.data_repo.maps_ordered.size(), 4, "4 distinct maps registered in GameDataRepository")

	for m in App.data_repo.maps_ordered:
		var pf_m := GridPathfinder.new()
		pf_m.setup(m)
		assert_true(pf_m.is_path_valid(), "Map %s has valid initial path" % m.id)
		assert_true(pf_m.compute_full_path().size() > 12, "Map %s baseline path has reasonable length" % m.id)
		assert_true(not m.description.is_empty(), "Map %s has description" % m.id)
		assert_true(m.difficulty >= 1 and m.difficulty <= 3, "Map %s difficulty in 1..3" % m.id)

	var m := App.data_repo.get_map("shrine_courtyard")
	var pf := GridPathfinder.new()
	pf.setup(m)

	var initial_path := pf.compute_full_path()
	var obs := m.natural_obstacles[0]
	var prev_obs := pf.preview_placement(obs)
	assert_true(not prev_obs["valid"], "Cannot place on natural obstacle")

	var prev_cp := pf.preview_placement(m.checkpoints[0])
	assert_true(not prev_cp["valid"], "Cannot place on Torii checkpoint")

	var sample_cell := Vector2i(int(initial_path[2].x), int(initial_path[2].y))
	if not m.is_waypoint(sample_cell):
		var prev := pf.preview_placement(sample_cell)
		assert_true(prev["valid"], "Valid cell preview succeeds")
		assert_true(int(prev["delta_steps"]) >= 0, "Blocking path cell does not shorten path")

	var sp := m.spawn_cell
	pf.set_cell_type(sp + Vector2i(0, -1), Enums.CellType.STONE_LANTERN)
	pf.set_cell_type(sp + Vector2i(0, 1), Enums.CellType.STONE_LANTERN)
	var seal_prev := pf.preview_placement(sp + Vector2i(1, 0))
	assert_true(not seal_prev["valid"], "Final wall sealing Spawn is strictly rejected")

	var fly := pf.compute_flying_path()
	assert_eq(fly.size(), m.get_ordered_waypoints().size(), "Flying path visits exact waypoints")

func _test_random_map_generator_and_modes() -> void:
	print("[Test] MapGeneratorService, Seed Determinism, Spacing, Modes & Random Snapshot")
	var m1 := App.map_generator.generate(482913)
	var m2 := App.map_generator.generate(482913)
	assert_true(m1.is_random, "Generated map is flagged as random")
	assert_eq(m1.map_seed, 482913, "Generated map preserves requested seed")
	assert_eq(m1.seed_code(), "#482913", "Formatted 6-digit seed code matches")
	assert_eq(m1.magatama_multiplier, App.balance.random_magatama_multiplier, "Random map applies elevated Magatama multiplier")
	assert_eq(m1.spawn_cell, m2.spawn_cell, "Same seed generates identical spawn")
	assert_eq(m1.goal_cell, m2.goal_cell, "Same seed generates identical goal")
	assert_eq(m1.checkpoints, m2.checkpoints, "Same seed generates identical Torii checkpoints")
	assert_eq(m1.natural_obstacles, m2.natural_obstacles, "Same seed generates identical obstacles")

	var all_valid := true
	for s in range(100100, 100130):
		var rm := App.map_generator.generate(s)
		if not App.map_generator.validate_map(rm):
			all_valid = false
			break
	assert_true(all_valid, "30 generated random maps all pass Torii spacing & path validation")

	assert_eq(MetaProfile.calculate_run_reward(10, false, 1.0), 80, "Standard 10-wave reward is 80")
	assert_eq(MetaProfile.calculate_run_reward(10, false, 1.25), 100, "Random 1.25x 10-wave reward is 100")
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	assert_true(not prof.has_cleared_any(), "Endless mode is locked before clearing W20")
	prof.record_map_progress("random", 20, true)
	assert_true(prof.has_cleared_any(), "Clearing W20 unlocks Endless mode")

	var rc_endless := new_scope()
	rc_endless.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 55, Enums.RunMode.ENDLESS)
	assert_eq(rc_endless.state.run_mode, Enums.RunMode.ENDLESS, "RunState tracks ENDLESS run_mode")
	assert_true(rc_endless.state.endless_mode, "ENDLESS run_mode activates endless_mode immediately")

	var rc_rand := new_scope()
	rc_rand.build_pick.start_new_run(m1, prof, 77, Enums.RunMode.RANDOM)
	rc_rand.state.wave_number = 4
	var snap := rc_rand.snapshot.to_snapshot(rc_rand.state)
	var rc_restored := new_scope()
	assert_true(rc_restored.snapshot.load_from_snapshot(snap, rc_restored.state, rc_restored.pathfinder, rc_restored.events, prof), "Random map snapshot restores cleanly")
	assert_eq(rc_restored.state.run_mode, Enums.RunMode.RANDOM, "Restored snapshot preserves RANDOM run_mode")
	assert_eq(rc_restored.state.map_data.map_seed, 482913, "Restored snapshot preserves random map seed")
	assert_eq(rc_restored.state.map_data.checkpoints, m1.checkpoints, "Restored snapshot preserves random checkpoints")
	assert_eq(rc_restored.state.map_data.natural_obstacles, m1.natural_obstacles, "Restored snapshot preserves random obstacles")
	assert_eq(rc_restored.state.map_data.magatama_multiplier, App.balance.random_magatama_multiplier, "Restored snapshot preserves Magatama multiplier")
