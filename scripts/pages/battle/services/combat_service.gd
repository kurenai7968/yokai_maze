class_name CombatService
extends RefCounted

var state: RunState
var events: BattleEvents
var pathfinder: GridPathfinder
var data_repo: GameDataRepository
var balance: BalanceConfig

func _init(
	p_state: RunState,
	p_events: BattleEvents,
	p_pathfinder: GridPathfinder,
	p_data_repo: GameDataRepository,
	p_balance: BalanceConfig
) -> void:
	state = p_state
	events = p_events
	pathfinder = p_pathfinder
	data_repo = p_data_repo
	balance = p_balance

func get_upcoming_wave() -> WaveData:
	return data_repo.get_wave(state.wave_number)

func set_battle_speed(speed: float) -> void:
	if balance.valid_speeds.has(speed):
		state.battle_speed = speed
		events.emit_sfx("tap")
		events.emit_signal("state_changed")

func cycle_battle_speed() -> void:
	var idx: int = balance.valid_speeds.find(state.battle_speed)
	idx = (idx + 1) % balance.valid_speeds.size()
	set_battle_speed(balance.valid_speeds[idx])

func set_paused(paused: bool) -> void:
	if state.is_paused == paused:
		return
	state.is_paused = paused
	events.emit_signal("state_changed")

func toggle_pause() -> bool:
	set_paused(not state.is_paused)
	events.emit_sfx("tap")
	return state.is_paused

func start_combat_wave() -> void:
	state.reclaimed_draws.clear()
	_ensure_path_or_break_blockers()
	state.phase = Enums.RunPhase.COMBAT
	state.active_wave = data_repo.get_wave(state.wave_number)
	state.pending_spawn_count = state.active_wave.count
	state.spawn_timer = 0.0
	state.enemies.clear()
	events.emit_signal("combat_intensity_changed", true)
	if state.active_wave.is_boss:
		events.emit_sfx("boss_incoming")
		events.emit_signal("boss_incoming", state.wave_number, state.active_wave.enemy_name)
	else:
		events.emit_sfx("wave_start")
	events.emit_signal("log_message", App.l10n.t("log.wave_start", {
		"wave": state.wave_number,
		"enemy": state.active_wave.enemy_name,
	}))
	events.emit_signal("state_changed")

func step_combat(delta: float) -> void:
	if state.phase != Enums.RunPhase.COMBAT or state.active_wave == null or state.is_paused:
		return

	var dt: float = delta * state.battle_speed
	if dt <= 0.0:
		return

	# 1. Spawn enemies
	if state.pending_spawn_count > 0:
		state.spawn_timer -= dt
		if state.spawn_timer <= 0.0:
			_spawn_one_enemy()
			state.pending_spawn_count -= 1
			state.spawn_timer = state.active_wave.spawn_interval

	# 2. Move enemies, process burn DoT attribution & check leaks
	for e in state.enemies:
		if not e.alive:
			continue
		var step_res := e.step(dt)
		var b_dmg: float = float(step_res["burn_damage"])
		if b_dmg > 0.0:
			var src := state.get_tower_by_id(int(step_res["burn_source_id"]))
			if src != null:
				src.total_damage_dealt += b_dmg
				if bool(step_res["burn_killed"]):
					src.kills += 1
		if e.reached_goal:
			var hp_loss: int = 5 if e.is_boss else 1
			state.shrine_hp = maxi(0, state.shrine_hp - hp_loss)
			events.emit_signal("log_message", App.l10n.t("log.shrine_hit", {"loss": hp_loss, "hp": state.shrine_hp}))
			if state.shrine_hp <= 0:
				_handle_defeat()
				return

	# 3. Towers acquire targets & fire
	for t in state.towers:
		if t.is_candidate:
			continue
		if t.attack_cooldown > 0.0:
			t.attack_cooldown -= dt
		if t.attack_cooldown <= 0.0:
			if _tower_try_attack(t):
				var s_data: ShikigamiData = data_repo.shikigami_by_id.get(t.shikigami_id)
				var atk_spd: float = s_data.attack_speed if s_data != null else 1.0
				t.attack_cooldown = 1.0 / maxf(0.1, atk_spd)

	# 4. Collect rewards from slain enemies
	var alive_enemies: Array[EnemyInstance] = []
	for e in state.enemies:
		if e.alive:
			alive_enemies.append(e)
		elif not e.reached_goal:
			state.spirit += e.reward_spirit
	state.enemies = alive_enemies

	# 5. Check wave clear
	if state.pending_spawn_count <= 0 and state.enemies.is_empty():
		_handle_wave_cleared()

func _spawn_one_enemy() -> void:
	var path: PackedVector2Array = (
		pathfinder.compute_flying_path()
		if state.active_wave.is_flying
		else pathfinder.compute_full_path()
	)
	var e := EnemyInstance.from_wave(state.next_enemy_id, state.active_wave, path)
	state.next_enemy_id += 1
	state.enemies.append(e)

