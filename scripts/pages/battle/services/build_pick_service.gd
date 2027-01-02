class_name BuildPickService
extends RefCounted

var state: RunState
var events: BattleEvents
var pathfinder: GridPathfinder
var draw: DrawService
var combat: CombatService
var data_repo: GameDataRepository
var balance: BalanceConfig

func _init(
	p_state: RunState,
	p_events: BattleEvents,
	p_pathfinder: GridPathfinder,
	p_draw: DrawService,
	p_combat: CombatService,
	p_data_repo: GameDataRepository,
	p_balance: BalanceConfig
) -> void:
	state = p_state
	events = p_events
	pathfinder = p_pathfinder
	draw = p_draw
	combat = p_combat
	data_repo = p_data_repo
	balance = p_balance

func start_new_run(
	p_map_data: MapData,
	p_meta_profile: MetaProfile,
	p_seed: int = 0,
	p_run_mode: int = Enums.RunMode.STANDARD
) -> void:
	state.map_data = p_map_data
	state.meta_profile = p_meta_profile
	pathfinder.setup(state.map_data)
	draw.reset(p_seed)

	state.phase = Enums.RunPhase.BUILD
	state.run_mode = p_run_mode
	state.wave_number = 1
	state.endless_mode = (p_run_mode == Enums.RunMode.ENDLESS)
	state.victory_reward_claimed = false
	state.spirit = balance.starting_spirit
	state.shrine_hp = balance.starting_shrine_hp
	state.max_shrine_hp = balance.starting_shrine_hp
	state.summon_level = 1
	state.rerolls_remaining = state.meta_profile.get_max_rerolls() if state.meta_profile != null else 1
	state.round_spirit_rerolls_used = 0
	state.battle_speed = 1.0
	state.is_paused = false
	state.countdown_suspended = false
	state.build_countdown = balance.build_countdown_seconds

	state.towers.clear()
	state.stone_lanterns.clear()
	state.reclaimed_draws.clear()
	state.enemies.clear()
	state.active_wave = null
	state.pending_spawn_count = 0
	state.spawn_timer = 0.0
	state.next_instance_id = 1
	state.next_enemy_id = 1
	state.last_magatama_earned = 0

	events.emit_signal("combat_intensity_changed", false)
	var mode_tag: String = Enums.run_mode_name(state.run_mode)
	var mult_txt: String = App.l10n.t("log.mult_suffix", {"mult": "%.2f" % state.map_data.magatama_multiplier}) if state.map_data.magatama_multiplier > 1.0 else ""
	events.emit_signal("log_message", App.l10n.t("log.run_start", {
		"map": state.map_data.display_name,
		"mode": mode_tag,
		"mult": mult_txt,
		"rerolls": state.rerolls_remaining,
	}))
	events.emit_signal("state_changed")

func set_auto_countdown(enabled: bool) -> void:
	if state.auto_countdown_enabled == enabled:
		return
	state.auto_countdown_enabled = enabled
	if state.auto_countdown_enabled and state.build_countdown <= 0.0:
		state.build_countdown = balance.build_countdown_seconds
	events.emit_signal("state_changed")

func toggle_auto_countdown() -> bool:
	set_auto_countdown(not state.auto_countdown_enabled)
	events.emit_sfx("tap")
	return state.auto_countdown_enabled

func get_skip_slot_spirit_reward() -> int:
	return balance.skip_slot_spirit_base + int(state.wave_number / 2)

func get_skip_build_compensation() -> int:
	if state.phase != Enums.RunPhase.BUILD:
		return 0
	var unused: int = maxi(0, balance.draft_count_per_round - state.get_candidates().size())
	return unused * get_skip_slot_spirit_reward()

func step_build_countdown(delta: float) -> void:
	if not state.auto_countdown_enabled or state.is_paused or state.countdown_suspended or delta <= 0.0:
		return
	if state.phase != Enums.RunPhase.BUILD and state.phase != Enums.RunPhase.PICK:
		return
	state.build_countdown -= delta
	if state.build_countdown <= 0.0:
		state.build_countdown = 0.0
		start_wave_early(true)

