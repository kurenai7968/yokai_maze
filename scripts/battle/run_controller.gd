class_name RunController
extends RefCounted

signal state_changed
signal log_message(msg: String)
signal attack_vfx(from_cell: Vector2, to_pos: Vector2, color: Color)
signal combat_vfx(effect_kind: String, from_pos: Vector2, to_pos: Vector2, color: Color, damage: float)
signal cell_vfx(effect_kind: String, cell: Vector2i, color: Color, label: String)
signal tower_attacked(tower_id: int)
signal boss_incoming(wave_number: int, boss_name: String)
signal emergency_blocks_broken(cells: Array[Vector2i])
signal wave_cleared(wave_number: int)
signal run_finished(victory: bool, magatama_earned: int)

const DRAFT_COUNT_PER_ROUND: int = 4
const VALID_SPEEDS: Array[float] = [1.0, 2.0, 3.0]
const BUILD_COUNTDOWN_SECONDS: float = 20.0
const BUILD_GRACE_SECONDS: float = 8.0
const SKIP_SLOT_SPIRIT_BASE: int = 8

var map_data: MapData
var pathfinder: GridPathfinder = GridPathfinder.new()
var draw_engine: DrawEngine = DrawEngine.new()
var meta_profile: MetaProfile

var phase: int = Enums.RunPhase.BUILD
var run_mode: int = Enums.RunMode.STANDARD
var wave_number: int = 1
var endless_mode: bool = false
var victory_reward_claimed: bool = false

var spirit: int = 60
var shrine_hp: int = 20
var max_shrine_hp: int = 20
var summon_level: int = 1
var rerolls_remaining: int = 1
var round_spirit_rerolls_used: int = 0
var battle_speed: float = 1.0
var is_paused: bool = false
var auto_countdown_enabled: bool = true
var countdown_suspended: bool = false
var build_countdown: float = BUILD_COUNTDOWN_SECONDS

var towers: Array[TowerInstance] = []
var stone_lanterns: Array[Vector2i] = []
var _reclaimed_draws: Array[Dictionary] = []
var enemies: Array[EnemyInstance] = []

var active_wave: WaveData
var pending_spawn_count: int = 0
var spawn_timer: float = 0.0

var next_instance_id: int = 1
var next_enemy_id: int = 1
var last_magatama_earned: int = 0

func _play_sfx(sound_id: String, jitter: float = 0.0) -> void:
	if SoundManager != null:
		SoundManager.play(sound_id, jitter)

func start_new_run(
	p_map_data: MapData,
	p_meta_profile: MetaProfile,
	p_seed: int = 0,
	p_run_mode: int = Enums.RunMode.STANDARD
) -> void:
	map_data = p_map_data
	meta_profile = p_meta_profile
	pathfinder.setup(map_data)
	draw_engine = DrawEngine.new(p_seed)

	phase = Enums.RunPhase.BUILD
	run_mode = p_run_mode
	wave_number = 1
	endless_mode = (p_run_mode == Enums.RunMode.ENDLESS)
	victory_reward_claimed = false
	spirit = 60
	shrine_hp = 20
	max_shrine_hp = 20
	summon_level = 1
	rerolls_remaining = meta_profile.get_max_rerolls() if meta_profile != null else 1
	round_spirit_rerolls_used = 0
	battle_speed = 1.0
	is_paused = false
	countdown_suspended = false
	build_countdown = BUILD_COUNTDOWN_SECONDS

	towers.clear()
	stone_lanterns.clear()
	_reclaimed_draws.clear()
	enemies.clear()
	active_wave = null
	pending_spawn_count = 0
	spawn_timer = 0.0
	next_instance_id = 1
	next_enemy_id = 1
	last_magatama_earned = 0

	if SoundManager != null:
		SoundManager.set_combat_intensity(false)
	var mode_tag: String = Enums.run_mode_name(run_mode)
	var mult_txt: String = "｜勾玉×%.2f" % map_data.magatama_multiplier if map_data.magatama_multiplier > 1.0 else ""
	emit_signal("log_message", "新局開始：%s（%s%s｜改命 %d）" % [map_data.display_name, mode_tag, mult_txt, rerolls_remaining])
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

