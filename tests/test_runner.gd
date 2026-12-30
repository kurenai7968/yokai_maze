extends Node

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== Yokai Maze TD Headless Unit Tests ===")
	GameDatabase.initialize_if_needed()

	_test_map_and_pathfinder()
	_test_emergency_anti_block_fallback()
	_test_draw_engine()
	_test_synthesis_engine()
	_test_run_controller_rules()
	_test_meta_and_snapshot_persistence()
	_test_battle_scene_loads_cleanly()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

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

func _test_map_and_pathfinder() -> void:
	print("[Test] MapData & GridPathfinder")
	var m := GameDatabase.get_map("shrine_courtyard")
	var pf := GridPathfinder.new()
	pf.setup(m)

	_assert_true(pf.is_path_valid(), "Initial courtyard path is valid")
	var initial_path := pf.compute_full_path()
	_assert_true(initial_path.size() > 10, "Initial path has reasonable length")

	# Natural obstacle cannot be placed on
	var obs := m.natural_obstacles[0]
	var prev_obs := pf.preview_placement(obs)
	_assert_true(not prev_obs["valid"], "Cannot place on natural obstacle")

	# Checkpoint cannot be placed on
	var prev_cp := pf.preview_placement(m.checkpoints[0])
	_assert_true(not prev_cp["valid"], "Cannot place on Torii checkpoint")

	# Preview on a path cell should either increase steps or stay >= 0 and remain valid
	var sample_cell := Vector2i(int(initial_path[2].x), int(initial_path[2].y))
	if not m.is_waypoint(sample_cell):
		var prev := pf.preview_placement(sample_cell)
		_assert_true(prev["valid"], "Valid cell preview succeeds")
		_assert_true(int(prev["delta_steps"]) >= 0, "Blocking path cell does not shorten path")

	# Sealing off spawn cell completely must be rejected on the final closing wall
	var sp := m.spawn_cell
	pf.set_cell_type(sp + Vector2i(0, -1), Enums.CellType.STONE_LANTERN)
	pf.set_cell_type(sp + Vector2i(0, 1), Enums.CellType.STONE_LANTERN)
	var seal_prev := pf.preview_placement(sp + Vector2i(1, 0))
	_assert_true(not seal_prev["valid"], "Final wall sealing Spawn is strictly rejected")

	# Flying path ignores obstacles and visits exact waypoints
	var fly := pf.compute_flying_path()
	_assert_eq(fly.size(), m.get_ordered_waypoints().size(), "Flying path visits exact waypoints")

func _test_emergency_anti_block_fallback() -> void:
	print("[Test] Emergency Anti-Block Fallback")
	var rc := RunController.new()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	rc.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 42)

	# Force-surround spawn via debug method to simulate illegal blocked state
	var sp := rc.map_data.spawn_cell
	rc.force_block_cell_for_debug(sp + Vector2i(0, -1))
	rc.force_block_cell_for_debug(sp + Vector2i(0, 1))
	rc.force_block_cell_for_debug(sp + Vector2i(1, 0))
	_assert_true(not rc.pathfinder.is_path_valid(), "Path is blocked after debug surround")

	var broken := rc.ensure_path_or_break_blockers()
	_assert_true(broken.size() >= 1, "Emergency fallback broke at least 1 blocker")
	_assert_true(rc.pathfinder.is_path_valid(), "Path is restored after emergency fallback")

