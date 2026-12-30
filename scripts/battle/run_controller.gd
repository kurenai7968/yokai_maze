class_name RunController
extends RefCounted

signal state_changed
signal log_message(msg: String)
signal attack_vfx(from_cell: Vector2, to_pos: Vector2, color: Color)
signal emergency_blocks_broken(cells: Array[Vector2i])
signal wave_cleared(wave_number: int)
signal run_finished(victory: bool, magatama_earned: int)

const DRAFT_COUNT_PER_ROUND: int = 4
const VALID_SPEEDS: Array[float] = [1.0, 2.0, 3.0]

var map_data: MapData
var pathfinder: GridPathfinder = GridPathfinder.new()
var draw_engine: DrawEngine = DrawEngine.new()
var meta_profile: MetaProfile

var phase: int = Enums.RunPhase.BUILD
var wave_number: int = 1
var endless_mode: bool = false
var victory_reward_claimed: bool = false

var spirit: int = 60
var shrine_hp: int = 20
var max_shrine_hp: int = 20
var summon_level: int = 1
var rerolls_remaining: int = 1
var battle_speed: float = 1.0

var towers: Array[TowerInstance] = []
var stone_lanterns: Array[Vector2i] = []
var enemies: Array[EnemyInstance] = []

var active_wave: WaveData
var pending_spawn_count: int = 0
var spawn_timer: float = 0.0

var next_instance_id: int = 1
var next_enemy_id: int = 1

func start_new_run(p_map_data: MapData, p_meta_profile: MetaProfile, p_seed: int = 0) -> void:
	map_data = p_map_data
	meta_profile = p_meta_profile
	pathfinder.setup(map_data)
	draw_engine = DrawEngine.new(p_seed)

	phase = Enums.RunPhase.BUILD
	wave_number = 1
	endless_mode = false
	victory_reward_claimed = false
	spirit = 60
	shrine_hp = 20
	max_shrine_hp = 20
	summon_level = 1
	rerolls_remaining = meta_profile.get_max_rerolls() if meta_profile != null else 1
	battle_speed = 1.0

	towers.clear()
	stone_lanterns.clear()
	enemies.clear()
	active_wave = null
	pending_spawn_count = 0
	spawn_timer = 0.0
	next_instance_id = 1
	next_enemy_id = 1

	emit_signal("log_message", "新局開始：%s（改命次數：%d）" % [map_data.display_name, rerolls_remaining])
	emit_signal("state_changed")

func get_upcoming_wave() -> WaveData:
	return GameDatabase.get_wave(wave_number)

func get_candidates() -> Array[TowerInstance]:
	var list: Array[TowerInstance] = []
	for t in towers:
		if t.is_candidate:
			list.append(t)
	return list

func get_permanent_towers() -> Array[TowerInstance]:
	var list: Array[TowerInstance] = []
	for t in towers:
		if not t.is_candidate:
			list.append(t)
	return list

func get_tower_at(cell: Vector2i) -> TowerInstance:
	for t in towers:
		if t.cell == cell:
			return t
	return null

func get_tower_by_id(id: int) -> TowerInstance:
	for t in towers:
		if t.instance_id == id:
			return t
	return null

func set_battle_speed(speed: float) -> void:
	if VALID_SPEEDS.has(speed):
		battle_speed = speed
		emit_signal("state_changed")

func cycle_battle_speed() -> void:
	var idx: int = VALID_SPEEDS.find(battle_speed)
	idx = (idx + 1) % VALID_SPEEDS.size()
	set_battle_speed(VALID_SPEEDS[idx])

# Two-step placement preview (BUILD phase only)
func preview_place_candidate(cell: Vector2i) -> Dictionary:
	if phase != Enums.RunPhase.BUILD:
		return {
			"valid": false,
			"reason": "目前非佈陣階段",
			"new_path": PackedVector2Array(),
			"current_length": 0,
			"new_length": 0,
			"delta_steps": 0,
		}
	return pathfinder.preview_placement(cell)