func get_mvp_towers(limit: int = 4) -> Array[TowerInstance]:
	var list := get_permanent_towers()
	list.sort_custom(func(a: TowerInstance, b: TowerInstance) -> bool:
		if a.total_damage_dealt != b.total_damage_dealt:
			return a.total_damage_dealt > b.total_damage_dealt
		return a.kills > b.kills
	)
	if list.size() > limit:
		list.resize(limit)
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

func set_tower_target_priority(instance_id: int, priority: int) -> bool:
	var t := get_tower_by_id(instance_id)
	if t == null:
		return false
	t.target_priority = clampi(priority, Enums.TargetPriority.FIRST, Enums.TargetPriority.AIR_FIRST)
	_play_sfx("tap")
	emit_signal("state_changed")
	return true

func cycle_tower_target_priority(instance_id: int) -> int:
	var t := get_tower_by_id(instance_id)
	if t == null:
		return -1
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	var next_p: int = (t.target_priority + 1) % 4
	# Skip AIR_FIRST for ground-only towers
	if s_data != null and s_data.target_mode == Enums.TargetMode.GROUND_ONLY and next_p == Enums.TargetPriority.AIR_FIRST:
		next_p = Enums.TargetPriority.FIRST
	t.target_priority = next_p
	_play_sfx("tap")
	emit_signal("state_changed")
	return t.target_priority

func set_battle_speed(speed: float) -> void:
	if VALID_SPEEDS.has(speed):
		battle_speed = speed
		_play_sfx("tap")
		emit_signal("state_changed")

func cycle_battle_speed() -> void:
	var idx: int = VALID_SPEEDS.find(battle_speed)
	idx = (idx + 1) % VALID_SPEEDS.size()
	set_battle_speed(VALID_SPEEDS[idx])

func set_paused(paused: bool) -> void:
	if is_paused == paused:
		return
	is_paused = paused
	emit_signal("state_changed")

func toggle_pause() -> bool:
	set_paused(not is_paused)
	_play_sfx("tap")
	return is_paused

func set_auto_countdown(enabled: bool) -> void:
	if auto_countdown_enabled == enabled:
		return
	auto_countdown_enabled = enabled
	if auto_countdown_enabled and build_countdown <= 0.0:
		build_countdown = BUILD_COUNTDOWN_SECONDS
	emit_signal("state_changed")

func toggle_auto_countdown() -> bool:
	set_auto_countdown(not auto_countdown_enabled)
	_play_sfx("tap")
	return auto_countdown_enabled

func get_skip_slot_spirit_reward() -> int:
	return SKIP_SLOT_SPIRIT_BASE + int(wave_number / 2)

func get_skip_build_compensation() -> int:
	if phase != Enums.RunPhase.BUILD:
		return 0
	var unused: int = maxi(0, DRAFT_COUNT_PER_ROUND - get_candidates().size())
	return unused * get_skip_slot_spirit_reward()

func step_build_countdown(delta: float) -> void:
	if not auto_countdown_enabled or is_paused or countdown_suspended or delta <= 0.0:
		return
	if phase != Enums.RunPhase.BUILD and phase != Enums.RunPhase.PICK:
		return
	build_countdown -= delta
	if build_countdown <= 0.0:
		build_countdown = 0.0
		start_wave_early(true)

func start_wave_early(from_countdown: bool = false) -> bool:
	if phase != Enums.RunPhase.BUILD and phase != Enums.RunPhase.PICK:
		return false
	var cands := get_candidates()
	var comp: int = 0
	var unused: int = 0
	if phase == Enums.RunPhase.BUILD:
		unused = maxi(0, DRAFT_COUNT_PER_ROUND - cands.size())
		comp = unused * get_skip_slot_spirit_reward()
		if comp > 0:
			spirit += comp

	var tag: String = "【倒數出怪】" if from_countdown else "【提前開戰】"
	if comp > 0:
		emit_signal("log_message", "%s跳過 %d 次佈陣，化靈獲得 %d 靈力！" % [tag, unused, comp])

	if cands.is_empty():
		_start_combat_wave()
		return true

	_auto_resolve_candidates_and_start_combat(cands)
	return true