func _test_draw_engine() -> void:
	print("[Test] DrawEngine")
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())

	# Deterministic seed test
	var d1 := DrawEngine.new(12345)
	var d2 := DrawEngine.new(12345)
	var r1 := d1.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	var r2 := d2.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	_assert_eq(r1["shikigami_id"], r2["shikigami_id"], "Same seed yields same shikigami")
	_assert_eq(r1["tier"], r2["tier"], "Same seed yields same tier")

	# Forced draw queue test
	d1.enqueue_forced_draw("raiju", Enums.Tier.GOLD)
	var rf := d1.roll_one(1, GameDatabase.base_shikigami_ids, prof)
	_assert_eq(rf["shikigami_id"], "raiju", "Forced draw returns requested shikigami")
	_assert_eq(rf["tier"], Enums.Tier.GOLD, "Forced draw returns requested tier")

	# Weight talent + Wish Talisman stacking test
	prof.magatama = 500
	prof.upgrade_weight_talent("kitsune")
	prof.upgrade_weight_talent("kitsune")
	prof.set_equipped_talismans(["kitsune"])
	var weights := d1.get_effective_weights(GameDatabase.base_shikigami_ids, prof)
	_assert_true(float(weights["kitsune"]) > float(weights["kappa"]) * 1.7, "Talent + Talisman significantly boosts kitsune weight")

	# Empirical tier check: Summon Lv.6 produces high tiers, Lv.1 never produces GOLD/DIVINE
	var d_low := DrawEngine.new(777)
	var high_in_lv1: int = 0
	for _i in range(200):
		var roll := d_low.roll_one(1, GameDatabase.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_lv1 += 1
	_assert_eq(high_in_lv1, 0, "Summon Lv.1 never rolls GOLD or DIVINE")

	var d_high := DrawEngine.new(777)
	var high_in_lv6: int = 0
	for _i in range(200):
		var roll := d_high.roll_one(6, GameDatabase.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_lv6 += 1
	_assert_true(high_in_lv6 > 100, "Summon Lv.6 rolls majority GOLD/DIVINE")

func _test_synthesis_engine() -> void:
	print("[Test] SynthesisEngine")
	# 4 identical PAPER candidates -> both +1 (VERMILION) and +2 (GOLD)
	var cands_4: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.PAPER, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.PAPER, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.PAPER, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.PAPER, Vector2i(4, 1), true),
	]
	var opts_4 := SynthesisEngine.get_same_round_merge_options(cands_4)
	_assert_eq(opts_4.size(), 2, "4 identical PAPER candidates offer 2 merge options (+1 and +2)")

	# 4 DIVINE candidates -> 0 merge options
	var cands_div: Array[TowerInstance] = [
		TowerInstance.create(1, "kitsune", Enums.Tier.DIVINE, Vector2i(1, 1), true),
		TowerInstance.create(2, "kitsune", Enums.Tier.DIVINE, Vector2i(2, 1), true),
		TowerInstance.create(3, "kitsune", Enums.Tier.DIVINE, Vector2i(3, 1), true),
		TowerInstance.create(4, "kitsune", Enums.Tier.DIVINE, Vector2i(4, 1), true),
	]
	_assert_eq(SynthesisEngine.get_same_round_merge_options(cands_div).size(), 0, "DIVINE candidates cannot merge further")

	# Cross-round recipe evaluation: missing_one -> craftable, locked excluded
	var defaults := GameDatabase.get_default_unlocked_recipe_ids()
	var board: Array[TowerInstance] = [
		TowerInstance.create(10, "kitsune", Enums.Tier.VERMILION, Vector2i(2, 2), false),
	]
	var eval1 := SynthesisEngine.evaluate_recipes(board, GameDatabase.recipes_ordered, defaults)
	_assert_eq(eval1["craftable"].size(), 0, "Only 1 ingredient is not craftable yet")
	_assert_true(eval1["missing_one"].size() >= 1, "Kyubi recipe appears in missing_one")

	board.append(TowerInstance.create(11, "yukionna", Enums.Tier.PAPER, Vector2i(2, 3), false))
	var eval2 := SynthesisEngine.evaluate_recipes(board, GameDatabase.recipes_ordered, defaults)
	_assert_eq(eval2["craftable"].size(), 1, "Kyubi recipe becomes craftable with both ingredients")
	_assert_eq(eval2["craftable"][0]["recipe"].id, "recipe_kyubi", "Craftable recipe is recipe_kyubi")

