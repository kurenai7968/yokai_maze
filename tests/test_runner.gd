extends Node

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== Yokai Maze TD Headless Unit Tests ===")
	App.initialize_if_needed()
	GameDatabase.initialize_if_needed()
	SoundManager.initialize_if_needed()
	ArtRegistry.initialize_if_needed()

	_test_all_maps_and_pathfinder()
	_test_random_map_generator_and_modes()
	_test_emergency_anti_block_fallback()
	_test_draw_engine()
	_test_synthesis_engine()
	_test_spirit_economy_overhaul()
	_test_run_controller_rules()
	_test_targeting_stats_and_highlights()
	_test_countdown_and_skip_compensation()
	_test_meta_and_snapshot_persistence()
	_test_audio_art_and_ui_scenes()
	_test_mobile_ui_ux_polish()
	_test_full_20_wave_simulation_smoke()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _new_scope() -> BattleScope:
	App.initialize_if_needed()
	return App.create_battle_scope()

func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)

func _assert_eq(actual, expected, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])

func _test_all_maps_and_pathfinder() -> void:
	print("[Test] All 4 MapData Maps & GridPathfinder")
	_assert_eq(GameDatabase.maps_ordered.size(), 4, "4 distinct maps registered in GameDatabase")

	for m in GameDatabase.maps_ordered:
		var pf_m := GridPathfinder.new()
		pf_m.setup(m)
		_assert_true(pf_m.is_path_valid(), "Map %s has valid initial path" % m.id)
		_assert_true(pf_m.compute_full_path().size() > 12, "Map %s baseline path has reasonable length" % m.id)
		_assert_true(not m.description.is_empty(), "Map %s has description" % m.id)
		_assert_true(m.difficulty >= 1 and m.difficulty <= 3, "Map %s difficulty in 1..3" % m.id)

	var m := GameDatabase.get_map("shrine_courtyard")
	var pf := GridPathfinder.new()
	pf.setup(m)

	var initial_path := pf.compute_full_path()
	var obs := m.natural_obstacles[0]
	var prev_obs := pf.preview_placement(obs)
	_assert_true(not prev_obs["valid"], "Cannot place on natural obstacle")

	var prev_cp := pf.preview_placement(m.checkpoints[0])
	_assert_true(not prev_cp["valid"], "Cannot place on Torii checkpoint")

	var sample_cell := Vector2i(int(initial_path[2].x), int(initial_path[2].y))
	if not m.is_waypoint(sample_cell):
		var prev := pf.preview_placement(sample_cell)
		_assert_true(prev["valid"], "Valid cell preview succeeds")
		_assert_true(int(prev["delta_steps"]) >= 0, "Blocking path cell does not shorten path")

	var sp := m.spawn_cell
	pf.set_cell_type(sp + Vector2i(0, -1), Enums.CellType.STONE_LANTERN)
	pf.set_cell_type(sp + Vector2i(0, 1), Enums.CellType.STONE_LANTERN)
	var seal_prev := pf.preview_placement(sp + Vector2i(1, 0))
	_assert_true(not seal_prev["valid"], "Final wall sealing Spawn is strictly rejected")

	var fly := pf.compute_flying_path()
	_assert_eq(fly.size(), m.get_ordered_waypoints().size(), "Flying path visits exact waypoints")

func _test_random_map_generator_and_modes() -> void:
	print("[Test] MapGenerator, Seed Determinism, Spacing, Modes & Random Snapshot")
	var m1 := MapGenerator.generate(482913)
	var m2 := MapGenerator.generate(482913)
	_assert_true(m1.is_random, "Generated map is flagged as random")
	_assert_eq(m1.map_seed, 482913, "Generated map preserves requested seed")
	_assert_eq(m1.seed_code(), "#482913", "Formatted 6-digit seed code matches")
	_assert_eq(m1.magatama_multiplier, MapGenerator.RANDOM_MAGATAMA_MULTIPLIER, "Random map applies elevated Magatama multiplier")
	_assert_eq(m1.spawn_cell, m2.spawn_cell, "Same seed generates identical spawn")
	_assert_eq(m1.goal_cell, m2.goal_cell, "Same seed generates identical goal")
	_assert_eq(m1.checkpoints, m2.checkpoints, "Same seed generates identical Torii checkpoints")
	_assert_eq(m1.natural_obstacles, m2.natural_obstacles, "Same seed generates identical obstacles")

	var all_valid := true
	for s in range(100100, 100130):
		var rm := MapGenerator.generate(s)
		if not MapGenerator.validate_map(rm):
			all_valid = false
			break
	_assert_true(all_valid, "30 generated random maps all pass Torii spacing & path validation")

	# Magatama multiplier math & Endless unlock
	_assert_eq(MetaProfile.calculate_run_reward(10, false, 1.0), 80, "Standard 10-wave reward is 80")
	_assert_eq(MetaProfile.calculate_run_reward(10, false, 1.25), 100, "Random 1.25x 10-wave reward is 100")
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	_assert_true(not prof.has_cleared_any(), "Endless mode is locked before clearing W20")
	prof.record_map_progress("random", 20, true)
	_assert_true(prof.has_cleared_any(), "Clearing W20 unlocks Endless mode")

	# Endless mode direct launch & Random map snapshot round-trip
	var rc_endless := _new_scope()
	rc_endless.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 55, Enums.RunMode.ENDLESS)
	_assert_eq(rc_endless.state.run_mode, Enums.RunMode.ENDLESS, "RunController tracks ENDLESS run_mode")
	_assert_true(rc_endless.state.endless_mode, "ENDLESS run_mode activates endless_mode immediately")

	var rc_rand := _new_scope()
	rc_rand.build_pick.start_new_run(m1, prof, 77, Enums.RunMode.RANDOM)
	rc_rand.state.wave_number = 4
	var snap := rc_rand.snapshot.to_snapshot(rc_rand.state)
	var rc_restored := _new_scope()
	_assert_true(rc_restored.snapshot.load_from_snapshot(snap, rc_restored.state, rc_restored.pathfinder, rc_restored.events, prof), "Random map snapshot restores cleanly")
	_assert_eq(rc_restored.state.run_mode, Enums.RunMode.RANDOM, "Restored snapshot preserves RANDOM run_mode")
	_assert_eq(rc_restored.state.map_data.map_seed, 482913, "Restored snapshot preserves random map seed")
	_assert_eq(rc_restored.state.map_data.checkpoints, m1.checkpoints, "Restored snapshot preserves random checkpoints")
	_assert_eq(rc_restored.state.map_data.natural_obstacles, m1.natural_obstacles, "Restored snapshot preserves random obstacles")
	_assert_eq(rc_restored.state.map_data.magatama_multiplier, MapGenerator.RANDOM_MAGATAMA_MULTIPLIER, "Restored snapshot preserves Magatama multiplier")