func _auto_resolve_candidates_and_start_combat(cands: Array[TowerInstance]) -> void:
	var merges := SynthesisEngine.get_same_round_merge_options(cands)
	if not merges.is_empty():
		merges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["to_tier"]) != int(b["to_tier"]):
				return int(a["to_tier"]) > int(b["to_tier"])
			return int(a["upgrade_steps"]) > int(b["upgrade_steps"])
		)
		var best_m: Dictionary = merges[0]
		var target := get_tower_by_id(int(best_m["matching_ids"][0]))
		if target != null:
			var new_tier: int = int(best_m["to_tier"])
			_play_sfx("merge")
			emit_signal("cell_vfx", "merge", target.cell, Enums.tier_color(new_tier), Enums.tier_name(new_tier))
			_finalize_pick_and_start_combat(target, new_tier)
			return

	var best_cand: TowerInstance = cands[0]
	var best_score: float = -INF
	for cand in cands:
		var score: float = float(cand.tier) * 1000.0 + get_tower_effective_dps(cand)
		if score > best_score:
			best_score = score
			best_cand = cand
	_play_sfx("keep")
	emit_signal("cell_vfx", "keep", best_cand.cell, Enums.tier_color(best_cand.tier), "")
	_finalize_pick_and_start_combat(best_cand, best_cand.tier)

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
		_play_sfx("invalid")
		emit_signal("log_message", "無法落子於 %s：該格不可放置或會封死路徑" % str(cell))
		return null

	var rolled: Dictionary
	if not _reclaimed_draws.is_empty():
		rolled = _reclaimed_draws.pop_back()
	else:
		rolled = draw_engine.roll_one(
			wave_number,
			GameDatabase.base_shikigami_ids,
			meta_profile
		)
	var sid: String = str(rolled["shikigami_id"])
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
	var default_priority: int = (
		Enums.TargetPriority.AIR_FIRST
		if (s_data != null and s_data.target_mode == Enums.TargetMode.AIR_PRIORITY)
		else Enums.TargetPriority.FIRST
	)

	var inst := TowerInstance.create(
		next_instance_id,
		sid,
		int(rolled["tier"]),
		cell,
		true,
		default_priority
	)
	next_instance_id += 1
	towers.append(inst)
	pathfinder.set_cell_type(cell, Enums.CellType.DRAFT_CANDIDATE)

	var s_name: String = s_data.display_name if s_data != null else inst.shikigami_id
	var ink_col: Color = s_data.ink_color if s_data != null else Color("#3A3A3A")
	_play_sfx("place", 0.04)
	emit_signal("cell_vfx", "place", cell, ink_col, s_data.kanji_seal if s_data != null else "")
	emit_signal("log_message", "召喚候選：%s（%s）於 %s" % [s_name, Enums.tier_name(inst.tier), str(cell)])

	if get_candidates().size() >= DRAFT_COUNT_PER_ROUND:
		phase = Enums.RunPhase.PICK
		build_countdown = maxf(build_countdown, BUILD_GRACE_SECONDS)
		emit_signal("log_message", "已放置 4 隻式神，請選擇保留 1 隻、同回合直合或改命重抽")
	else:
		build_countdown = maxf(build_countdown, BUILD_GRACE_SECONDS)

	emit_signal("state_changed")
	return inst

func can_cancel_candidate(instance_id: int) -> bool:
	if phase != Enums.RunPhase.BUILD and phase != Enums.RunPhase.PICK:
		return false
	var t := get_tower_by_id(instance_id)
	return t != null and t.is_candidate

func cancel_candidate(instance_id: int) -> bool:
	if not can_cancel_candidate(instance_id):
		return false
	var t := get_tower_by_id(instance_id)
	if t == null:
		return false
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	var s_name: String = s_data.display_name if s_data != null else t.shikigami_id
	var cell := t.cell

	towers.erase(t)
	pathfinder.set_cell_type(cell, Enums.CellType.EMPTY)
	_reclaimed_draws.append({
		"shikigami_id": t.shikigami_id,
		"tier": t.tier,
	})
	if phase == Enums.RunPhase.PICK:
		phase = Enums.RunPhase.BUILD
	build_countdown = maxf(build_countdown, BUILD_GRACE_SECONDS)
	_play_sfx("tap")
	emit_signal("cell_vfx", "remove", cell, Color("#6E655A"), "")
	emit_signal("log_message", "已取消落子：%s（%s），可重新選擇位置" % [s_name, Enums.tier_name(t.tier)])
	emit_signal("state_changed")
	return true