func place_candidate(cell: Vector2i) -> TowerInstance:
	if phase != Enums.RunPhase.BUILD:
		return null
	if get_candidates().size() >= DRAFT_COUNT_PER_ROUND:
		return null
	if not pathfinder.can_place_at(cell):
		emit_signal("log_message", "無法落子於 %s：該格不可放置或會封死路徑" % str(cell))
		return null

	var rolled: Dictionary = draw_engine.roll_one(
		summon_level,
		GameDatabase.base_shikigami_ids,
		meta_profile
	)
	var inst := TowerInstance.create(
		next_instance_id,
		str(rolled["shikigami_id"]),
		int(rolled["tier"]),
		cell,
		true
	)
	next_instance_id += 1
	towers.append(inst)
	pathfinder.set_cell_type(cell, Enums.CellType.DRAFT_CANDIDATE)

	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(inst.shikigami_id)
	var s_name: String = s_data.display_name if s_data != null else inst.shikigami_id
	emit_signal("log_message", "召喚候選：%s（%s）於 %s" % [s_name, Enums.tier_name(inst.tier), str(cell)])

	if get_candidates().size() >= DRAFT_COUNT_PER_ROUND:
		phase = Enums.RunPhase.PICK
		emit_signal("log_message", "已放置 4 隻式神，請選擇保留 1 隻、同回合直合或改命重抽")

	emit_signal("state_changed")
	return inst

# Reroll all 4 placed candidates in-place during PICK phase
func reroll_candidates() -> bool:
	if phase != Enums.RunPhase.PICK:
		return false
	if rerolls_remaining <= 0:
		emit_signal("log_message", "改命次數已用盡")
		return false

	var cands := get_candidates()
	if cands.is_empty():
		return false

	rerolls_remaining -= 1
	for c in cands:
		var rolled: Dictionary = draw_engine.roll_one(
			summon_level,
			GameDatabase.base_shikigami_ids,
			meta_profile
		)
		c.shikigami_id = str(rolled["shikigami_id"])
		c.tier = int(rolled["tier"])

	emit_signal("log_message", "【改命重抽】已重新召喚 4 隻式神（剩餘 %d 次）" % rerolls_remaining)
	emit_signal("state_changed")
	return true

func keep_candidate(instance_id: int) -> bool:
	if phase != Enums.RunPhase.PICK:
		return false
	var chosen := get_tower_by_id(instance_id)
	if chosen == null or not chosen.is_candidate:
		return false

	_finalize_pick_and_start_combat(chosen, chosen.tier)
	return true

func same_round_merge(target_instance_id: int, upgrade_steps: int = 1) -> bool:
	if phase != Enums.RunPhase.PICK:
		return false
	var chosen := get_tower_by_id(target_instance_id)
	if chosen == null or not chosen.is_candidate:
		return false

	var options := SynthesisEngine.get_same_round_merge_options(get_candidates())
	var matched_opt: Dictionary = {}
	for opt in options:
		if int(opt["upgrade_steps"]) == upgrade_steps and opt["matching_ids"].has(target_instance_id):
			matched_opt = opt
			break

	if matched_opt.is_empty():
		return false

	var new_tier: int = int(matched_opt["to_tier"])
	emit_signal("log_message", "【同回合直合】升階為 %s！" % Enums.tier_name(new_tier))
	_finalize_pick_and_start_combat(chosen, new_tier)
	return true

func _finalize_pick_and_start_combat(chosen: TowerInstance, final_tier: int) -> void:
	chosen.is_candidate = false
	chosen.tier = final_tier
	pathfinder.set_cell_type(chosen.cell, Enums.CellType.TOWER)

	var to_remove: Array[TowerInstance] = []
	for t in towers:
		if t.is_candidate:
			to_remove.append(t)

	for t in to_remove:
		towers.erase(t)
		_add_stone_lantern(t.cell)

	_start_combat_wave()

func _add_stone_lantern(cell: Vector2i) -> void:
	if not stone_lanterns.has(cell):
		stone_lanterns.append(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.STONE_LANTERN)

# Allowed in BUILD, PICK, AND COMBAT (does not alter maze passability!)
func evaluate_current_recipes(extra_candidate: TowerInstance = null) -> Dictionary:
	var unlocked: Array[String] = (
		meta_profile.unlocked_recipes
		if meta_profile != null
		else GameDatabase.get_default_unlocked_recipe_ids()
	)
	return SynthesisEngine.evaluate_recipes(
		towers,
		GameDatabase.recipes_ordered,
		unlocked,
		extra_candidate
	)