func _test_run_controller_rules() -> void:
	print("[Test] RunController Lifecycle, Reroll & Combat Rules")
	var rc := RunController.new()
	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	rc.start_new_run(GameDatabase.get_map("shrine_courtyard"), prof, 99)

	# Queue 4 deterministic draws
	rc.draw_engine.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw_engine.enqueue_forced_draw("yukionna", Enums.Tier.PAPER)
	rc.draw_engine.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	rc.draw_engine.enqueue_forced_draw("kodama", Enums.Tier.PAPER)

	_assert_true(rc.place_candidate(Vector2i(1, 1)) != null, "Place candidate 1")
	_assert_true(rc.place_candidate(Vector2i(1, 2)) != null, "Place candidate 2")
	_assert_true(rc.place_candidate(Vector2i(1, 3)) != null, "Place candidate 3")
	_assert_eq(rc.phase, Enums.RunPhase.BUILD, "Still in BUILD after 3 placements")
	_assert_true(rc.place_candidate(Vector2i(1, 4)) != null, "Place candidate 4")
	_assert_eq(rc.phase, Enums.RunPhase.PICK, "Transitions to PICK after 4 placements")

	# Reroll in-place preserves coordinates and consumes 1 charge
	var before_cells: Array[Vector2i] = []
	for c in rc.get_candidates():
		before_cells.append(c.cell)
	rc.draw_engine.enqueue_forced_draw("kitsune", Enums.Tier.VERMILION)
	rc.draw_engine.enqueue_forced_draw("raiju", Enums.Tier.PAPER)
	rc.draw_engine.enqueue_forced_draw("karasu", Enums.Tier.PAPER)
	rc.draw_engine.enqueue_forced_draw("kappa", Enums.Tier.PAPER)
	_assert_true(rc.reroll_candidates(), "Reroll succeeds when charges > 0")
	_assert_eq(rc.rerolls_remaining, 0, "Reroll decrements remaining count")
	_assert_true(not rc.reroll_candidates(), "Reroll fails when charges == 0")
	var after_cells: Array[Vector2i] = []
	for c in rc.get_candidates():
		after_cells.append(c.cell)
	_assert_eq(after_cells, before_cells, "Reroll preserves candidate grid cells")

	# Keep first candidate -> enters COMBAT, 3 others become STONE_LANTERN
	var keep_id: int = rc.get_candidates()[0].instance_id
	_assert_true(rc.keep_candidate(keep_id), "Keep candidate succeeds")
	_assert_eq(rc.phase, Enums.RunPhase.COMBAT, "Enters COMBAT after pick")
	_assert_eq(rc.stone_lanterns.size(), 3, "Other 3 candidates became stone lanterns")

	# COMBAT maze lock: cannot place new tower or remove stone lantern
	_assert_true(rc.place_candidate(Vector2i(2, 2)) == null, "Cannot place tower during COMBAT")
	rc.spirit = 200
	_assert_true(not rc.remove_stone_lantern(rc.stone_lanterns[0]), "Cannot remove stone lantern during COMBAT")

	# COMBAT allows upgrading summon array AND synthesizing Great Yokai!
	_assert_true(rc.upgrade_summon_array(), "Can upgrade summon array during COMBAT")
	_assert_eq(rc.summon_level, 2, "Summon level increased to 2 during COMBAT")

	# Add second ingredient for Kyubi directly to test mid-combat synthesis
	var extra := TowerInstance.create(999, "yukionna", Enums.Tier.PAPER, Vector2i(2, 2), false)
	rc.towers.append(extra)
	rc.pathfinder.set_cell_type(extra.cell, Enums.CellType.TOWER)
	var lanterns_before: int = rc.stone_lanterns.size()
	_assert_true(rc.synthesize_recipe("recipe_kyubi"), "Can synthesize Great Yokai during COMBAT")
	_assert_eq(rc.stone_lanterns.size(), lanterns_before + 1, "Consumed ingredient cell turned into Stone Lantern")
	_assert_true(rc.pathfinder.is_path_valid(), "Maze path remains intact after mid-combat synthesis")

	# Battle speed toggle (1x / 2x / 3x) & combat spawn + kill verification
	rc.set_battle_speed(3.0)
	_assert_eq(rc.battle_speed, 3.0, "Battle speed set to 3x")
	var initial_pending: int = rc.pending_spawn_count
	var spirit_before_combat: int = rc.spirit
	rc.step_combat(0.05)
	_assert_eq(rc.pending_spawn_count, initial_pending - 1, "Combat spawns first enemy")
	_assert_true(rc.enemies.size() == 1, "Spawned enemy is active on board")
	# Advance further so Kyubi slays the enemy and awards Spirit
	for _s in range(20):
		rc.step_combat(0.1)
	_assert_true(rc.spirit > spirit_before_combat, "Slaying enemies awards Spirit energy")

	# Air wave forecast check on Wave 7
	rc.debug_jump_to_wave(7)
	_assert_true(rc.get_upcoming_wave().is_flying, "Wave 7 is flagged as flying for BUILD warning")