func _test_emergency_anti_block_fallback() -> void:
	print("[Test] Emergency Anti-Block Fallback")
	var rc := _new_scope()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 42)

	var sp := rc.state.map_data.spawn_cell
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(0, -1))
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(0, 1))
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(1, 0))
	_assert_true(not rc.pathfinder.is_path_valid(), "Path is blocked after debug surround")

	var broken := rc.build_pick.ensure_path_or_break_blockers()
	_assert_true(broken.size() >= 1, "Emergency fallback broke at least 1 blocker")
	_assert_true(rc.pathfinder.is_path_valid(), "Path is restored after emergency fallback")

func _test_draw_engine() -> void:
	print("[Test] DrawService")
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())

	var d1 := DrawService.new(12345)
	var d2 := DrawService.new(12345)
	var r1 := d1.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	var r2 := d2.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	_assert_eq(r1["shikigami_id"], r2["shikigami_id"], "Same seed yields same shikigami")
	_assert_eq(r1["tier"], r2["tier"], "Same seed yields same tier")

	d1.enqueue_forced_draw("raiju", Enums.Tier.GOLD)
	var rf := d1.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	_assert_eq(rf["shikigami_id"], "raiju", "Forced draw returns requested shikigami")
	_assert_eq(rf["tier"], Enums.Tier.GOLD, "Forced draw returns requested tier")

	prof.magatama = 500
	prof.upgrade_weight_talent("kitsune")
	prof.upgrade_weight_talent("kitsune")
	prof.set_equipped_talismans(["kitsune"])
	var weights := d1.get_effective_weights(GameDatabase.base_shikigami_ids, prof)
	_assert_true(float(weights["kitsune"]) > float(weights["kappa"]) * 1.7, "Talent + Talisman significantly boosts kitsune weight")

	var d_low := DrawService.new(777)
	var high_in_w1: int = 0
	for _i in range(200):
		var roll := d_low.roll_one(1, GameDatabase.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_w1 += 1
	_assert_eq(high_in_w1, 0, "Wave 1 never rolls GOLD or DIVINE")

	var d_high := DrawService.new(777)
	var high_in_w20: int = 0
	for _i in range(200):
		var roll := d_high.roll_one(20, GameDatabase.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_w20 += 1
	_assert_true(high_in_w20 > 100, "Wave 20 naturally rolls majority GOLD/DIVINE")

func _test_synthesis_engine() -> void:
	print("[Test] SynthesisService")
	var cands_4: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.PAPER, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.PAPER, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.PAPER, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.PAPER, Vector2i(4, 1), true),
	]
	var opts_4 := SynthesisService.get_same_round_merge_options(cands_4)
	_assert_eq(opts_4.size(), 2, "4 identical PAPER candidates offer 2 merge options (+1 and +2)")

	var cands_div: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.DIVINE, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.DIVINE, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.DIVINE, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.DIVINE, Vector2i(4, 1), true),
	]
	_assert_eq(SynthesisService.get_same_round_merge_options(cands_div).size(), 0, "DIVINE candidates cannot merge further")

	var defaults := GameDatabase.get_default_unlocked_recipe_ids()
	var board: Array[TowerInstance] = [
		TowerInstance.create(10, "kitsune", Enums.Tier.VERMILION, Vector2i(2, 2), false),
	]
	var eval1 := SynthesisService.evaluate_recipes(board, GameDatabase.recipes_ordered, defaults)
	_assert_eq(eval1["craftable"].size(), 0, "Only 1 ingredient is not craftable yet")
	_assert_true(eval1["missing_one"].size() >= 1, "Kyubi recipe appears in missing_one")

	board.append(TowerInstance.create(11, "yukionna", Enums.Tier.PAPER, Vector2i(2, 3), false))
	var eval2 := SynthesisService.evaluate_recipes(board, GameDatabase.recipes_ordered, defaults)
	_assert_eq(eval2["craftable"].size(), 1, "Kyubi recipe becomes craftable with both ingredients")
	_assert_eq(eval2["craftable"][0]["recipe"].id, "recipe_kyubi", "Craftable recipe is recipe_kyubi")