func synthesize_recipe(recipe_id: String, preferred_primary_id: int = -1) -> bool:
	if phase == Enums.RunPhase.VICTORY or phase == Enums.RunPhase.DEFEAT:
		return false
	var eval := evaluate_current_recipes()
	var match_entry: Dictionary = {}
	for entry in eval["craftable"]:
		if entry["recipe"].id == recipe_id:
			match_entry = entry
			break
	if match_entry.is_empty():
		return false

	var recipe: RecipeData = match_entry["recipe"]
	var matched_ids: Array = match_entry["matched_ids"]
	var primary_id: int = int(match_entry["primary_id"])
	if preferred_primary_id != -1 and matched_ids.has(preferred_primary_id):
		primary_id = preferred_primary_id

	var primary_tower := get_tower_by_id(primary_id)
	if primary_tower == null:
		return false

	# Upgrade primary tower into the Great Yokai / Deity
	primary_tower.shikigami_id = recipe.result_tower_id
	primary_tower.tier = Enums.Tier.DIVINE
	primary_tower.attack_cooldown = 0.0
	pathfinder.set_cell_type(primary_tower.cell, Enums.CellType.TOWER)

	# Remaining consumed ingredients become Stone Lanterns so maze topology stays intact
	for tid in matched_ids:
		if int(tid) == primary_id:
			continue
		var consumed := get_tower_by_id(int(tid))
		if consumed != null:
			var c_cell := consumed.cell
			towers.erase(consumed)
			_add_stone_lantern(c_cell)

	emit_signal("log_message", "【結印成功】召喚大妖怪「%s」！" % recipe.display_name)
	emit_signal("state_changed")
	return true

# Allowed in BUILD, PICK, AND COMBAT
func upgrade_summon_array() -> bool:
	if phase == Enums.RunPhase.VICTORY or phase == Enums.RunPhase.DEFEAT:
		return false
	var cost: int = GameDatabase.get_summon_upgrade_cost(summon_level)
	if cost < 0 or spirit < cost:
		return false
	spirit -= cost
	summon_level += 1
	emit_signal("log_message", "召喚陣升至 Lv.%d！" % summon_level)
	emit_signal("state_changed")
	return true

# STRICTLY forbidden during COMBAT (maze structure locked in combat)
func can_remove_stone_lantern(cell: Vector2i) -> bool:
	if phase == Enums.RunPhase.COMBAT or phase == Enums.RunPhase.VICTORY or phase == Enums.RunPhase.DEFEAT:
		return false
	if spirit < GameDatabase.LANTERN_REMOVE_COST:
		return false
	return stone_lanterns.has(cell)

func remove_stone_lantern(cell: Vector2i) -> bool:
	if not can_remove_stone_lantern(cell):
		if phase == Enums.RunPhase.COMBAT:
			emit_signal("log_message", "戰鬥中迷宮已鎖定，無法拆除石燈")
		return false
	spirit -= GameDatabase.LANTERN_REMOVE_COST
	stone_lanterns.erase(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.EMPTY)
	emit_signal("log_message", "已破除 %s 的封印石燈（消耗 %d 靈力）" % [str(cell), GameDatabase.LANTERN_REMOVE_COST])
	emit_signal("state_changed")
	return true

# Gem TD style emergency fallback: if path is somehow blocked, destroy minimal blockers
func ensure_path_or_break_blockers() -> Array[Vector2i]:
	if pathfinder.is_path_valid():
		return []

	var removable: Array[Vector2i] = []
	for c in stone_lanterns:
		removable.append(c)
	for t in towers:
		removable.append(t.cell)

	var broken := pathfinder.find_emergency_breakers(removable)
	for c in broken:
		if stone_lanterns.has(c):
			stone_lanterns.erase(c)
		var tw := get_tower_at(c)
		if tw != null:
			towers.erase(tw)
		pathfinder.set_cell_type(c, Enums.CellType.EMPTY)

	if not broken.is_empty():
		emit_signal("log_message", "【異常防卡死】偵測到路徑封死，已自動破除 %d 格阻擋物！" % broken.size())
		emit_signal("emergency_blocks_broken", broken)
		emit_signal("state_changed")
	return broken