func cancel_last_candidate() -> bool:
	var cands := get_candidates()
	if cands.is_empty():
		return false
	return cancel_candidate(cands[cands.size() - 1].instance_id)

func get_next_reroll_spirit_cost() -> int:
	if rerolls_remaining > 0:
		return 0
	return GameDatabase.get_spirit_reroll_cost(round_spirit_rerolls_used)

func can_reroll_candidates() -> bool:
	if phase != Enums.RunPhase.PICK or get_candidates().is_empty():
		return false
	if rerolls_remaining > 0:
		return true
	return spirit >= get_next_reroll_spirit_cost()

# Reroll all 4 placed candidates in-place during PICK phase.
# Uses free 改命 charges first; once depleted, allows escalating Spirit rerolls.
func reroll_candidates() -> bool:
	if phase != Enums.RunPhase.PICK:
		return false
	var cands := get_candidates()
	if cands.is_empty():
		return false

	var used_spirit_cost: int = 0
	if rerolls_remaining > 0:
		rerolls_remaining -= 1
	else:
		used_spirit_cost = get_next_reroll_spirit_cost()
		if spirit < used_spirit_cost:
			_play_sfx("invalid")
			emit_signal("log_message", "靈力不足，無法重抽（需 %d 靈力）" % used_spirit_cost)
			return false
		spirit -= used_spirit_cost
		round_spirit_rerolls_used += 1

	for c in cands:
		var rolled: Dictionary = draw_engine.roll_one(
			wave_number,
			GameDatabase.base_shikigami_ids,
			meta_profile
		)
		c.shikigami_id = str(rolled["shikigami_id"])
		c.tier = int(rolled["tier"])
		var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(c.shikigami_id)
		c.target_priority = (
			Enums.TargetPriority.AIR_FIRST
			if (s_data != null and s_data.target_mode == Enums.TargetMode.AIR_PRIORITY)
			else Enums.TargetPriority.FIRST
		)
		emit_signal("cell_vfx", "place", c.cell, Color("#C6932B"), "")

	_play_sfx("reroll")
	build_countdown = maxf(build_countdown, BUILD_GRACE_SECONDS)
	if used_spirit_cost > 0:
		emit_signal("log_message", "【靈力重抽】消耗 %d 靈力重新召喚 4 隻式神！" % used_spirit_cost)
	else:
		emit_signal("log_message", "【改命重抽】已重新召喚 4 隻式神（剩餘 %d 次）" % rerolls_remaining)
	emit_signal("state_changed")
	return true

func keep_candidate(instance_id: int) -> bool:
	if phase != Enums.RunPhase.PICK:
		return false
	var chosen := get_tower_by_id(instance_id)
	if chosen == null or not chosen.is_candidate:
		return false

	_play_sfx("keep")
	emit_signal("cell_vfx", "keep", chosen.cell, Enums.tier_color(chosen.tier), "")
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
	_play_sfx("merge")
	emit_signal("cell_vfx", "merge", chosen.cell, Enums.tier_color(new_tier), Enums.tier_name(new_tier))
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

# Returns board tower instance_ids that currently satisfy ingredients of recipe_id (>= min tier)
func get_recipe_matching_tower_ids(recipe_id: String) -> Array[int]:
	var recipe: RecipeData = GameDatabase.recipes_by_id.get(recipe_id)
	if recipe == null:
		return []
	var res := SynthesisEngine.match_recipe_ingredients(get_permanent_towers(), recipe)
	var out: Array[int] = []
	for tid in res["matched_ids"]:
		out.append(int(tid))
	return out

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

	var total_infuse_bonus: int = int(match_entry.get("total_infuse_bonus", 0))

	# Upgrade primary tower into the Great Yokai / Deity + apply over-tier / inherited infuse bonus
	primary_tower.shikigami_id = recipe.result_tower_id
	primary_tower.tier = Enums.Tier.DIVINE
	primary_tower.infuse_level = total_infuse_bonus
	primary_tower.attack_cooldown = 0.0
	var res_data: ShikigamiData = GameDatabase.shikigami_by_id.get(recipe.result_tower_id)
	if res_data != null and res_data.target_mode == Enums.TargetMode.AIR_PRIORITY:
		primary_tower.target_priority = Enums.TargetPriority.AIR_FIRST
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

	_play_sfx("synthesize")
	var bonus_lbl: String = "%s +%d" % [recipe.display_name, total_infuse_bonus] if total_infuse_bonus > 0 else recipe.display_name
	emit_signal(
		"cell_vfx",
		"synthesize",
		primary_tower.cell,
		res_data.ink_color if res_data != null else Color("#C6932B"),
		bonus_lbl
	)
	if total_infuse_bonus > 0:
		emit_signal("log_message", "【結印成功】召喚「%s」（高階材料附注靈 +%d）！" % [recipe.display_name, total_infuse_bonus])
	else:
		emit_signal("log_message", "【結印成功】召喚大妖怪「%s」！" % recipe.display_name)
	emit_signal("state_changed")
	return true