func _test_spirit_economy_overhaul() -> void:
	print("[Test] Spirit Economy Overhaul: >= Recipes, Over-Tier Infuse, Infinite Barrier, Tower Infuse & Spirit Reroll")
	var rc := _new_scope()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 303)

	# 1. >= min tier recipe matching + over-tier & inherited infuse bonus
	# Kyubi requires kitsune(VERMILION+) + yukionna(PAPER+)
	var t_kit := TowerInstance.create(10, "kitsune", Enums.Tier.GOLD, Vector2i(3, 3), false)  # +1 over VERMILION
	t_kit.infuse_level = 1
	var t_yuki := TowerInstance.create(11, "yukionna", Enums.Tier.VERMILION, Vector2i(4, 3), false)  # +1 over PAPER
	rc.state.towers = [t_kit, t_yuki]
	rc.pathfinder.set_cell_type(t_kit.cell, Enums.CellType.TOWER)
	rc.pathfinder.set_cell_type(t_yuki.cell, Enums.CellType.TOWER)

	var eval := rc.economy.evaluate_current_recipes()
	_assert_eq(eval["craftable"].size(), 1, "Higher-tier materials (>= min tier) qualify for Kyubi recipe")
	_assert_eq(int(eval["craftable"][0]["over_tier_bonus"]), 2, "Over-tier bonus equals +2 (1 from Gold Kitsune + 1 from Vermilion Yukionna)")
	_assert_eq(int(eval["craftable"][0]["total_infuse_bonus"]), 3, "Total infuse bonus includes +1 inherited infuse level")
	_assert_true(rc.economy.synthesize_recipe("recipe_kyubi", 10), "Synthesizing with higher-tier materials succeeds")
	var kyubi := rc.state.get_tower_by_id(10)
	_assert_eq(kyubi.shikigami_id, "kyubi", "Primary tower upgraded to Kyubi")
	_assert_eq(kyubi.infuse_level, 3, "Resulting Kyubi received +3 bonus infuse levels")

	# 2. Single-tower infuse & infinite global barrier array damage scaling
	var dmg_before := rc.economy.get_tower_effective_damage(kyubi)
	rc.state.spirit = 5000
	var inf_cost := GameDatabase.get_tower_infuse_cost(kyubi.infuse_level)
	_assert_true(rc.economy.infuse_tower(kyubi.instance_id), "Single-tower infuse succeeds")
	_assert_eq(kyubi.infuse_level, 4, "Tower infuse_level incremented to 4")
	_assert_eq(rc.state.spirit, 5000 - inf_cost, "Single-tower infuse deducted exact Spirit cost")
	_assert_true(rc.economy.get_tower_effective_damage(kyubi) > dmg_before, "Single-tower infuse increases effective damage")

	var dmg_pre_barrier := rc.economy.get_tower_effective_damage(kyubi)
	for _lv in range(7):
		_assert_true(rc.economy.upgrade_summon_array(), "Infinite global barrier array upgrades smoothly past Lv.6")
	_assert_eq(rc.state.summon_level, 8, "Barrier array reached Lv.8 with no hard cap")
	_assert_true(rc.economy.get_tower_effective_damage(kyubi) > dmg_pre_barrier * 1.7, "Barrier array Lv.8 boosts global tower damage by +84%")

	# Snapshot preserves infuse_level and uncapped summon_level
	var snap := rc.snapshot.to_snapshot(rc.state)
	var rc_snap := _new_scope()
	_assert_true(rc_snap.snapshot.load_from_snapshot(snap, rc_snap.state, rc_snap.pathfinder, rc_snap.events, prof), "Snapshot with infused tower & Lv.8 barrier loads cleanly")
	_assert_eq(rc_snap.state.summon_level, 8, "Snapshot preserves uncapped summon_level = 8")
	_assert_eq(rc_snap.state.get_tower_by_id(10).infuse_level, 4, "Snapshot preserves tower infuse_level = 4")