func start_wave_early(from_countdown: bool = false) -> bool:
	if state.phase != Enums.RunPhase.BUILD and state.phase != Enums.RunPhase.PICK:
		return false
	var cands := state.get_candidates()
	var comp: int = 0
	var unused: int = 0
	if state.phase == Enums.RunPhase.BUILD:
		unused = maxi(0, balance.draft_count_per_round - cands.size())
		comp = unused * get_skip_slot_spirit_reward()
		if comp > 0:
			state.spirit += comp

	var tag: String = App.l10n.t("log.tag_countdown") if from_countdown else App.l10n.t("log.tag_early")
	if comp > 0:
		events.emit_signal("log_message", App.l10n.t("log.skip_build", {"tag": tag, "unused": unused, "comp": comp}))

	if cands.is_empty():
		combat.start_combat_wave()
		return true

	_auto_resolve_candidates_and_start_combat(cands)
	return true

func _auto_resolve_candidates_and_start_combat(cands: Array[TowerInstance]) -> void:
	var merges := SynthesisService.get_same_round_merge_options(cands)
	if not merges.is_empty():
		merges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["to_tier"]) != int(b["to_tier"]):
				return int(a["to_tier"]) > int(b["to_tier"])
			return int(a["upgrade_steps"]) > int(b["upgrade_steps"])
		)
		var best_m: Dictionary = merges[0]
		var target := state.get_tower_by_id(int(best_m["matching_ids"][0]))
		if target != null:
			var new_tier: int = int(best_m["to_tier"])
			events.emit_sfx("merge")
			events.emit_signal("cell_vfx", "merge", target.cell, Enums.tier_color(new_tier), Enums.tier_name(new_tier))
			_finalize_pick_and_start_combat(target, new_tier)
			return

	var best_cand: TowerInstance = cands[0]
	var best_score: float = -INF
	for cand in cands:
		var score: float = float(cand.tier) * 1000.0 + _tower_effective_dps(cand)
		if score > best_score:
			best_score = score
			best_cand = cand
	events.emit_sfx("keep")
	events.emit_signal("cell_vfx", "keep", best_cand.cell, Enums.tier_color(best_cand.tier), "")
	_finalize_pick_and_start_combat(best_cand, best_cand.tier)

func preview_place_candidate(cell: Vector2i) -> Dictionary:
	if state.phase != Enums.RunPhase.BUILD:
		return {
			"valid": false,
			"reason": App.l10n.t("place.err_not_build"),
			"new_path": PackedVector2Array(),
			"current_length": 0,
			"new_length": 0,
			"delta_steps": 0,
		}
	return pathfinder.preview_placement(cell)

func place_candidate(cell: Vector2i) -> TowerInstance:
	if state.phase != Enums.RunPhase.BUILD:
		return null
	if state.get_candidates().size() >= balance.draft_count_per_round:
		return null
	if not pathfinder.can_place_at(cell):
		events.emit_sfx("invalid")
		events.emit_signal("log_message", App.l10n.t("log.cannot_place", {"cell": str(cell)}))
		return null

	var rolled: Dictionary
	if not state.reclaimed_draws.is_empty():
		rolled = state.reclaimed_draws.pop_back()
	else:
		rolled = draw.roll_one(
			state.wave_number,
			data_repo.base_shikigami_ids,
			state.meta_profile
		)
	var sid: String = str(rolled["shikigami_id"])
	var s_data: ShikigamiData = data_repo.shikigami_by_id.get(sid)
	var default_priority: int = (
		Enums.TargetPriority.AIR_FIRST
		if (s_data != null and s_data.target_mode == Enums.TargetMode.AIR_PRIORITY)
		else Enums.TargetPriority.FIRST
	)

	var inst := TowerInstance.create(
		state.next_instance_id,
		sid,
		int(rolled["tier"]),
		cell,
		true,
		default_priority
	)
	state.next_instance_id += 1
	state.towers.append(inst)
	pathfinder.set_cell_type(cell, Enums.CellType.DRAFT_CANDIDATE)

	var s_name: String = s_data.display_name if s_data != null else inst.shikigami_id
	var ink_col: Color = s_data.ink_color if s_data != null else Color("#3A3A3A")
	events.emit_sfx("place", 0.04)
	events.emit_signal("cell_vfx", "place", cell, ink_col, s_data.kanji_seal if s_data != null else "")
	events.emit_signal("log_message", App.l10n.t("log.place_candidate", {
		"name": s_name,
		"tier": Enums.tier_name(inst.tier),
		"cell": str(cell),
	}))

	if state.get_candidates().size() >= balance.draft_count_per_round:
		state.phase = Enums.RunPhase.PICK
		state.build_countdown = maxf(state.build_countdown, balance.build_grace_seconds)
		events.emit_signal("log_message", App.l10n.t("log.pick_prompt"))
	else:
		state.build_countdown = maxf(state.build_countdown, balance.build_grace_seconds)

	events.emit_signal("state_changed")
	return inst

