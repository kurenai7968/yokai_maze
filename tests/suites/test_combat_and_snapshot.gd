class_name TestCombatAndSnapshotSuite
extends TestSuiteBase

func run() -> void:
	_test_battle_scope_lifecycle_and_sfx_signals()
	_test_meta_and_snapshot_persistence()
	_test_full_20_wave_simulation_smoke()

func _test_battle_scope_lifecycle_and_sfx_signals() -> void:
	print("[Test] BattleScope Lifecycle, Reroll, SFX Signals & Combat Rules")
	var rc := new_scope()
	var sfx_log: Array[String] = []
	rc.events.sfx_requested.connect(func(sound_id: String, _jitter: float): sfx_log.append(sound_id))

	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 99)

	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("yukionna", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kodama", Enums.Tier.PAPER)

	assert_true(rc.build_pick.place_candidate(Vector2i(1, 1)) != null, "Place candidate 1")
	assert_true(sfx_log.has("place"), "BuildPickService emits sfx_requested('place') via BattleEvents")
	assert_true(rc.build_pick.place_candidate(Vector2i(1, 2)) != null, "Place candidate 2")
	assert_true(rc.build_pick.place_candidate(Vector2i(1, 3)) != null, "Place candidate 3")
	assert_eq(rc.state.phase, Enums.RunPhase.BUILD, "Still in BUILD after 3 placements")
	assert_true(rc.build_pick.place_candidate(Vector2i(1, 4)) != null, "Place candidate 4")
	assert_eq(rc.state.phase, Enums.RunPhase.PICK, "Transitions to PICK after 4 placements")

	var before_cells: Array[Vector2i] = []
	for c in rc.state.get_candidates():
		before_cells.append(c.cell)
	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("raiju", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("karasu", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	assert_true(rc.build_pick.reroll_candidates(), "Free 改命 reroll succeeds when charges > 0")
	assert_eq(rc.state.rerolls_remaining, 0, "Free 改命 decrements remaining count")
	var sp_before_reroll: int = rc.state.spirit
	var sp_reroll_cost: int = rc.build_pick.get_next_reroll_spirit_cost()
	assert_eq(sp_reroll_cost, App.balance.spirit_reroll_base_cost, "First Spirit reroll costs base 20 Spirit")
	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw.enqueue_forced_draw("raiju", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("karasu", Enums.Tier.PAPER)
	rc.draw.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	assert_true(rc.build_pick.reroll_candidates(), "Spirit reroll succeeds after free 改命 is depleted")
	assert_eq(rc.state.spirit, sp_before_reroll - sp_reroll_cost, "Spirit reroll deducts Spirit cost")
	assert_eq(rc.build_pick.get_next_reroll_spirit_cost(), App.balance.spirit_reroll_base_cost + App.balance.spirit_reroll_step_cost, "Second Spirit reroll cost escalates")
	rc.state.spirit = 5
	assert_true(not rc.build_pick.reroll_candidates(), "Spirit reroll fails when Spirit is insufficient")
	rc.state.spirit = sp_before_reroll - sp_reroll_cost
	var after_cells: Array[Vector2i] = []
	for c in rc.state.get_candidates():
		after_cells.append(c.cell)
	assert_eq(after_cells, before_cells, "Reroll preserves candidate grid cells")

	var keep_id: int = rc.state.get_candidates()[0].instance_id
	assert_true(rc.build_pick.keep_candidate(keep_id), "Keep candidate succeeds")
	assert_eq(rc.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT after pick")
	assert_eq(rc.state.stone_lanterns.size(), 3, "Other 3 candidates became stone lanterns")

	assert_true(rc.build_pick.place_candidate(Vector2i(2, 2)) == null, "Cannot place tower during COMBAT")
	rc.state.spirit = 200
	assert_true(not rc.economy.remove_stone_lantern(rc.state.stone_lanterns[0]), "Cannot remove stone lantern during COMBAT")

	assert_true(rc.economy.upgrade_summon_array(), "Can upgrade summon array during COMBAT")
	assert_eq(rc.state.summon_level, 2, "Summon level increased to 2 during COMBAT")

	var extra := TowerInstance.create(999, "yukionna", Enums.Tier.PAPER, Vector2i(2, 2), false)
	rc.state.towers.append(extra)
	rc.pathfinder.set_cell_type(extra.cell, Enums.CellType.TOWER)
	var lanterns_before: int = rc.state.stone_lanterns.size()
	assert_true(rc.economy.synthesize_recipe("recipe_kyubi"), "Can synthesize Great Yokai during COMBAT")
	assert_eq(rc.state.stone_lanterns.size(), lanterns_before + 1, "Consumed ingredient cell turned into Stone Lantern")
	assert_true(rc.pathfinder.is_path_valid(), "Maze path remains intact after mid-combat synthesis")

	rc.combat.set_battle_speed(3.0)
	assert_eq(rc.state.battle_speed, 3.0, "Battle speed set to 3x")
	rc.combat.set_paused(true)
	var pending_while_paused: int = rc.state.pending_spawn_count
	rc.combat.step_combat(1.0)
	assert_eq(rc.state.pending_spawn_count, pending_while_paused, "Paused combat does not spawn or advance enemies")
	rc.combat.set_paused(false)
	var initial_pending: int = rc.state.pending_spawn_count
	var spirit_before_combat: int = rc.state.spirit
	rc.combat.step_combat(0.05)
	assert_eq(rc.state.pending_spawn_count, initial_pending - 1, "Combat spawns first enemy")
	assert_true(rc.state.enemies.size() == 1 or rc.state.spirit > spirit_before_combat, "Spawned enemy is active on board or already slain by Kyubi")
	for _s in range(20):
		rc.combat.step_combat(0.1)
	assert_true(rc.state.spirit > spirit_before_combat, "Slaying enemies awards Spirit energy")

	rc.combat.debug_jump_to_wave(7)
	assert_true(rc.combat.get_upcoming_wave().is_flying, "Wave 7 is flagged as flying for BUILD warning")

func _test_meta_and_snapshot_persistence() -> void:
	print("[Test] MetaProfile, SaveRepository (Isolated Paths) & Run Snapshot")
	var isolated_repo := SaveRepository.new(
		App.data_repo,
		"user://unit_test_profile.json",
		"user://unit_test_snapshot.json"
	)

	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	prof.magatama = 400
	prof.sfx_muted = true
	prof.bgm_muted = true
	prof.tutorial_completed = true
	prof.record_map_progress("shrine_courtyard", 20, true)
	prof.record_map_progress("misty_bridge", 26, true)
	assert_eq(prof.get_map_stamp("shrine_courtyard"), "完", "Cleared W20 map receives '完' stamp")
	assert_eq(prof.get_map_stamp("misty_bridge"), "極", "Endless W25+ map receives '極' stamp")
	assert_eq(prof.get_map_stamp("bamboo_scroll"), "", "Unplayed map has empty stamp")
	assert_true(prof.upgrade_tower("kitsune"), "Upgrade tower succeeds")
	assert_true(prof.upgrade_weight_talent("kitsune"), "Upgrade weight talent succeeds")
	var spent := prof.weight_talent_spent
	assert_true(spent > 0, "Weight talent spent tracked")
	var mag_before_reset := prof.magatama
	var refunded := prof.reset_weight_talents()
	assert_eq(refunded, spent, "Free weight talent reset refunds 100%")
	assert_eq(prof.magatama, mag_before_reset + spent, "Magatama restored after reset")
	assert_true(prof.upgrade_reroll_count(), "Upgrade reroll count succeeds")
	assert_eq(prof.get_max_rerolls(), 2, "Max rerolls increased to 2")
	assert_true(prof.unlock_recipe(App.data_repo.recipes_by_id["recipe_raijin"]), "Unlock Raijin recipe succeeds")

	assert_true(isolated_repo.save_profile(prof), "Save profile via isolated SaveRepository")
	var loaded := isolated_repo.load_profile()
	assert_eq(loaded.get_tower_upgrade_level("kitsune"), 1, "Loaded tower upgrade level matches")
	assert_eq(loaded.get_max_rerolls(), 2, "Loaded reroll upgrade matches")
	assert_true(loaded.is_recipe_unlocked("recipe_raijin"), "Loaded unlocked recipe matches")
	assert_true(loaded.sfx_muted, "Loaded sfx_muted preference persists")
	assert_true(loaded.bgm_muted, "Loaded bgm_muted preference persists")
	assert_true(loaded.tutorial_completed, "Loaded tutorial_completed preference persists")
	assert_eq(loaded.get_map_stamp("shrine_courtyard"), "完", "Persisted '完' map stamp matches")
	assert_eq(loaded.get_map_stamp("misty_bridge"), "極", "Persisted '極' map stamp matches")
	assert_eq(int(loaded.get_map_record("misty_bridge")["best_wave"]), 26, "Persisted best wave record matches")

	var rc := new_scope()
	rc.build_pick.start_new_run(App.data_repo.get_map("misty_bridge"), loaded, 555)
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

	assert_true(isolated_repo.save_run_snapshot(rc.snapshot.to_snapshot(rc.state)), "Save run snapshot")
	var summary := isolated_repo.get_snapshot_summary()
	assert_true(bool(summary["exists"]), "Snapshot summary reports exists")
	assert_eq(summary["map_id"], "misty_bridge", "Snapshot summary reports map_id")
	assert_eq(int(summary["wave_number"]), 6, "Snapshot summary reports wave_number")

	var rc2 := new_scope()
	assert_true(rc2.snapshot.load_from_snapshot(isolated_repo.load_run_snapshot(), rc2.state, rc2.pathfinder, rc2.events, loaded), "Load run snapshot succeeds")
	assert_eq(rc2.state.wave_number, 6, "Snapshot restored wave number")
	assert_eq(rc2.state.spirit, 185, "Snapshot restored spirit")
	assert_eq(rc2.state.shrine_hp, 17, "Snapshot restored shrine HP")
	assert_eq(rc2.state.summon_level, 3, "Snapshot restored summon level")
	assert_eq(rc2.state.towers.size(), 1, "Snapshot restored towers")
	assert_eq(rc2.state.towers[0].target_priority, Enums.TargetPriority.HIGHEST_HP, "Snapshot restored tower target_priority")
	assert_eq(rc2.state.towers[0].kills, 12, "Snapshot restored tower kills")
	assert_eq(rc2.state.stone_lanterns.size(), 1, "Snapshot restored stone lanterns")
	assert_true(rc2.pathfinder.is_path_valid(), "Snapshot restored valid path")

	isolated_repo.clear_run_snapshot()
	if FileAccess.file_exists(isolated_repo.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(isolated_repo.profile_path))

func _test_full_20_wave_simulation_smoke() -> void:
	print("[Test] 20-Wave Automated Balance Smoke Test")
	var mid_prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	for sid in App.data_repo.base_shikigami_ids:
		mid_prof.tower_upgrade_levels[sid] = 3
	mid_prof.set_equipped_talismans(["karasu"])
	var res := BalanceSimulator.simulate_run("shrine_courtyard", mid_prof, 101, 20)
	assert_true(bool(res["victory"]), "Mid-Meta automated player clears 20 waves on shrine_courtyard")
	assert_true(int(res["shrine_hp"]) > 0, "Shrine HP > 0 on victory")