func _score_enemy_for_tower(e: EnemyInstance, priority: int) -> float:
	match priority:
		Enums.TargetPriority.HIGHEST_HP:
			return e.hp * 100.0 + e.distance_traveled
		Enums.TargetPriority.LOWEST_HP:
			return (1000000.0 - e.hp) * 100.0 + e.distance_traveled
		Enums.TargetPriority.AIR_FIRST:
			return (1000000.0 if e.is_flying else 0.0) + e.distance_traveled
		_:
			return e.distance_traveled

func _deal_and_record(tower: TowerInstance, target: EnemyInstance, raw_dmg: float) -> float:
	var was_alive := target.alive
	var dealt := target.apply_damage(raw_dmg)
	tower.total_damage_dealt += dealt
	if was_alive and not target.alive:
		tower.kills += 1
	return dealt

func _tower_try_attack(tower: TowerInstance) -> bool:
	var s_data: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if s_data == null:
		return false

	var origin := Vector2(tower.cell)
	var best_target: EnemyInstance = null
	var best_score: float = -INF

	for e in state.enemies:
		if not e.alive:
			continue
		if s_data.target_mode == Enums.TargetMode.GROUND_ONLY and e.is_flying:
			continue
		if origin.distance_to(e.position) > s_data.attack_range:
			continue

		var score: float = _score_enemy_for_tower(e, tower.target_priority)
		if score > best_score:
			best_score = score
			best_target = e

	if best_target == null:
		return false

	var dmg: float = _tower_effective_damage(tower)
	var primary_dealt: float = 0.0

	# Apply primary hit + special effect
	match s_data.special_effect_id:
		"burn":
			primary_dealt = _deal_and_record(tower, best_target, dmg)
			best_target.apply_burn(dmg * s_data.effect_power, 3.0, tower.instance_id)
		"slow", "rapid_slow":
			primary_dealt = _deal_and_record(tower, best_target, dmg)
			best_target.apply_slow(s_data.effect_power, 2.2)
		"shred":
			best_target.apply_shred(s_data.effect_power, 4.0)
			primary_dealt = _deal_and_record(tower, best_target, dmg)
		"anti_air":
			var final_dmg: float = dmg * (s_data.effect_power if best_target.is_flying else 1.0)
			primary_dealt = _deal_and_record(tower, best_target, final_dmg)
		"chain":
			primary_dealt = _deal_and_record(tower, best_target, dmg)
			_apply_chain_hits(tower, best_target, dmg * 0.65, int(s_data.effect_power), s_data.ink_color)
		"burn_slow":
			primary_dealt = _deal_and_record(tower, best_target, dmg)
			best_target.apply_burn(dmg * s_data.effect_power, 3.5, tower.instance_id)
			best_target.apply_slow(0.35, 2.5)
		"anti_air_chain":
			var aa_dmg: float = dmg * (1.6 if best_target.is_flying else 1.0)
			primary_dealt = _deal_and_record(tower, best_target, aa_dmg)
			_apply_chain_hits(tower, best_target, aa_dmg * 0.6, int(s_data.effect_power), s_data.ink_color)
		"double_strike":
			primary_dealt = _deal_and_record(tower, best_target, dmg)
			if best_target.alive:
				primary_dealt += _deal_and_record(tower, best_target, dmg * 0.75)
		"frost_shred":
			best_target.apply_shred(0.35, 3.5)
			best_target.apply_slow(s_data.effect_power, 3.0)
			primary_dealt = _deal_and_record(tower, best_target, dmg)
		_:
			primary_dealt = _deal_and_record(tower, best_target, dmg)

	events.emit_signal("tower_attacked", tower.instance_id)
	events.emit_signal("attack_vfx", origin, best_target.position, s_data.ink_color)
	events.emit_signal("combat_vfx", s_data.special_effect_id, origin, best_target.position, s_data.ink_color, primary_dealt)
	return true

func _apply_chain_hits(tower: TowerInstance, primary: EnemyInstance, chain_dmg: float, bounces: int, color: Color) -> void:
	var hit_ids: Array[int] = [primary.enemy_id]
	var cur_pos := primary.position
	for _i in range(bounces):
		var next_e: EnemyInstance = null
		var min_d: float = 2.6
		for e in state.enemies:
			if not e.alive or hit_ids.has(e.enemy_id):
				continue
			var d := cur_pos.distance_to(e.position)
			if d < min_d:
				min_d = d
				next_e = e
		if next_e == null:
			break
		var dealt := _deal_and_record(tower, next_e, chain_dmg)
		events.emit_signal("attack_vfx", cur_pos, next_e.position, color)
		events.emit_signal("combat_vfx", "chain", cur_pos, next_e.position, color, dealt)
		hit_ids.append(next_e.enemy_id)
		cur_pos = next_e.position

func continue_endless() -> bool:
	if state.phase != Enums.RunPhase.VICTORY:
		return false
	state.endless_mode = true
	state.wave_number = balance.standard_max_wave + 1
	state.round_spirit_rerolls_used = 0
	state.build_countdown = balance.build_countdown_seconds
	state.phase = Enums.RunPhase.BUILD
	events.emit_signal("log_message", App.l10n.t("log.endless_enter", {"wave": state.wave_number}))
	events.emit_signal("state_changed")
	return true