# Debug helper to simulate an illegal path block and test emergency fallback
func force_block_cell_for_debug(cell: Vector2i) -> void:
	if not map_data.is_in_bounds(cell) or map_data.is_waypoint(cell):
		return
	if get_tower_at(cell) != null or stone_lanterns.has(cell):
		return
	_add_stone_lantern(cell)
	emit_signal("state_changed")

func _start_combat_wave() -> void:
	ensure_path_or_break_blockers()
	phase = Enums.RunPhase.COMBAT
	active_wave = GameDatabase.get_wave(wave_number)
	pending_spawn_count = active_wave.count
	spawn_timer = 0.0
	enemies.clear()
	emit_signal("log_message", "第 %d 波「%s」開始！" % [wave_number, active_wave.enemy_name])
	emit_signal("state_changed")

func step_combat(delta: float) -> void:
	if phase != Enums.RunPhase.COMBAT or active_wave == null:
		return

	var dt: float = delta * battle_speed
	if dt <= 0.0:
		return

	# 1. Spawn enemies
	if pending_spawn_count > 0:
		spawn_timer -= dt
		if spawn_timer <= 0.0:
			_spawn_one_enemy()
			pending_spawn_count -= 1
			spawn_timer = active_wave.spawn_interval

	# 2. Move enemies & check leaks
	for e in enemies:
		if not e.alive:
			continue
		e.step(dt)
		if e.reached_goal:
			var hp_loss: int = 5 if e.is_boss else 1
			shrine_hp = maxi(0, shrine_hp - hp_loss)
			emit_signal("log_message", "穢鬼突破結界！神社血量 -%d（剩餘 %d）" % [hp_loss, shrine_hp])
			if shrine_hp <= 0:
				_handle_defeat()
				return

	# 3. Towers acquire targets & fire
	for t in towers:
		if t.is_candidate:
			continue
		if t.attack_cooldown > 0.0:
			t.attack_cooldown -= dt
		if t.attack_cooldown <= 0.0:
			if _tower_try_attack(t):
				var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
				var atk_spd: float = s_data.attack_speed if s_data != null else 1.0
				t.attack_cooldown = 1.0 / maxf(0.1, atk_spd)

	# 4. Collect rewards from slain enemies
	var alive_enemies: Array[EnemyInstance] = []
	for e in enemies:
		if e.alive:
			alive_enemies.append(e)
		elif not e.reached_goal:
			spirit += e.reward_spirit
	enemies = alive_enemies

	# 5. Check wave clear
	if pending_spawn_count <= 0 and enemies.is_empty():
		_handle_wave_cleared()

func _spawn_one_enemy() -> void:
	var path: PackedVector2Array = (
		pathfinder.compute_flying_path()
		if active_wave.is_flying
		else pathfinder.compute_full_path()
	)
	var e := EnemyInstance.from_wave(next_enemy_id, active_wave, path)
	next_enemy_id += 1
	enemies.append(e)