# Infinite Global Barrier Array upgrade (+12% global damage per level; allowed in BUILD, PICK, COMBAT)
func upgrade_summon_array() -> bool:
	if phase == Enums.RunPhase.VICTORY or phase == Enums.RunPhase.DEFEAT:
		return false
	var cost: int = GameDatabase.get_summon_upgrade_cost(summon_level)
	if cost < 0 or spirit < cost:
		return false
	spirit -= cost
	summon_level += 1
	var bonus_pct: int = int(roundf((GameDatabase.get_barrier_damage_multiplier(summon_level) - 1.0) * 100.0))
	_play_sfx("upgrade")
	emit_signal("log_message", "【全場升陣】結界陣升至 Lv.%d（全場傷害 +%d%%）！" % [summon_level, bonus_pct])
	emit_signal("state_changed")
	return true

# Single-Tower Infuse (單塔灌靈, +18% tower damage per level; allowed in BUILD, PICK, COMBAT)
func can_infuse_tower(instance_id: int) -> bool:
	if phase == Enums.RunPhase.VICTORY or phase == Enums.RunPhase.DEFEAT:
		return false
	var t := get_tower_by_id(instance_id)
	if t == null or t.is_candidate:
		return false
	var cost: int = GameDatabase.get_tower_infuse_cost(t.infuse_level)
	return spirit >= cost

func infuse_tower(instance_id: int) -> bool:
	if not can_infuse_tower(instance_id):
		return false
	var t := get_tower_by_id(instance_id)
	var cost: int = GameDatabase.get_tower_infuse_cost(t.infuse_level)
	spirit -= cost
	t.infuse_level += 1
	var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	var t_name: String = sd.display_name if sd != null else t.shikigami_id
	_play_sfx("upgrade")
	emit_signal("cell_vfx", "keep", t.cell, Color("#C6932B"), "+%d" % t.infuse_level)
	emit_signal("log_message", "【單塔注靈】%s 注靈至 +%d（消耗 %d 靈力）" % [t_name, t.infuse_level, cost])
	emit_signal("state_changed")
	return true

