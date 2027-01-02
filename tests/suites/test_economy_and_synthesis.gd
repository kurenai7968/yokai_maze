class_name TestEconomyAndSynthesisSuite
extends TestSuiteBase

func run() -> void:
	_test_synthesis_service()
	_test_spirit_economy_overhaul()
	_test_targeting_stats_and_highlights()

func _test_synthesis_service() -> void:
	print("[Test] SynthesisService")
	var cands_4: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.PAPER, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.PAPER, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.PAPER, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.PAPER, Vector2i(4, 1), true),
	]
	var opts_4 := SynthesisService.get_same_round_merge_options(cands_4)
	assert_eq(opts_4.size(), 2, "4 identical PAPER candidates offer 2 merge options (+1 and +2)")

	var cands_div: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.DIVINE, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.DIVINE, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.DIVINE, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.DIVINE, Vector2i(4, 1), true),
	]
	assert_eq(SynthesisService.get_same_round_merge_options(cands_div).size(), 0, "DIVINE candidates cannot merge further")

	var defaults := App.data_repo.get_default_unlocked_recipe_ids()
	var board: Array[TowerInstance] = [
		TowerInstance.create(10, "kitsune", Enums.Tier.VERMILION, Vector2i(2, 2), false),
	]
	var eval1 := SynthesisService.evaluate_recipes(board, App.data_repo.recipes_ordered, defaults)
	assert_eq(eval1["craftable"].size(), 0, "Only 1 ingredient is not craftable yet")
	assert_true(eval1["missing_one"].size() >= 1, "Kyubi recipe appears in missing_one")

	board.append(TowerInstance.create(11, "yukionna", Enums.Tier.PAPER, Vector2i(2, 3), false))
	var eval2 := SynthesisService.evaluate_recipes(board, App.data_repo.recipes_ordered, defaults)
	assert_eq(eval2["craftable"].size(), 1, "Kyubi recipe becomes craftable with both ingredients")
	assert_eq(eval2["craftable"][0]["recipe"].id, "recipe_kyubi", "Craftable recipe is recipe_kyubi")

func _test_spirit_economy_overhaul() -> void:
	print("[Test] Spirit Economy Overhaul: >= Recipes, Over-Tier Infuse, Infinite Barrier, Tower Infuse & Spirit Reroll")
	var rc := new_scope()
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 303)

	var t_kit := TowerInstance.create(10, "kitsune", Enums.Tier.GOLD, Vector2i(3, 3), false)
	t_kit.infuse_level = 1
	var t_yuki := TowerInstance.create(11, "yukionna", Enums.Tier.VERMILION, Vector2i(4, 3), false)
	rc.state.towers = [t_kit, t_yuki]
	rc.pathfinder.set_cell_type(t_kit.cell, Enums.CellType.TOWER)
	rc.pathfinder.set_cell_type(t_yuki.cell, Enums.CellType.TOWER)

	var eval := rc.economy.evaluate_current_recipes()
	assert_eq(eval["craftable"].size(), 1, "Higher-tier materials (>= min tier) qualify for Kyubi recipe")
	assert_eq(int(eval["craftable"][0]["over_tier_bonus"]), 2, "Over-tier bonus equals +2 (1 from Gold Kitsune + 1 from Vermilion Yukionna)")
	assert_eq(int(eval["craftable"][0]["total_infuse_bonus"]), 3, "Total infuse bonus includes +1 inherited infuse level")
	assert_true(rc.economy.synthesize_recipe("recipe_kyubi", 10), "Synthesizing with higher-tier materials succeeds")
	var kyubi := rc.state.get_tower_by_id(10)
	assert_eq(kyubi.shikigami_id, "kyubi", "Primary tower upgraded to Kyubi")
	assert_eq(kyubi.infuse_level, 3, "Resulting Kyubi received +3 bonus infuse levels")

	var dmg_before := rc.economy.get_tower_effective_damage(kyubi)
	rc.state.spirit = 5000
	var inf_cost := App.balance.get_tower_infuse_cost(kyubi.infuse_level)
	assert_true(rc.economy.infuse_tower(kyubi.instance_id), "Single-tower infuse succeeds")
	assert_eq(kyubi.infuse_level, 4, "Tower infuse_level incremented to 4")
	assert_eq(rc.state.spirit, 5000 - inf_cost, "Single-tower infuse deducted exact Spirit cost")
	assert_true(rc.economy.get_tower_effective_damage(kyubi) > dmg_before, "Single-tower infuse increases effective damage")

	var dmg_pre_barrier := rc.economy.get_tower_effective_damage(kyubi)
	for _lv in range(7):
		assert_true(rc.economy.upgrade_summon_array(), "Infinite global barrier array upgrades smoothly past Lv.6")
	assert_eq(rc.state.summon_level, 8, "Barrier array reached Lv.8 with no hard cap")
	assert_true(rc.economy.get_tower_effective_damage(kyubi) > dmg_pre_barrier * 1.7, "Barrier array Lv.8 boosts global tower damage by +84%")

	var snap := rc.snapshot.to_snapshot(rc.state)
	var rc_snap := new_scope()
	assert_true(rc_snap.snapshot.load_from_snapshot(snap, rc_snap.state, rc_snap.pathfinder, rc_snap.events, prof), "Snapshot with infused tower & Lv.8 barrier loads cleanly")
	assert_eq(rc_snap.state.summon_level, 8, "Snapshot preserves uncapped summon_level = 8")
	assert_eq(rc_snap.state.get_tower_by_id(10).infuse_level, 4, "Snapshot preserves tower infuse_level = 4")

func _test_targeting_stats_and_highlights() -> void:
	print("[Test] Tower Targeting Priority, Damage Stats, Recipe Highlights & Great Yokai Meta Scaling")
	var rc := new_scope()
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	prof.tower_upgrade_levels["kitsune"] = 4
	prof.tower_upgrade_levels["yukionna"] = 2
	assert_eq(App.data_repo.get_effective_meta_level("kyubi", prof), 3, "Kyubi inherits rounded avg meta level (4+2)/2 = 3")

	rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 77)
	var t_kit := TowerInstance.create(10, "kitsune", Enums.Tier.VERMILION, Vector2i(5, 5), false)
	var t_kod := TowerInstance.create(11, "kodama", Enums.Tier.PAPER, Vector2i(6, 5), false)
	rc.state.towers.append(t_kit)
	rc.state.towers.append(t_kod)

	var hl_ids := rc.economy.get_recipe_matching_tower_ids("recipe_kyubi")
	assert_eq(hl_ids.size(), 1, "Recipe highlight finds 1 existing ingredient for Kyubi")
	assert_eq(hl_ids[0], 10, "Recipe highlight returns exact Kitsune instance_id")

	rc.economy.set_tower_target_priority(11, Enums.TargetPriority.LOWEST_HP)
	var after_cycle := rc.economy.cycle_tower_target_priority(11)
	assert_eq(after_cycle, Enums.TargetPriority.FIRST, "Ground-only Kodama skips AIR_FIRST when cycling priority")

	rc.state.phase = Enums.RunPhase.COMBAT
	rc.state.active_wave = App.data_repo.get_wave(1)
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
	assert_true(e_tank.hp < 500.0, "HIGHEST_HP priority hits tankier enemy")
	assert_true(t_kit.total_damage_dealt > 0.0, "Tower tracks cumulative damage dealt")