func can_cancel_candidate(instance_id: int) -> bool:
	if state.phase != Enums.RunPhase.BUILD and state.phase != Enums.RunPhase.PICK:
		return false
	var t := state.get_tower_by_id(instance_id)
	return t != null and t.is_candidate

func cancel_candidate(instance_id: int) -> bool:
	if not can_cancel_candidate(instance_id):
		return false
	var t := state.get_tower_by_id(instance_id)
	if t == null:
		return false
	var s_data: ShikigamiData = data_repo.shikigami_by_id.get(t.shikigami_id)
	var s_name: String = s_data.display_name if s_data != null else t.shikigami_id
	var cell := t.cell

	state.towers.erase(t)
	pathfinder.set_cell_type(cell, Enums.CellType.EMPTY)
	state.reclaimed_draws.append({
		"shikigami_id": t.shikigami_id,
		"tier": t.tier,
	})
	if state.phase == Enums.RunPhase.PICK:
		state.phase = Enums.RunPhase.BUILD
	state.build_countdown = maxf(state.build_countdown, balance.build_grace_seconds)
	events.emit_sfx("tap")
	events.emit_signal("cell_vfx", "remove", cell, Color("#6E655A"), "")
	events.emit_signal("log_message", App.l10n.t("log.cancel_candidate", {
		"name": s_name,
		"tier": Enums.tier_name(t.tier),
	}))
	events.emit_signal("state_changed")
	return true

func cancel_last_candidate() -> bool:
	var cands := state.get_candidates()
	if cands.is_empty():
		return false
	return cancel_candidate(cands[cands.size() - 1].instance_id)

func get_next_reroll_spirit_cost() -> int:
	if state.rerolls_remaining > 0:
		return 0
	return balance.get_spirit_reroll_cost(state.round_spirit_rerolls_used)

func can_reroll_candidates() -> bool:
	if state.phase != Enums.RunPhase.PICK or state.get_candidates().is_empty():
		return false
	if state.rerolls_remaining > 0:
		return true
	return state.spirit >= get_next_reroll_spirit_cost()

func reroll_candidates() -> bool:
	if state.phase != Enums.RunPhase.PICK:
		return false
	var cands := state.get_candidates()
	if cands.is_empty():
		return false

	var used_spirit_cost: int = 0
	if state.rerolls_remaining > 0:
		state.rerolls_remaining -= 1
	else:
		used_spirit_cost = get_next_reroll_spirit_cost()
		if state.spirit < used_spirit_cost:
			events.emit_sfx("invalid")
			events.emit_signal("log_message", App.l10n.t("log.reroll_no_spirit", {"cost": used_spirit_cost}))
			return false
		state.spirit -= used_spirit_cost
		state.round_spirit_rerolls_used += 1

	for c in cands:
		var rolled: Dictionary = draw.roll_one(
			state.wave_number,
			data_repo.base_shikigami_ids,
			state.meta_profile
		)
		c.shikigami_id = str(rolled["shikigami_id"])
		c.tier = int(rolled["tier"])
		var s_data: ShikigamiData = data_repo.shikigami_by_id.get(c.shikigami_id)
		c.target_priority = (
			Enums.TargetPriority.AIR_FIRST
			if (s_data != null and s_data.target_mode == Enums.TargetMode.AIR_PRIORITY)
			else Enums.TargetPriority.FIRST
		)
		events.emit_signal("cell_vfx", "place", c.cell, Color("#C6932B"), "")

	events.emit_sfx("reroll")
	state.build_countdown = maxf(state.build_countdown, balance.build_grace_seconds)
	if used_spirit_cost > 0:
		events.emit_signal("log_message", App.l10n.t("log.reroll_spirit", {"cost": used_spirit_cost}))
	else:
		events.emit_signal("log_message", App.l10n.t("log.reroll_free", {"left": state.rerolls_remaining}))
	events.emit_signal("state_changed")
	return true