func get_tower_effective_damage(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	var meta_lv: int = GameDatabase.get_effective_meta_level(tower.shikigami_id, meta_profile)
	var base_dmg: float = sd.get_damage_for_tier(tower.tier, meta_lv)
	return base_dmg * GameDatabase.get_infuse_damage_multiplier(tower.infuse_level) * GameDatabase.get_barrier_damage_multiplier(summon_level)

func get_tower_effective_dps(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	return get_tower_effective_damage(tower) * sd.attack_speed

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
			_play_sfx("invalid")
			emit_signal("log_message", "戰鬥中迷宮已鎖定，無法拆除石燈")
		return false
	spirit -= GameDatabase.LANTERN_REMOVE_COST
	stone_lanterns.erase(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.EMPTY)
	_play_sfx("remove")
	emit_signal("cell_vfx", "remove", cell, Color("#6E655A"), "")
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
	_reclaimed_draws.clear()
	ensure_path_or_break_blockers()
	phase = Enums.RunPhase.COMBAT
	active_wave = GameDatabase.get_wave(wave_number)
	pending_spawn_count = active_wave.count
	spawn_timer = 0.0
	enemies.clear()
	if SoundManager != null:
		SoundManager.set_combat_intensity(true)
	if active_wave.is_boss:
		_play_sfx("boss_incoming")
		emit_signal("boss_incoming", wave_number, active_wave.enemy_name)
	else:
		_play_sfx("wave_start")
	emit_signal("log_message", "第 %d 波「%s」開始！" % [wave_number, active_wave.enemy_name])
	emit_signal("state_changed")

func step_combat(delta: float) -> void:
	if phase != Enums.RunPhase.COMBAT or active_wave == null or is_paused:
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

	# 2. Move enemies, process burn DoT attribution & check leaks
	for e in enemies:
		if not e.alive:
			continue
		var step_res := e.step(dt)
		var b_dmg: float = float(step_res["burn_damage"])
		if b_dmg > 0.0:
			var src := get_tower_by_id(int(step_res["burn_source_id"]))
			if src != null:
				src.total_damage_dealt += b_dmg
				if bool(step_res["burn_killed"]):
					src.kills += 1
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
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(tower.shikigami_id)
	if s_data == null:
		return false

	var origin := Vector2(tower.cell)
	var best_target: EnemyInstance = null
	var best_score: float = -INF

	for e in enemies:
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

	var dmg: float = get_tower_effective_damage(tower)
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

	emit_signal("tower_attacked", tower.instance_id)
	emit_signal("attack_vfx", origin, best_target.position, s_data.ink_color)
	emit_signal("combat_vfx", s_data.special_effect_id, origin, best_target.position, s_data.ink_color, primary_dealt)
	return true

func _apply_chain_hits(tower: TowerInstance, primary: EnemyInstance, chain_dmg: float, bounces: int, color: Color) -> void:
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
		var dealt := _deal_and_record(tower, next_e, chain_dmg)
		emit_signal("attack_vfx", cur_pos, next_e.position, color)
		emit_signal("combat_vfx", "chain", cur_pos, next_e.position, color, dealt)
		hit_ids.append(next_e.enemy_id)
		cur_pos = next_e.position

func _get_progress_record_key() -> String:
	if run_mode == Enums.RunMode.ENDLESS:
		return "endless"
	if map_data != null and map_data.is_random:
		return "random"
	return map_data.id if map_data != null else "shrine_courtyard"

func _get_magatama_multiplier() -> float:
	if map_data != null:
		return maxf(1.0, map_data.magatama_multiplier)
	return 1.0

func _handle_wave_cleared() -> void:
	var cleared_wave: int = wave_number
	spirit += active_wave.clear_bonus_spirit
	emit_signal("log_message", "第 %d 波清場！獲得 %d 靈力" % [cleared_wave, active_wave.clear_bonus_spirit])

	if SoundManager != null:
		SoundManager.set_combat_intensity(false)
	if meta_profile != null and map_data != null:
		meta_profile.record_map_progress(_get_progress_record_key(), cleared_wave, cleared_wave >= GameDatabase.STANDARD_MAX_WAVE)

	if not endless_mode and cleared_wave >= GameDatabase.STANDARD_MAX_WAVE:
		phase = Enums.RunPhase.VICTORY
		var earned: int = 0
		if not victory_reward_claimed:
			earned = MetaProfile.calculate_run_reward(cleared_wave, true, _get_magatama_multiplier())
			victory_reward_claimed = true
			if meta_profile != null:
				meta_profile.magatama += earned
		last_magatama_earned = earned
		_play_sfx("victory")
		emit_signal("wave_cleared", cleared_wave)
		emit_signal("log_message", "【結界圓滿】通關 20 波！獲得 %d 勾玉，可選擇進入無盡模式！" % earned)
		emit_signal("run_finished", true, earned)
		emit_signal("state_changed")
		return

	wave_number += 1
	round_spirit_rerolls_used = 0
	build_countdown = BUILD_COUNTDOWN_SECONDS
	phase = Enums.RunPhase.BUILD
	var next_wave := get_upcoming_wave()
	if next_wave != null and next_wave.is_flying:
		_play_sfx("air_warning")
	emit_signal("wave_cleared", cleared_wave)
	emit_signal("state_changed")

func continue_endless() -> bool:
	if phase != Enums.RunPhase.VICTORY:
		return false
	endless_mode = true
	wave_number = GameDatabase.STANDARD_MAX_WAVE + 1
	round_spirit_rerolls_used = 0
	build_countdown = BUILD_COUNTDOWN_SECONDS
	phase = Enums.RunPhase.BUILD
	emit_signal("log_message", "進入無盡模式：第 %d 波！" % wave_number)
	emit_signal("state_changed")
	return true

func _handle_defeat() -> void:
	phase = Enums.RunPhase.DEFEAT
	if SoundManager != null:
		SoundManager.set_combat_intensity(false)
	enemies.clear()
	pending_spawn_count = 0
	var earned: int = 0
	var cleared_count: int = maxi(0, wave_number - 1)
	var mult: float = _get_magatama_multiplier()
	if meta_profile != null and map_data != null:
		meta_profile.record_map_progress(_get_progress_record_key(), cleared_count, victory_reward_claimed or cleared_count >= GameDatabase.STANDARD_MAX_WAVE)
	if not victory_reward_claimed:
		if endless_mode and cleared_count >= GameDatabase.STANDARD_MAX_WAVE:
			var std_part: int = MetaProfile.calculate_run_reward(GameDatabase.STANDARD_MAX_WAVE, true, mult)
			var endless_extra: int = int(roundf(float(cleared_count - GameDatabase.STANDARD_MAX_WAVE) * 12.0 * mult))
			earned = std_part + endless_extra
		else:
			earned = MetaProfile.calculate_run_reward(cleared_count, false, mult)
		if meta_profile != null:
			meta_profile.magatama += earned
	else:
		# Extra endless bonus after already claiming W20 victory reward
		var endless_waves: int = maxi(0, cleared_count - GameDatabase.STANDARD_MAX_WAVE)
		earned = int(roundf(float(endless_waves) * 12.0 * mult))
		if meta_profile != null:
			meta_profile.magatama += earned
	last_magatama_earned = earned
	_play_sfx("defeat")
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
	round_spirit_rerolls_used = 0
	build_countdown = BUILD_COUNTDOWN_SECONDS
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
	var snap: Dictionary = {
		"version": 3,
		"map_id": map_data.id,
		"map_name": map_data.display_name,
		"run_mode": run_mode,
		"wave_number": wave_number,
		"endless_mode": endless_mode,
		"victory_reward_claimed": victory_reward_claimed,
		"spirit": spirit,
		"shrine_hp": shrine_hp,
		"max_shrine_hp": max_shrine_hp,
		"summon_level": summon_level,
		"rerolls_remaining": rerolls_remaining,
		"battle_speed": battle_speed,
		"auto_countdown_enabled": auto_countdown_enabled,
		"next_instance_id": next_instance_id,
		"rng_state": str(draw_engine.rng.state),
		"stone_lanterns": lantern_arr,
		"towers": tower_arr,
	}
	if map_data.is_random:
		snap["map_data"] = map_data.to_dict()
	return snap

func load_from_snapshot(data: Dictionary, p_meta_profile: MetaProfile) -> bool:
	if data.is_empty() or not data.has("map_id"):
		return false
	var m: MapData
	if data.has("map_data") and typeof(data["map_data"]) == TYPE_DICTIONARY:
		m = MapData.from_dict(data["map_data"])
	else:
		m = GameDatabase.get_map(str(data["map_id"]))
	var restored_mode: int = int(data.get("run_mode", Enums.RunMode.STANDARD))
	start_new_run(m, p_meta_profile, 0, restored_mode)

	wave_number = maxi(1, int(data.get("wave_number", 1)))
	endless_mode = bool(data.get("endless_mode", false))
	victory_reward_claimed = bool(data.get("victory_reward_claimed", false))
	spirit = int(data.get("spirit", 60))
	shrine_hp = int(data.get("shrine_hp", 20))
	max_shrine_hp = int(data.get("max_shrine_hp", 20))
	summon_level = maxi(1, int(data.get("summon_level", 1)))
	rerolls_remaining = maxi(0, int(data.get("rerolls_remaining", 1)))
	round_spirit_rerolls_used = 0
	battle_speed = float(data.get("battle_speed", 1.0))
	auto_countdown_enabled = bool(data.get("auto_countdown_enabled", true))
	build_countdown = BUILD_COUNTDOWN_SECONDS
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