func _tower_try_attack(tower: TowerInstance) -> bool:
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(tower.shikigami_id)
	if s_data == null:
		return false

	var origin := Vector2(tower.cell)
	var best_target: EnemyInstance = null
	var best_score: float = -1.0

	for e in enemies:
		if not e.alive:
			continue
		if s_data.target_mode == Enums.TargetMode.GROUND_ONLY and e.is_flying:
			continue
		if origin.distance_to(e.position) > s_data.attack_range:
			continue

		var score: float = e.distance_traveled
		if s_data.target_mode == Enums.TargetMode.AIR_PRIORITY and e.is_flying:
			score += 10000.0
		if score > best_score:
			best_score = score
			best_target = e

	if best_target == null:
		return false

	var meta_lv: int = meta_profile.get_tower_upgrade_level(tower.shikigami_id) if meta_profile != null else 0
	var dmg: float = s_data.get_damage_for_tier(tower.tier, meta_lv)

	# Apply primary hit + special effect
	match s_data.special_effect_id:
		"burn":
			best_target.apply_damage(dmg)
			best_target.apply_burn(dmg * s_data.effect_power, 3.0)
		"slow", "rapid_slow":
			best_target.apply_damage(dmg)
			best_target.apply_slow(s_data.effect_power, 2.2)
		"shred":
			best_target.apply_shred(s_data.effect_power, 4.0)
			best_target.apply_damage(dmg)
		"anti_air":
			var final_dmg: float = dmg * (s_data.effect_power if best_target.is_flying else 1.0)
			best_target.apply_damage(final_dmg)
		"chain":
			best_target.apply_damage(dmg)
			_apply_chain_hits(best_target, dmg * 0.65, int(s_data.effect_power), s_data.ink_color)
		"burn_slow":
			best_target.apply_damage(dmg)
			best_target.apply_burn(dmg * s_data.effect_power, 3.5)
			best_target.apply_slow(0.35, 2.5)
		"anti_air_chain":
			var aa_dmg: float = dmg * (1.6 if best_target.is_flying else 1.0)
			best_target.apply_damage(aa_dmg)
			_apply_chain_hits(best_target, aa_dmg * 0.6, int(s_data.effect_power), s_data.ink_color)
		"double_strike":
			best_target.apply_damage(dmg)
			if best_target.alive:
				best_target.apply_damage(dmg * 0.75)
		"frost_shred":
			best_target.apply_shred(0.35, 3.5)
			best_target.apply_slow(s_data.effect_power, 3.0)
			best_target.apply_damage(dmg)
		_:
			best_target.apply_damage(dmg)

	emit_signal("attack_vfx", origin, best_target.position, s_data.ink_color)
	return true

func _apply_chain_hits(primary: EnemyInstance, chain_dmg: float, bounces: int, color: Color) -> void:
	var hit_ids: Array[int] = [primary.enemy_id]
	var cur_pos := primary.position
	for _i in range(bounces):
		var next_e: EnemyInstance = null
		var min_d: float = 2.6
		for e in enemies:
			if not e.alive or hit_ids.has(e.enemy_id):
				continue
			var d := cur_pos.distance_to(e.position)
			if d < min_d:
				min_d = d
				next_e = e
		if next_e == null:
			break
		next_e.apply_damage(chain_dmg)
		emit_signal("attack_vfx", cur_pos, next_e.position, color)
		hit_ids.append(next_e.enemy_id)
		cur_pos = next_e.position

func _handle_wave_cleared() -> void:
	var cleared_wave: int = wave_number
	spirit += active_wave.clear_bonus_spirit
	emit_signal("log_message", "第 %d 波清場！獲得 %d 靈力" % [cleared_wave, active_wave.clear_bonus_spirit])

	if not endless_mode and cleared_wave >= GameDatabase.STANDARD_MAX_WAVE:
		phase = Enums.RunPhase.VICTORY
		var earned: int = 0
		if not victory_reward_claimed:
			earned = MetaProfile.calculate_run_reward(cleared_wave, true)
			victory_reward_claimed = true
			if meta_profile != null:
				meta_profile.magatama += earned
		emit_signal("wave_cleared", cleared_wave)
		emit_signal("log_message", "【結界圓滿】通關 20 波！獲得 %d 勾玉，可選擇進入無盡模式！" % earned)
		emit_signal("run_finished", true, earned)
		emit_signal("state_changed")
		return

	wave_number += 1
	phase = Enums.RunPhase.BUILD
	emit_signal("wave_cleared", cleared_wave)
	emit_signal("state_changed")

func continue_endless() -> bool:
	if phase != Enums.RunPhase.VICTORY:
		return false
	endless_mode = true
	wave_number = GameDatabase.STANDARD_MAX_WAVE + 1
	phase = Enums.RunPhase.BUILD
	emit_signal("log_message", "進入無盡模式：第 %d 波！" % wave_number)
	emit_signal("state_changed")
	return true