func _test_run_controller_rules() -> void:
	print("[Test] RunController Lifecycle, Reroll & Combat Rules")
	var rc := _new_scope()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 99)

	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("yukionna", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kodama", Enums.Tier.PAPER)

	_assert_true(rc.build_pick.place_candidate(Vector2i(1, 1)) != null, "Place candidate 1")
	_assert_true(rc.build_pick.place_candidate(Vector2i(1, 2)) != null, "Place candidate 2")
	_assert_true(rc.build_pick.place_candidate(Vector2i(1, 3)) != null, "Place candidate 3")
	_assert_eq(rc.state.phase, Enums.RunPhase.BUILD, "Still in BUILD after 3 placements")
	_assert_true(rc.build_pick.place_candidate(Vector2i(1, 4)) != null, "Place candidate 4")
	_assert_eq(rc.state.phase, Enums.RunPhase.PICK, "Transitions to PICK after 4 placements")

	var before_cells: Array[Vector2i] = []
	for c in rc.state.get_candidates():
		before_cells.append(c.cell)
	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("raiju", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("karasu", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	_assert_true(rc.build_pick.reroll_candidates(), "Free 改命 reroll succeeds when charges > 0")
	_assert_eq(rc.state.rerolls_remaining, 0, "Free 改命 decrements remaining count")
	var sp_before_reroll: int = rc.state.spirit
	var sp_reroll_cost: int = rc.build_pick.get_next_reroll_spirit_cost()
	_assert_eq(sp_reroll_cost, GameDatabase.SPIRIT_REROLL_BASE_COST, "First Spirit reroll costs base 20 Spirit")
	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("raiju", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("karasu", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	_assert_true(rc.build_pick.reroll_candidates(), "Spirit reroll succeeds after free 改命 is depleted")
	_assert_eq(rc.state.spirit, sp_before_reroll - sp_reroll_cost, "Spirit reroll deducts Spirit cost")
	_assert_eq(rc.build_pick.get_next_reroll_spirit_cost(), GameDatabase.SPIRIT_REROLL_BASE_COST + GameDatabase.SPIRIT_REROLL_STEP_COST, "Second Spirit reroll cost escalates")
	rc.state.spirit = 5
	_assert_true(not rc.build_pick.reroll_candidates(), "Spirit reroll fails when Spirit is insufficient")
	rc.state.spirit = sp_before_reroll - sp_reroll_cost
	var after_cells: Array[Vector2i] = []
	for c in rc.state.get_candidates():
		after_cells.append(c.cell)
	_assert_eq(after_cells, before_cells, "Reroll preserves candidate grid cells")

	var keep_id: int = rc.state.get_candidates()[0].instance_id
	_assert_true(rc.build_pick.keep_candidate(keep_id), "Keep candidate succeeds")
	_assert_eq(rc.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT after pick")
	_assert_eq(rc.state.stone_lanterns.size(), 3, "Other 3 candidates became stone lanterns")

	_assert_true(rc.build_pick.place_candidate(Vector2i(2, 2)) == null, "Cannot place tower during COMBAT")
	rc.state.spirit = 200
	_assert_true(not rc.economy.remove_stone_lantern(rc.state.stone_lanterns[0]), "Cannot remove stone lantern during COMBAT")

	_assert_true(rc.economy.upgrade_summon_array(), "Can upgrade summon array during COMBAT")
	_assert_eq(rc.state.summon_level, 2, "Summon level increased to 2 during COMBAT")

	var extra := TowerInstance.create(999, "yukionna", Enums.Tier.PAPER, Vector2i(2, 2), false)
	rc.state.towers.append(extra)
	rc.pathfinder.set_cell_type(extra.cell, Enums.CellType.TOWER)
	var lanterns_before: int = rc.state.stone_lanterns.size()
	_assert_true(rc.economy.synthesize_recipe("recipe_kyubi"), "Can synthesize Great Yokai during COMBAT")
	_assert_eq(rc.state.stone_lanterns.size(), lanterns_before + 1, "Consumed ingredient cell turned into Stone Lantern")
	_assert_true(rc.pathfinder.is_path_valid(), "Maze path remains intact after mid-combat synthesis")

	rc.combat.set_battle_speed(3.0)
	_assert_eq(rc.state.battle_speed, 3.0, "Battle speed set to 3x")
	rc.combat.set_paused(true)
	var pending_while_paused: int = rc.state.pending_spawn_count
	rc.combat.step_combat(1.0)
	_assert_eq(rc.state.pending_spawn_count, pending_while_paused, "Paused combat does not spawn or advance enemies")
	rc.combat.set_paused(false)
	var initial_pending: int = rc.state.pending_spawn_count
	var spirit_before_combat: int = rc.state.spirit
	rc.combat.step_combat(0.05)
	_assert_eq(rc.state.pending_spawn_count, initial_pending - 1, "Combat spawns first enemy")
	_assert_true(rc.state.enemies.size() == 1, "Spawned enemy is active on board")
	for _s in range(20):
		rc.combat.step_combat(0.1)
	_assert_true(rc.state.spirit > spirit_before_combat, "Slaying enemies awards Spirit energy")

	rc.combat.debug_jump_to_wave(7)
	_assert_true(rc.combat.get_upcoming_wave().is_flying, "Wave 7 is flagged as flying for BUILD warning")

func _test_targeting_stats_and_highlights() -> void:
	print("[Test] Tower Targeting Priority, Damage Stats, Recipe Highlights & Great Yokai Meta Scaling")
	var rc := _new_scope()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	prof.tower_upgrade_levels["kitsune"] = 4
	prof.tower_upgrade_levels["yukionna"] = 2
	_assert_eq(GameDatabase.get_effective_meta_level("kyubi", prof), 3, "Kyubi inherits rounded avg meta level (4+2)/2 = 3")

	rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 77)
	var t_kit := TowerInstance.create(10, "kitsune", Enums.Tier.VERMILION, Vector2i(5, 5), false)
	var t_kod := TowerInstance.create(11, "kodama", Enums.Tier.PAPER, Vector2i(6, 5), false)
	rc.state.towers.append(t_kit)
	rc.state.towers.append(t_kod)

	# Recipe highlight lookup
	var hl_ids := rc.economy.get_recipe_matching_tower_ids("recipe_kyubi")
	_assert_eq(hl_ids.size(), 1, "Recipe highlight finds 1 existing ingredient for Kyubi")
	_assert_eq(hl_ids[0], 10, "Recipe highlight returns exact Kitsune instance_id")

	# Cycling priority skips AIR_FIRST for GROUND_ONLY kodama
	rc.economy.set_tower_target_priority(11, Enums.TargetPriority.LOWEST_HP)
	var after_cycle := rc.economy.cycle_tower_target_priority(11)
	_assert_eq(after_cycle, Enums.TargetPriority.FIRST, "Ground-only Kodama skips AIR_FIRST when cycling priority")

	# HIGHEST_HP targets tankier enemy over closer weaker enemy
	rc.state.phase = Enums.RunPhase.COMBAT
	rc.state.active_wave = GameDatabase.get_wave(1)
	rc.state.pending_spawn_count = 0
	rc.economy.set_tower_target_priority(10, Enums.TargetPriority.HIGHEST_HP)

	var e_weak := EnemyInstance.new()
	e_weak.enemy_id = 1
	e_weak.hp = 20.0
	e_weak.max_hp = 20.0
	e_weak.position = Vector2(5, 4)
	e_weak.path = PackedVector2Array([Vector2(5, 4), Vector2(18, 4)])
	e_weak.path_index = 1
	e_weak.distance_traveled = 10.0

	var e_tank := EnemyInstance.new()
	e_tank.enemy_id = 2
	e_tank.hp = 500.0
	e_tank.max_hp = 500.0
	e_tank.position = Vector2(5, 6)
	e_tank.path = PackedVector2Array([Vector2(5, 6), Vector2(18, 6)])
	e_tank.path_index = 1
	e_tank.distance_traveled = 2.0

	rc.state.enemies = [e_weak, e_tank]
	rc.combat.step_combat(0.05)
	_assert_true(e_tank.hp < 500.0, "HIGHEST_HP priority hits tankier enemy")
	_assert_true(t_kit.total_damage_dealt > 0.0, "Tower tracks cumulative damage dealt")

func _test_meta_and_snapshot_persistence() -> void:
	print("[Test] MetaProfile, SaveManager & Run Snapshot")
	var orig_prof_path := SaveManager.profile_path
	var orig_snap_path := SaveManager.snapshot_path
	SaveManager.profile_path = "user://unit_test_profile.json"
	SaveManager.snapshot_path = "user://unit_test_snapshot.json"

	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	prof.magatama = 400
	prof.sfx_muted = true
	prof.bgm_muted = true
	prof.tutorial_completed = true
	prof.record_map_progress("shrine_courtyard", 20, true)
	prof.record_map_progress("misty_bridge", 26, true)
	_assert_eq(prof.get_map_stamp("shrine_courtyard"), "完", "Cleared W20 map receives '完' stamp")
	_assert_eq(prof.get_map_stamp("misty_bridge"), "極", "Endless W25+ map receives '極' stamp")
	_assert_eq(prof.get_map_stamp("bamboo_scroll"), "", "Unplayed map has empty stamp")
	_assert_true(prof.upgrade_tower("kitsune"), "Upgrade tower succeeds")
	_assert_true(prof.upgrade_weight_talent("kitsune"), "Upgrade weight talent succeeds")
	var spent := prof.weight_talent_spent
	_assert_true(spent > 0, "Weight talent spent tracked")
	var mag_before_reset := prof.magatama
	var refunded := prof.reset_weight_talents()
	_assert_eq(refunded, spent, "Free weight talent reset refunds 100%")
	_assert_eq(prof.magatama, mag_before_reset + spent, "Magatama restored after reset")
	_assert_true(prof.upgrade_reroll_count(), "Upgrade reroll count succeeds")
	_assert_eq(prof.get_max_rerolls(), 2, "Max rerolls increased to 2")
	_assert_true(prof.unlock_recipe(GameDatabase.recipes_by_id["recipe_raijin"]), "Unlock Raijin recipe succeeds")

	_assert_true(SaveManager.save_profile(prof), "Save profile to disk")
	var loaded := SaveManager.load_profile()
	_assert_eq(loaded.get_tower_upgrade_level("kitsune"), 1, "Loaded tower upgrade level matches")
	_assert_eq(loaded.get_max_rerolls(), 2, "Loaded reroll upgrade matches")
	_assert_true(loaded.is_recipe_unlocked("recipe_raijin"), "Loaded unlocked recipe matches")
	_assert_true(loaded.sfx_muted, "Loaded sfx_muted preference persists")
	_assert_true(loaded.bgm_muted, "Loaded bgm_muted preference persists")
	_assert_true(loaded.tutorial_completed, "Loaded tutorial_completed preference persists")
	_assert_eq(loaded.get_map_stamp("shrine_courtyard"), "完", "Persisted '完' map stamp matches")
	_assert_eq(loaded.get_map_stamp("misty_bridge"), "極", "Persisted '極' map stamp matches")
	_assert_eq(int(loaded.get_map_record("misty_bridge")["best_wave"]), 26, "Persisted best wave record matches")

	var rc := _new_scope()
	rc.build_pick.start_new_run(GameDatabase.get_map("misty_bridge"), loaded, 555)
	rc.state.wave_number = 6
	rc.state.spirit = 185
	rc.state.shrine_hp = 17
	rc.state.summon_level = 3
	var t := TowerInstance.create(1, "kitsune", Enums.Tier.GOLD, Vector2i(4, 4), false, Enums.TargetPriority.HIGHEST_HP)
	t.total_damage_dealt = 1234.5
	t.kills = 12
	rc.state.towers.append(t)
	rc.pathfinder.set_cell_type(t.cell, Enums.CellType.TOWER)
	rc.state.stone_lanterns.append(Vector2i(4, 6))
	rc.pathfinder.set_cell_type(Vector2i(4, 6), Enums.CellType.STONE_LANTERN)

	_assert_true(SaveManager.save_run_snapshot(rc.snapshot.to_snapshot(rc.state)), "Save run snapshot")
	var summary := SaveManager.get_snapshot_summary()
	_assert_true(bool(summary["exists"]), "Snapshot summary reports exists")
	_assert_eq(summary["map_id"], "misty_bridge", "Snapshot summary reports map_id")
	_assert_eq(int(summary["wave_number"]), 6, "Snapshot summary reports wave_number")

	var rc2 := _new_scope()
	_assert_true(rc2.snapshot.load_from_snapshot(SaveManager.load_run_snapshot(), rc2.state, rc2.pathfinder, rc2.events, loaded), "Load run snapshot succeeds")
	_assert_eq(rc2.state.wave_number, 6, "Snapshot restored wave number")
	_assert_eq(rc2.state.spirit, 185, "Snapshot restored spirit")
	_assert_eq(rc2.state.shrine_hp, 17, "Snapshot restored shrine HP")
	_assert_eq(rc2.state.summon_level, 3, "Snapshot restored summon level")
	_assert_eq(rc2.state.towers.size(), 1, "Snapshot restored towers")
	_assert_eq(rc2.state.towers[0].target_priority, Enums.TargetPriority.HIGHEST_HP, "Snapshot restored tower target_priority")
	_assert_eq(rc2.state.towers[0].kills, 12, "Snapshot restored tower kills")
	_assert_eq(rc2.state.stone_lanterns.size(), 1, "Snapshot restored stone lanterns")
	_assert_true(rc2.pathfinder.is_path_valid(), "Snapshot restored valid path")

	SaveManager.clear_run_snapshot()
	if FileAccess.file_exists(SaveManager.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.profile_path))
	SaveManager.profile_path = orig_prof_path
	SaveManager.snapshot_path = orig_snap_path

func _test_audio_art_and_ui_scenes() -> void:
	print("[Test] SoundManager, ArtRegistry, SumiTheme & Scenes")
	for sfx_id in ["tap", "place", "keep", "merge", "synthesize", "reroll", "wave_start", "boss_incoming", "victory", "defeat"]:
		_assert_true(SoundManager.is_sound_loaded(sfx_id), "SFX clip '%s' synthesized" % sfx_id)
	_assert_true(SoundManager.is_bgm_loaded(), "Pentatonic Koto BGM loop synthesized")

	_assert_true(ArtRegistry.get_washi_texture() != null, "Washi paper texture loaded")
	_assert_true(ArtRegistry.get_menu_bg() != null, "Main menu Sumi-e backdrop loaded")
	_assert_true(ArtRegistry.get_panel_frame() != null, "9-slice Sumi-e panel frame loaded")
	_assert_true(ArtRegistry.get_title_crest() != null, "Title Torii crest emblem loaded")
	var cjk_font := ArtRegistry.get_custom_font()
	_assert_true(cjk_font != null, "Embedded Traditional Chinese NotoSerifTC font loaded")
	if cjk_font != null:
		_assert_true(cjk_font.has_char("百".unicode_at(0)), "Font contains Traditional Chinese glyph '百'")
		_assert_true(cjk_font.has_char("狐".unicode_at(0)), "Font contains Traditional Chinese glyph '狐'")
		_assert_true(cjk_font.has_char("結".unicode_at(0)), "Font contains Traditional Chinese glyph '結'")
	for sid in GameDatabase.shikigami_by_id.keys():
		_assert_true(ArtRegistry.has_custom_shikigami_sprite(sid), "Shikigami/Great Yokai sprite loaded: %s" % sid)
		_assert_true(ArtRegistry.get_shikigami_portrait(sid) != null, "Shikigami/Great Yokai portrait loaded: %s" % sid)
	_assert_true(ArtRegistry.get_enemy_sprite_for("ink_wisp", false, false) != null, "Ground enemy sprite ink_wisp loaded")
	_assert_true(ArtRegistry.get_enemy_sprite_for("paper_crane_spirit", false, true) != null, "Flying enemy sprite paper_crane_spirit loaded")
	_assert_true(ArtRegistry.get_enemy_sprite_for("ink_boss_20", true, false) != null, "Boss enemy sprite resolves to ink_boss")
	_assert_true(ArtRegistry.get_enemy_sprite_for("endless_25", true, false) != null, "Endless boss resolves to ink_boss")
	for tid in ["torii", "shrine", "stone_lantern", "boulder"]:
		_assert_true(ArtRegistry.get_tile_sprite(tid) != null, "Sumi-e tile sprite loaded: %s" % tid)
	for icon_name in ["app_icon.png", "android_adaptive_fg.png", "android_adaptive_bg.png", "boot_splash.png"]:
		_assert_true(ResourceLoader.exists("res://assets/icons/" + icon_name), "Mobile icon/splash exists: %s" % icon_name)

	# SafeAreaHelper inset conversion math (e.g. iPhone Dynamic Island landscape cutout)
	var insets := SafeAreaHelper.compute_insets(Rect2i(118, 0, 2296, 1110), Vector2i(2532, 1170), Vector2(1280, 720))
	_assert_true(float(insets["left"]) > 50.0 and float(insets["right"]) > 50.0, "SafeAreaHelper computes horizontal notch insets")
	_assert_true(float(insets["bottom"]) > 30.0, "SafeAreaHelper computes bottom home-bar inset")
	var zero_insets := SafeAreaHelper.compute_insets(Rect2i(0, 0, 1280, 720), Vector2i(1280, 720), Vector2(1280, 720))
	_assert_eq(float(zero_insets["left"]), 0.0, "SafeAreaHelper returns 0 inset when full screen is safe")
	_assert_eq(ArtRegistry.get_shikigami_sprite_path("kitsune"), "res://assets/sprites/shikigami/kitsune.png", "Art pipeline path convention matches")
	var spec := ArtRegistry.get_pipeline_spec()
	_assert_true(spec.has("palette"), "Art pipeline spec exposes palette")

	var t := SumiTheme.create_theme()
	_assert_true(t != null and t is Theme, "SumiTheme creates valid Theme")

	var battle_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	_assert_true(battle_packed != null, "battle_scene.tscn loads cleanly")

	var menu_packed := load("res://scenes/menu/main_menu.tscn") as PackedScene
	_assert_true(menu_packed != null, "main_menu.tscn loads cleanly")

	# Instantiate MainMenu and BattleScene briefly with isolated test save paths
	var orig_prof_path := SaveManager.profile_path
	var orig_snap_path := SaveManager.snapshot_path
	SaveManager.profile_path = "user://unit_test_scene_profile.json"
	SaveManager.snapshot_path = "user://unit_test_scene_snapshot.json"

	var menu_inst: Node = menu_packed.instantiate()
	add_child(menu_inst)
	_assert_true(menu_inst != null, "MainMenu instantiates cleanly")
	menu_inst.queue_free()

	var battle_inst: Node = battle_packed.instantiate()
	add_child(battle_inst)
	_assert_true(battle_inst != null, "BattleScene instantiates cleanly")
	var bv := battle_inst.get_node("BoardView") as BoardView
	bv.zoom_in()
	_assert_true(bv.zoom_level > 1.0, "BoardView zoom_in increases zoom_level")
	bv.reset_view()
	_assert_eq(bv.zoom_level, 1.0, "BoardView reset_view restores 1.0x zoom")
	battle_inst.queue_free()

	var mvp_rc := _new_scope()
	mvp_rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids()), 12)
	var mt1 := TowerInstance.create(1, "kitsune", Enums.Tier.PAPER, Vector2i(2, 2), false)
	mt1.total_damage_dealt = 120.0
	var mt2 := TowerInstance.create(2, "kyubi", Enums.Tier.DIVINE, Vector2i(3, 2), false)
	mt2.total_damage_dealt = 980.0
	mvp_rc.state.towers = [mt1, mt2]
	var mvps := mvp_rc.state.get_mvp_towers(4)
	_assert_eq(mvps[0].instance_id, 2, "get_mvp_towers ranks highest damage tower first")

	SaveManager.clear_run_snapshot()
	if FileAccess.file_exists(SaveManager.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.profile_path))
	SaveManager.profile_path = orig_prof_path
	SaveManager.snapshot_path = orig_snap_path

func _test_mobile_ui_ux_polish() -> void:
	print("[Test] Mobile UI/UX: Lobby Pages, Overlay Cards, Recipe Panel & Modal Pause")
	var orig_prof_path := SaveManager.profile_path
	var orig_snap_path := SaveManager.snapshot_path
	SaveManager.profile_path = "user://unit_test_uiux_profile.json"
	SaveManager.snapshot_path = "user://unit_test_uiux_snapshot.json"
	SaveManager.load_profile()

	var menu_packed := load("res://scenes/menu/main_menu.tscn") as PackedScene
	var menu_inst: Node = menu_packed.instantiate()
	add_child(menu_inst)
	_assert_true(menu_inst.get("_lobby_page") != null, "MainMenu builds lobby page")
	_assert_true(bool(menu_inst.get("_lobby_page").visible), "MainMenu starts on lobby page")
	_assert_true(menu_inst.get("_mode_page") != null, "MainMenu builds mode-select page")
	_assert_true(not bool(menu_inst.get("_mode_page").visible), "Mode-select page starts hidden")
	menu_inst.call("_on_start_pressed")
	_assert_true(bool(menu_inst.get("_on_mode_page")), "開始遊戲 switches to mode-select page")
	_assert_true(bool(menu_inst.get("_mode_page").visible), "Mode-select page becomes visible")
	_assert_true(not bool(menu_inst.get("_lobby_page").visible), "Lobby page hides on mode select")
	menu_inst.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_assert_true(not bool(menu_inst.get("_on_mode_page")), "Back request returns from mode-select to lobby")
	_assert_true(bool(menu_inst.get("_lobby_page").visible), "Lobby page restores after back")

	var shrine := MetaShrineOverlay.new()
	add_child(shrine)
	shrine.open(null)
	_assert_true(shrine.visible, "MetaShrineOverlay opens with null profile fallback")
	_assert_true(shrine.get("_card").custom_minimum_size.x > 200.0, "Shrine card width stays above collapse threshold")
	_assert_true(shrine.get("_card").custom_minimum_size.y > 200.0, "Shrine card height stays above collapse threshold")
	_assert_true(shrine.get("_content").get_child_count() > 0, "Shrine overlay rebuilds content with fallback profile")
	shrine.close_overlay()
	_assert_eq(shrine.get("_card").modulate.a, 1.0, "Closing shrine overlay restores card opacity")

	var codex := CodexOverlay.new()
	add_child(codex)
	codex.open(null, null)
	_assert_true(codex.visible, "CodexOverlay opens with null profile fallback")
	_assert_eq(int(codex.get("_tabs").current_tab), 0, "Codex overlay starts on a valid tab")
	_assert_true(codex.get("_recipe_list").get_child_count() > 0, "Codex recipe tab rebuilds rows")
	_assert_true(codex.get("_card").custom_minimum_size.x > 200.0, "Codex card width stays above collapse threshold")
	codex.close_overlay()

	shrine.queue_free()
	codex.queue_free()
	menu_inst.queue_free()

	var battle_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	var battle_inst: Node = battle_packed.instantiate()
	add_child(battle_inst)
	var hud := battle_inst.get_node("MinimalHUD") as MinimalHUD
	_assert_true(hud != null, "Battle HUD instantiates")
	for ov_pair in [
		["CodexOverlay", hud.codex_overlay],
		["MetaShrineOverlay", hud.meta_overlay],
		["ResultOverlay", hud.result_overlay],
		["SettingsModal", hud.get("_settings_modal")],
	]:
		var ov_name: String = ov_pair[0]
		var ov_ctrl: Control = ov_pair[1]
		_assert_true(ov_ctrl != null, "%s exists" % ov_name)
		_assert_eq(ov_ctrl.anchor_right, 1.0, "%s anchor_right is 1.0" % ov_name)
		_assert_eq(ov_ctrl.anchor_bottom, 1.0, "%s anchor_bottom is 1.0" % ov_name)
		_assert_eq(ov_ctrl.offset_right, 0.0, "%s offset_right is 0.0 (not collapsed)" % ov_name)
		_assert_eq(ov_ctrl.offset_bottom, 0.0, "%s offset_bottom is 0.0 (not collapsed)" % ov_name)
		_assert_eq(ov_ctrl.mouse_filter, Control.MOUSE_FILTER_STOP, "%s blocks background clicks" % ov_name)
	_assert_true(hud.get("_recipe_panel") != null, "Battle HUD builds persistent recipe panel")
	_assert_true(bool(hud.get("_recipe_panel").visible), "Recipe panel stays visible in battle")
	_assert_true(hud.get("btn_recipe_drawer") == null, "Collapsible recipe drawer button is removed")
	_assert_true(hud.get("_box_recipes").get_child_count() > 0, "Recipe panel lists unlocked recipes")
	_assert_eq(MinimalHUD.RECIPE_PANEL_WIDTH, 224.0, "Recipe panel width constant is 224")

	var rc: BattleScope = battle_inst.get("scope")
	_assert_true(rc != null and not rc.state.is_paused, "Fresh battle starts unpaused")
	hud.call("_open_settings_modal")
	_assert_true(rc.state.is_paused, "Opening in-game menu pauses the run")
	_assert_true(bool(hud.get("_paused_by_modal")), "Menu pause is tracked as modal-initiated")
	hud.call("_open_codex")
	hud.get("_settings_modal").visible = false
	hud.call("_sync_modal_pause")
	_assert_true(rc.state.is_paused, "Switching Menu to Codex keeps the run paused")
	hud.codex_overlay.close_overlay()
	_assert_true(not rc.state.is_paused, "Closing the last modal restores unpaused state")

	rc.combat.set_paused(true)
	hud.call("_open_settings_modal")
	hud.call("_close_settings_modal")
	_assert_true(rc.state.is_paused, "Manual pause is preserved after closing the menu")
	rc.combat.set_paused(false)

	# Candidate cancel & re-place preserves exact drawn shikigami/tier without free reroll
	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.GOLD)
	var placed := rc.build_pick.place_candidate(Vector2i(1, 1))
	_assert_true(placed != null, "Placed candidate for undo test")
	_assert_true(hud.btn_undo_candidate.visible, "Undo button appears in BUILD after placing a candidate")
	_assert_true(rc.build_pick.cancel_candidate(placed.instance_id), "Can cancel placed candidate during BUILD")
	_assert_eq(rc.state.get_candidates().size(), 0, "Canceled candidate is removed from board")
	_assert_true(rc.pathfinder.can_place_at(Vector2i(1, 1)), "Canceled cell becomes empty again")
	var replaced := rc.build_pick.place_candidate(Vector2i(1, 2))
	_assert_true(replaced != null, "Can re-place canceled candidate at new cell")
	_assert_eq(replaced.shikigami_id, "kitsune", "Re-placed candidate keeps exact shikigami_id")
	_assert_eq(replaced.tier, Enums.Tier.GOLD, "Re-placed candidate keeps exact tier")

	# Canceling 4th candidate in PICK reverts to BUILD 3/4
	rc.build_pick.place_candidate(Vector2i(1, 3))
	rc.build_pick.place_candidate(Vector2i(1, 4))
	var fourth := rc.build_pick.place_candidate(Vector2i(1, 5))
	_assert_eq(rc.state.phase, Enums.RunPhase.PICK, "4th candidate transitions to PICK")
	var fourth_sid := fourth.shikigami_id
	var fourth_tier := fourth.tier
	_assert_true(rc.build_pick.cancel_last_candidate(), "Can cancel 4th candidate in PICK")
	_assert_eq(rc.state.phase, Enums.RunPhase.BUILD, "Canceling in PICK reverts to BUILD")
	_assert_eq(rc.state.get_candidates().size(), 3, "3 candidates remain after canceling 4th")
	var fourth_again := rc.build_pick.place_candidate(Vector2i(2, 5))
	_assert_eq(fourth_again.shikigami_id, fourth_sid, "Re-placed 4th keeps exact shikigami_id")
	_assert_eq(fourth_again.tier, fourth_tier, "Re-placed 4th keeps exact tier")
	_assert_eq(rc.state.phase, Enums.RunPhase.PICK, "Re-placing 4th returns to PICK")

	battle_inst.queue_free()
	SaveManager.clear_run_snapshot()
	if FileAccess.file_exists(SaveManager.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.profile_path))
	SaveManager.profile_path = orig_prof_path
	SaveManager.snapshot_path = orig_snap_path