func debug_jump_to_wave(target_wave: int) -> void:
	state.wave_number = maxi(1, target_wave)
	if state.wave_number > balance.standard_max_wave:
		state.endless_mode = true
	# Clear active combat and any unpicked candidates cleanly
	state.enemies.clear()
	state.pending_spawn_count = 0
	for t in state.get_candidates():
		pathfinder.set_cell_type(t.cell, Enums.CellType.EMPTY)
		state.towers.erase(t)
	state.phase = Enums.RunPhase.BUILD
	state.round_spirit_rerolls_used = 0
	state.build_countdown = balance.build_countdown_seconds
	events.emit_signal("log_message", App.l10n.t("log.debug_jump", {"wave": state.wave_number}))
	events.emit_signal("state_changed")

func _handle_wave_cleared() -> void:
	var cleared_wave: int = state.wave_number
	state.spirit += state.active_wave.clear_bonus_spirit
	events.emit_signal("log_message", App.l10n.t("log.wave_clear", {
		"wave": cleared_wave,
		"bonus": state.active_wave.clear_bonus_spirit,
	}))

	events.emit_signal("combat_intensity_changed", false)
	if state.meta_profile != null and state.map_data != null:
		state.meta_profile.record_map_progress(_get_progress_record_key(), cleared_wave, cleared_wave >= balance.standard_max_wave)

	if not state.endless_mode and cleared_wave >= balance.standard_max_wave:
		state.phase = Enums.RunPhase.VICTORY
		var earned: int = 0
		if not state.victory_reward_claimed:
			earned = MetaProfile.calculate_run_reward(cleared_wave, true, _get_magatama_multiplier())
			state.victory_reward_claimed = true
			if state.meta_profile != null:
				state.meta_profile.magatama += earned
		state.last_magatama_earned = earned
		events.emit_sfx("victory")
		events.emit_signal("wave_cleared", cleared_wave)
		events.emit_signal("log_message", App.l10n.t("log.victory", {"earned": earned}))
		events.emit_signal("run_finished", true, earned)
		events.emit_signal("state_changed")
		return

	state.wave_number += 1
	state.round_spirit_rerolls_used = 0
	state.build_countdown = balance.build_countdown_seconds
	state.phase = Enums.RunPhase.BUILD
	var next_wave := get_upcoming_wave()
	if next_wave != null and next_wave.is_flying:
		events.emit_sfx("air_warning")
	events.emit_signal("wave_cleared", cleared_wave)
	events.emit_signal("state_changed")

func _handle_defeat() -> void:
	state.phase = Enums.RunPhase.DEFEAT
	events.emit_signal("combat_intensity_changed", false)
	state.enemies.clear()
	state.pending_spawn_count = 0
	var earned: int = 0
	var cleared_count: int = maxi(0, state.wave_number - 1)
	var mult: float = _get_magatama_multiplier()
	if state.meta_profile != null and state.map_data != null:
		state.meta_profile.record_map_progress(_get_progress_record_key(), cleared_count, state.victory_reward_claimed or cleared_count >= balance.standard_max_wave)
	if not state.victory_reward_claimed:
		if state.endless_mode and cleared_count >= balance.standard_max_wave:
			var std_part: int = MetaProfile.calculate_run_reward(balance.standard_max_wave, true, mult)
			var endless_extra: int = int(roundf(float(cleared_count - balance.standard_max_wave) * 12.0 * mult))
			earned = std_part + endless_extra
		else:
			earned = MetaProfile.calculate_run_reward(cleared_count, false, mult)
		if state.meta_profile != null:
			state.meta_profile.magatama += earned
	else:
		# Extra endless bonus after already claiming W20 victory reward
		var endless_waves: int = maxi(0, cleared_count - balance.standard_max_wave)
		earned = int(roundf(float(endless_waves) * 12.0 * mult))
		if state.meta_profile != null:
			state.meta_profile.magatama += earned
	state.last_magatama_earned = earned
	events.emit_sfx("defeat")
	events.emit_signal("log_message", App.l10n.t("log.defeat", {"wave": state.wave_number, "earned": earned}))
	events.emit_signal("run_finished", false, earned)
	events.emit_signal("state_changed")

func _get_progress_record_key() -> String:
	if state.run_mode == Enums.RunMode.ENDLESS:
		return "endless"
	if state.map_data != null and state.map_data.is_random:
		return "random"
	return state.map_data.id if state.map_data != null else "shrine_courtyard"

func _get_magatama_multiplier() -> float:
	if state.map_data != null:
		return maxf(1.0, state.map_data.magatama_multiplier)
	return 1.0

func _tower_effective_damage(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	var meta_lv: int = data_repo.get_effective_meta_level(tower.shikigami_id, state.meta_profile)
	var base_dmg: float = sd.get_damage_for_tier(tower.tier, meta_lv)
	return base_dmg * balance.get_infuse_damage_multiplier(tower.infuse_level) * balance.get_barrier_damage_multiplier(state.summon_level)

func _ensure_path_or_break_blockers() -> Array[Vector2i]:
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