func _handle_defeat() -> void:
	phase = Enums.RunPhase.DEFEAT
	enemies.clear()
	pending_spawn_count = 0
	var earned: int = 0
	if not victory_reward_claimed:
		earned = MetaProfile.calculate_run_reward(maxi(0, wave_number - 1), false)
		if meta_profile != null:
			meta_profile.magatama += earned
	else:
		# Extra endless bonus
		var endless_waves: int = maxi(0, wave_number - 1 - GameDatabase.STANDARD_MAX_WAVE)
		earned = endless_waves * 12
		if meta_profile != null:
			meta_profile.magatama += earned
	emit_signal("log_message", "【結界破碎】止步第 %d 波，獲得 %d 勾玉" % [wave_number, earned])
	emit_signal("run_finished", false, earned)
	emit_signal("state_changed")

# Debug helper: jump directly to a target wave in BUILD phase
func debug_jump_to_wave(target_wave: int) -> void:
	wave_number = maxi(1, target_wave)
	if wave_number > GameDatabase.STANDARD_MAX_WAVE:
		endless_mode = true
	# Clear active combat and any unpicked candidates cleanly
	enemies.clear()
	pending_spawn_count = 0
	for t in get_candidates():
		pathfinder.set_cell_type(t.cell, Enums.CellType.EMPTY)
		towers.erase(t)
	phase = Enums.RunPhase.BUILD
	emit_signal("log_message", "[Debug] 已跳至第 %d 波（佈陣階段）" % wave_number)
	emit_signal("state_changed")

# Mid-run auto-save snapshot serialization
func to_snapshot() -> Dictionary:
	var lantern_arr: Array[Dictionary] = []
	for c in stone_lanterns:
		lantern_arr.append({"x": c.x, "y": c.y})
	var tower_arr: Array[Dictionary] = []
	for t in towers:
		if not t.is_candidate:
			tower_arr.append(t.to_dict())
	return {
		"version": 1,
		"map_id": map_data.id,
		"wave_number": wave_number,
		"endless_mode": endless_mode,
		"victory_reward_claimed": victory_reward_claimed,
		"spirit": spirit,
		"shrine_hp": shrine_hp,
		"max_shrine_hp": max_shrine_hp,
		"summon_level": summon_level,
		"rerolls_remaining": rerolls_remaining,
		"battle_speed": battle_speed,
		"next_instance_id": next_instance_id,
		"rng_state": str(draw_engine.rng.state),
		"stone_lanterns": lantern_arr,
		"towers": tower_arr,
	}

func load_from_snapshot(data: Dictionary, p_meta_profile: MetaProfile) -> bool:
	if data.is_empty() or not data.has("map_id"):
		return false
	var m := GameDatabase.get_map(str(data["map_id"]))
	start_new_run(m, p_meta_profile, 0)

	wave_number = maxi(1, int(data.get("wave_number", 1)))
	endless_mode = bool(data.get("endless_mode", false))
	victory_reward_claimed = bool(data.get("victory_reward_claimed", false))
	spirit = int(data.get("spirit", 60))
	shrine_hp = int(data.get("shrine_hp", 20))
	max_shrine_hp = int(data.get("max_shrine_hp", 20))
	summon_level = clampi(int(data.get("summon_level", 1)), 1, GameDatabase.MAX_SUMMON_LEVEL)
	rerolls_remaining = maxi(0, int(data.get("rerolls_remaining", 1)))
	battle_speed = float(data.get("battle_speed", 1.0))
	next_instance_id = maxi(1, int(data.get("next_instance_id", 1)))
	if data.has("rng_state"):
		draw_engine.rng.state = int(str(data["rng_state"]))

	stone_lanterns.clear()
	for ld in data.get("stone_lanterns", []):
		var c := Vector2i(int(ld["x"]), int(ld["y"]))
		if map_data.is_in_bounds(c):
			_add_stone_lantern(c)

	towers.clear()
	for td in data.get("towers", []):
		var t := TowerInstance.from_dict(td)
		t.is_candidate = false
		towers.append(t)
		pathfinder.set_cell_type(t.cell, Enums.CellType.TOWER)
		next_instance_id = maxi(next_instance_id, t.instance_id + 1)

	phase = Enums.RunPhase.BUILD
	ensure_path_or_break_blockers()
	emit_signal("log_message", "已讀取續玩存檔：第 %d 波" % wave_number)
	emit_signal("state_changed")
	return true
