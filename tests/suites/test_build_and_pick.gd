class_name TestBuildAndPickSuite
extends TestSuiteBase

func run() -> void:
	_test_emergency_anti_block_fallback()
	_test_draw_service()
	_test_countdown_and_skip_compensation()

func _test_emergency_anti_block_fallback() -> void:
	print("[Test] Emergency Anti-Block Fallback")
	var rc := new_scope()
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())
	rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 42)

	var sp := rc.state.map_data.spawn_cell
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(0, -1))
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(0, 1))
	rc.build_pick.force_block_cell_for_debug(sp + Vector2i(1, 0))
	assert_true(not rc.pathfinder.is_path_valid(), "Path is blocked after debug surround")

	var broken := rc.build_pick.ensure_path_or_break_blockers()
	assert_true(broken.size() >= 1, "Emergency fallback broke at least 1 blocker")
	assert_true(rc.pathfinder.is_path_valid(), "Path is restored after emergency fallback")

func _test_draw_service() -> void:
	print("[Test] DrawService")
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())

	var d1 := DrawService.new(12345, App.data_repo, App.balance)
	var d2 := DrawService.new(12345, App.data_repo, App.balance)
	var r1 := d1.roll_one(1, App.data_repo.base_shikigami_ids, prof)
	var r2 := d2.roll_one(1, App.data_repo.base_shikigami_ids, prof)
	assert_eq(r1["shikigami_id"], r2["shikigami_id"], "Same seed yields same shikigami")
	assert_eq(r1["tier"], r2["tier"], "Same seed yields same tier")

	d1.enqueue_forced_draw("raiju", Enums.Tier.GOLD)
	var rf := d1.roll_one(1, App.data_repo.base_shikigami_ids, prof)
	assert_eq(rf["shikigami_id"], "raiju", "Forced draw returns requested shikigami")
	assert_eq(rf["tier"], Enums.Tier.GOLD, "Forced draw returns requested tier")

	prof.magatama = 500
	prof.upgrade_weight_talent("kitsune")
	prof.upgrade_weight_talent("kitsune")
	prof.set_equipped_talismans(["kitsune"])
	var weights := d1.get_effective_weights(App.data_repo.base_shikigami_ids, prof)
	assert_true(float(weights["kitsune"]) > float(weights["kappa"]) * 1.7, "Talent + Talisman significantly boosts kitsune weight")

	var d_low := DrawService.new(777, App.data_repo, App.balance)
	var high_in_w1: int = 0
	for _i in range(200):
		var roll := d_low.roll_one(1, App.data_repo.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_w1 += 1
	assert_eq(high_in_w1, 0, "Wave 1 never rolls GOLD or DIVINE")

	var d_high := DrawService.new(777, App.data_repo, App.balance)
	var high_in_w20: int = 0
	for _i in range(200):
		var roll := d_high.roll_one(20, App.data_repo.base_shikigami_ids, prof)
		if int(roll["tier"]) >= Enums.Tier.GOLD:
			high_in_w20 += 1
	assert_true(high_in_w20 > 100, "Wave 20 naturally rolls majority GOLD/DIVINE")

func _test_countdown_and_skip_compensation() -> void:
	print("[Test] Build Countdown Auto-Spawn & Skip-Build Spirit Compensation")
	var prof := MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids())

	var rc := new_scope()
	rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 101)
	var sp0: int = rc.state.spirit
	var expected_comp0: int = rc.build_pick.get_skip_build_compensation()
	assert_eq(expected_comp0, 4 * rc.build_pick.get_skip_slot_spirit_reward(), "0/4 build skip offers 4-slot spirit compensation")
	assert_true(rc.build_pick.start_wave_early(false), "start_wave_early succeeds with 0 candidates")
	assert_eq(rc.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT immediately after 0-candidate skip")
	assert_eq(rc.state.spirit, sp0 + expected_comp0, "Spirit increases by exact 4-slot skip compensation")
	assert_eq(rc.state.stone_lanterns.size(), 0, "0-candidate skip adds zero stone lanterns")

	var rc2 := new_scope()
	rc2.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 202)
	rc2.draw.enqueue_forced_draw("kitsune", Enums.Tier.PAPER)
	rc2.draw.enqueue_forced_draw("raiju", Enums.Tier.GOLD)
	rc2.build_pick.place_candidate(Vector2i(1, 1))
	rc2.build_pick.place_candidate(Vector2i(1, 2))
	var sp2: int = rc2.state.spirit
	var expected_comp2: int = rc2.build_pick.get_skip_build_compensation()
	assert_eq(expected_comp2, 2 * rc2.build_pick.get_skip_slot_spirit_reward(), "2/4 build skip offers 2-slot spirit compensation")
	assert_true(rc2.build_pick.start_wave_early(false), "start_wave_early succeeds with 2 candidates")
	assert_eq(rc2.state.phase, Enums.RunPhase.COMBAT, "Enters COMBAT after partial-build skip")
	assert_eq(rc2.state.spirit, sp2 + expected_comp2, "Spirit increases by 2-slot compensation")
	assert_eq(rc2.state.get_permanent_towers().size(), 1, "Auto-keeps 1 candidate on partial skip")
	assert_eq(rc2.state.get_permanent_towers()[0].shikigami_id, "raiju", "Auto-keep picks highest-tier candidate (GOLD raiju)")
	assert_eq(rc2.state.stone_lanterns.size(), 1, "Unkept candidate becomes 1 stone lantern")

	var rc3 := new_scope()
	rc3.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), prof, 303)
	rc3.state.countdown_suspended = true
	rc3.build_pick.step_build_countdown(25.0)
	assert_eq(rc3.state.phase, Enums.RunPhase.BUILD, "Suspended countdown does not trigger combat")
	rc3.state.countdown_suspended = false
	rc3.build_pick.step_build_countdown(25.0)
	assert_eq(rc3.state.phase, Enums.RunPhase.COMBAT, "Countdown reaching 0 auto-starts combat")

	rc3.build_pick.set_auto_countdown(false)
	var snap := rc3.snapshot.to_snapshot(rc3.state)
	var rc4 := new_scope()
	assert_true(rc4.snapshot.load_from_snapshot(snap, rc4.state, rc4.pathfinder, rc4.events, prof), "Snapshot with countdown flag restores cleanly")
	assert_true(not rc4.state.auto_countdown_enabled, "Restored snapshot preserves auto_countdown_enabled=false")