func keep_candidate(instance_id: int) -> bool:
	if state.phase != Enums.RunPhase.PICK:
		return false
	var chosen := state.get_tower_by_id(instance_id)
	if chosen == null or not chosen.is_candidate:
		return false

	events.emit_sfx("keep")
	events.emit_signal("cell_vfx", "keep", chosen.cell, Enums.tier_color(chosen.tier), "")
	_finalize_pick_and_start_combat(chosen, chosen.tier)
	return true

func same_round_merge(target_instance_id: int, upgrade_steps: int = 1) -> bool:
	if state.phase != Enums.RunPhase.PICK:
		return false
	var chosen := state.get_tower_by_id(target_instance_id)
	if chosen == null or not chosen.is_candidate:
		return false

	var options := SynthesisService.get_same_round_merge_options(state.get_candidates())
	var matched_opt: Dictionary = {}
	for opt in options:
		if int(opt["upgrade_steps"]) == upgrade_steps and opt["matching_ids"].has(target_instance_id):
			matched_opt = opt
			break

	if matched_opt.is_empty():
		return false

	var new_tier: int = int(matched_opt["to_tier"])
	events.emit_sfx("merge")
	events.emit_signal("cell_vfx", "merge", chosen.cell, Enums.tier_color(new_tier), Enums.tier_name(new_tier))
	events.emit_signal("log_message", App.l10n.t("log.same_round_merge", {"tier": Enums.tier_name(new_tier)}))
	_finalize_pick_and_start_combat(chosen, new_tier)
	return true

func _finalize_pick_and_start_combat(chosen: TowerInstance, final_tier: int) -> void:
	chosen.is_candidate = false
	chosen.tier = final_tier
	pathfinder.set_cell_type(chosen.cell, Enums.CellType.TOWER)

	var to_remove: Array[TowerInstance] = []
	for t in state.towers:
		if t.is_candidate:
			to_remove.append(t)

	for t in to_remove:
		state.towers.erase(t)
		_add_stone_lantern(t.cell)

	combat.start_combat_wave()

func _add_stone_lantern(cell: Vector2i) -> void:
	if not state.stone_lanterns.has(cell):
		state.stone_lanterns.append(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.STONE_LANTERN)

func ensure_path_or_break_blockers() -> Array[Vector2i]:
	if pathfinder.is_path_valid():
		return []

	var removable: Array[Vector2i] = []
	for c in state.stone_lanterns:
		removable.append(c)
	for t in state.towers:
		removable.append(t.cell)

	var broken := pathfinder.find_emergency_breakers(removable)
	for c in broken:
		if state.stone_lanterns.has(c):
			state.stone_lanterns.erase(c)
		var tw := state.get_tower_at(c)
		if tw != null:
			state.towers.erase(tw)
		pathfinder.set_cell_type(c, Enums.CellType.EMPTY)

	if not broken.is_empty():
		events.emit_signal("log_message", App.l10n.t("log.emergency_break", {"count": broken.size()}))
		events.emit_signal("emergency_blocks_broken", broken)
		events.emit_signal("state_changed")
	return broken

func force_block_cell_for_debug(cell: Vector2i) -> void:
	if not state.map_data.is_in_bounds(cell) or state.map_data.is_waypoint(cell):
		return
	if state.get_tower_at(cell) != null or state.stone_lanterns.has(cell):
		return
	_add_stone_lantern(cell)
	events.emit_signal("state_changed")

func _tower_effective_damage(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	var meta_lv: int = data_repo.get_effective_meta_level(tower.shikigami_id, state.meta_profile)
	var base_dmg: float = sd.get_damage_for_tier(tower.tier, meta_lv)
	return base_dmg * balance.get_infuse_damage_multiplier(tower.infuse_level) * balance.get_barrier_damage_multiplier(state.summon_level)

func _tower_effective_dps(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	return _tower_effective_damage(tower) * sd.attack_speed