func _test_countdown_and_skip_compensation() -> void:
	print("[Test] Build Countdown Auto-Spawn & Skip-Build Spirit Compensation")
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())

	# 1. Skip BUILD with 0 candidates -> full 4-slot compensation, 0 stone lanterns
	var rc := _new_scope()
	rc.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 101)
	var sp0: int = rc.state.spirit
	var expected_comp0: int = rc.build_pick.get_skip_build_compensation()
	_assert_eq(expected_comp0, 4 * rc.build_pick.get_skip_slot_spirit_reward(), "0/4 build skip offers 4-slot spirit compensation")
	_assert_true(rc.build_pick.start_wave_early(false), "start_wave_early succeeds with 0 candidates")
	_assert_eq(rc.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT immediately after 0-candidate skip")
	_assert_eq(rc.state.spirit, sp0 + expected_comp0, "Spirit increases by exact 4-slot skip compensation")
	_assert_eq(rc.state.stone_lanterns.size(), 0, "0-candidate skip adds zero stone lanterns")

	# 2. Skip BUILD with 2 candidates -> 2-slot compensation + auto-keep higher tier
	var rc2 := _new_scope()
	rc2.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 202)
	rc2.draw.enqueue_forced_draw("kitsune", Enums.Tier.PAPER)
	rc2.draw.enqueue_forced_draw("raiju", Enums.Tier.GOLD)
	rc2.build_pick.place_candidate(Vector2i(1, 1))
	rc2.build_pick.place_candidate(Vector2i(1, 2))
	var sp2: int = rc2.state.spirit
	var expected_comp2: int = rc2.build_pick.get_skip_build_compensation()
	_assert_eq(expected_comp2, 2 * rc2.build_pick.get_skip_slot_spirit_reward(), "2/4 build skip offers 2-slot spirit compensation")
	_assert_true(rc2.build_pick.start_wave_early(false), "start_wave_early succeeds with 2 candidates")
	_assert_eq(rc2.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT after partial-build skip")
	_assert_eq(rc2.state.spirit, sp2 + expected_comp2, "Spirit increases by 2-slot compensation")
	_assert_eq(rc2.state.get_permanent_towers().size(), 1, "Auto-keeps 1 candidate on partial skip")
	_assert_eq(rc2.state.get_permanent_towers()[0].shikigami_id, "raiju", "Auto-keep picks highest-tier candidate (GOLD raiju)")
	_assert_eq(rc2.state.stone_lanterns.size(), 1, "Unkept candidate becomes 1 stone lantern")

	# 3. Countdown suspends when modal open and triggers auto-spawn when reaching 0
	var rc3 := _new_scope()
	rc3.build_pick.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 303)
	rc3.state.countdown_suspended = true
	rc3.build_pick.step_build_countdown(25.0)
	_assert_eq(rc3.state.phase, Enums.RunPhase.BUILD, "Suspended countdown does not trigger combat")
	rc3.state.countdown_suspended = false
	rc3.build_pick.step_build_countdown(25.0)
	_assert_eq(rc3.state.phase, Enums.RunPhase.COMBAT, "Countdown reaching 0 auto-starts combat")

	# 4. Snapshot preserves auto_countdown_enabled
	rc3.build_pick.set_auto_countdown(false)
	var snap := rc3.snapshot.to_snapshot(rc3.state)
	var rc4 := _new_scope()
	_assert_true(rc4.snapshot.load_from_snapshot(snap, rc4.state, rc4.pathfinder, rc4.events, prof), "Snapshot with countdown flag restores cleanly")
	_assert_true(not rc4.state.auto_countdown_enabled, "Restored snapshot preserves auto_countdown_enabled=false")

func _test_full_20_wave_simulation_smoke() -> void:
	print("[Test] 20-Wave Automated Balance Smoke Test")
	var mid_prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	for sid in GameDatabase.base_shikigami_ids:
		mid_prof.tower_upgrade_levels[sid] = 3
	mid_prof.set_equipped_talismans(["karasu"])
	var res := BalanceSimulator.simulate_run("shrine_courtyard", mid_prof, 101, 20)
	_assert_true(bool(res["victory"]), "Mid-Meta automated player clears 20 waves on shrine_courtyard")
	_assert_true(int(res["shrine_hp"]) > 0, "Shrine HP > 0 on victory")