func _test_meta_and_snapshot_persistence() -> void:
	print("[Test] MetaProfile, SaveManager & Run Snapshot")
	var orig_prof_path := SaveManager.profile_path
	var orig_snap_path := SaveManager.snapshot_path
	SaveManager.profile_path = "user://unit_test_profile.json"
	SaveManager.snapshot_path = "user://unit_test_snapshot.json"

	var prof := MetaProfile.create_default(GameDatabase.get_default_unlocked_recipe_ids())
	prof.magatama = 400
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

	# Mid-run snapshot persistence
	var rc := RunController.new()
	rc.start_new_run(GameDatabase.get_map("shrine_courtyard"), loaded, 555)
	rc.wave_number = 6
	rc.spirit = 185
	rc.shrine_hp = 17
	rc.summon_level = 3
	var t := TowerInstance.create(1, "kitsune", Enums.Tier.GOLD, Vector2i(4, 4), false)
	rc.towers.append(t)
	rc.pathfinder.set_cell_type(t.cell, Enums.CellType.TOWER)
	rc.stone_lanterns.append(Vector2i(4, 5))
	rc.pathfinder.set_cell_type(Vector2i(4, 5), Enums.CellType.STONE_LANTERN)

	_assert_true(SaveManager.save_run_snapshot(rc.to_snapshot()), "Save run snapshot")
	var rc2 := RunController.new()
	_assert_true(rc2.load_from_snapshot(SaveManager.load_run_snapshot(), loaded), "Load run snapshot succeeds")
	_assert_eq(rc2.wave_number, 6, "Snapshot restored wave number")
	_assert_eq(rc2.spirit, 185, "Snapshot restored spirit")
	_assert_eq(rc2.shrine_hp, 17, "Snapshot restored shrine HP")
	_assert_eq(rc2.summon_level, 3, "Snapshot restored summon level")
	_assert_eq(rc2.towers.size(), 1, "Snapshot restored towers")
	_assert_eq(rc2.stone_lanterns.size(), 1, "Snapshot restored stone lanterns")
	_assert_true(rc2.pathfinder.is_path_valid(), "Snapshot restored valid path")

	# Cleanup temporary test files
	SaveManager.clear_run_snapshot()
	if FileAccess.file_exists(SaveManager.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.profile_path))
	SaveManager.profile_path = orig_prof_path
	SaveManager.snapshot_path = orig_snap_path

func _test_battle_scene_loads_cleanly() -> void:
	print("[Test] BattleScene PackedScene Load")
	var packed := load("res://scenes/battle/battle_scene.tscn")
	_assert_true(packed != null and packed is PackedScene, "battle_scene.tscn loads as PackedScene without parse errors")

