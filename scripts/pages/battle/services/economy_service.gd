class_name EconomyService
extends RefCounted

var state: RunState
var events: BattleEvents
var pathfinder: GridPathfinder
var synthesis: SynthesisService
var data_repo: GameDataRepository
var balance: BalanceConfig

func _init(
	p_state: RunState,
	p_events: BattleEvents,
	p_pathfinder: GridPathfinder,
	p_synthesis: SynthesisService,
	p_data_repo: GameDataRepository,
	p_balance: BalanceConfig
) -> void:
	state = p_state
	events = p_events
	pathfinder = p_pathfinder
	synthesis = p_synthesis
	data_repo = p_data_repo
	balance = p_balance

func evaluate_current_recipes(extra_candidate: TowerInstance = null) -> Dictionary:
	var unlocked: Array[String] = (
		state.meta_profile.unlocked_recipes
		if state.meta_profile != null
		else data_repo.get_default_unlocked_recipe_ids()
	)
	return SynthesisService.evaluate_recipes(
		state.towers,
		data_repo.recipes_ordered,
		unlocked,
		extra_candidate
	)

func get_recipe_matching_tower_ids(recipe_id: String) -> Array[int]:
	var recipe: RecipeData = data_repo.recipes_by_id.get(recipe_id)
	if recipe == null:
		return []
	var res := SynthesisService.match_recipe_ingredients(state.get_permanent_towers(), recipe)
	var out: Array[int] = []
	for tid in res["matched_ids"]:
		out.append(int(tid))
	return out

func synthesize_recipe(recipe_id: String, preferred_primary_id: int = -1) -> bool:
	if state.phase == Enums.RunPhase.VICTORY or state.phase == Enums.RunPhase.DEFEAT:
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
	else:
		primary_id = _choose_best_primary_tower_id(matched_ids, recipe.result_tower_id)

	var primary_tower := state.get_tower_by_id(primary_id)
	if primary_tower == null:
		return false

	var total_infuse_bonus: int = int(match_entry.get("total_infuse_bonus", 0))

	# Upgrade primary tower into the Great Yokai / Deity + apply over-tier / inherited infuse bonus
	primary_tower.shikigami_id = recipe.result_tower_id
	primary_tower.tier = Enums.Tier.DIVINE
	primary_tower.infuse_level = total_infuse_bonus
	primary_tower.attack_cooldown = 0.0
	var res_data: ShikigamiData = data_repo.shikigami_by_id.get(recipe.result_tower_id)
	if res_data != null and res_data.target_mode == Enums.TargetMode.AIR_PRIORITY:
		primary_tower.target_priority = Enums.TargetPriority.AIR_FIRST
	pathfinder.set_cell_type(primary_tower.cell, Enums.CellType.TOWER)

	# Remaining consumed ingredients become Stone Lanterns so maze topology stays intact
	for tid in matched_ids:
		if int(tid) == primary_id:
			continue
		var consumed := state.get_tower_by_id(int(tid))
		if consumed != null:
			var c_cell := consumed.cell
			state.towers.erase(consumed)
			_add_stone_lantern(c_cell)

	events.emit_sfx("synthesize")
	var bonus_lbl: String = "%s +%d" % [recipe.display_name, total_infuse_bonus] if total_infuse_bonus > 0 else recipe.display_name
	events.emit_signal(
		"cell_vfx",
		"synthesize",
		primary_tower.cell,
		res_data.ink_color if res_data != null else Color("#C6932B"),
		bonus_lbl
	)
	if total_infuse_bonus > 0:
		events.emit_signal("log_message", App.l10n.t("log.synth_bonus", {"name": recipe.display_name, "bonus": total_infuse_bonus}))
	else:
		events.emit_signal("log_message", App.l10n.t("log.synth", {"name": recipe.display_name}))
	events.emit_signal("state_changed")
	return true

func upgrade_summon_array() -> bool:
	if state.phase == Enums.RunPhase.VICTORY or state.phase == Enums.RunPhase.DEFEAT:
		return false
	var cost: int = balance.get_summon_upgrade_cost(state.summon_level)
	if cost < 0 or state.spirit < cost:
		return false
	state.spirit -= cost
	state.summon_level += 1
	var bonus_pct: int = int(roundf((balance.get_barrier_damage_multiplier(state.summon_level) - 1.0) * 100.0))
	events.emit_sfx("upgrade")
	events.emit_signal("log_message", App.l10n.t("log.upgrade_summon", {"lv": state.summon_level, "pct": bonus_pct}))
	events.emit_signal("state_changed")
	return true

func can_infuse_tower(instance_id: int) -> bool:
	if state.phase == Enums.RunPhase.VICTORY or state.phase == Enums.RunPhase.DEFEAT:
		return false
	var t := state.get_tower_by_id(instance_id)
	if t == null or t.is_candidate:
		return false
	var cost: int = balance.get_tower_infuse_cost(t.infuse_level)
	return state.spirit >= cost

func infuse_tower(instance_id: int) -> bool:
	if not can_infuse_tower(instance_id):
		return false
	var t := state.get_tower_by_id(instance_id)
	var cost: int = balance.get_tower_infuse_cost(t.infuse_level)
	state.spirit -= cost
	t.infuse_level += 1
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(t.shikigami_id)
	var t_name: String = sd.display_name if sd != null else t.shikigami_id
	events.emit_sfx("upgrade")
	events.emit_signal("cell_vfx", "keep", t.cell, Color("#C6932B"), "+%d" % t.infuse_level)
	events.emit_signal("log_message", App.l10n.t("log.infuse_tower", {
		"name": t_name,
		"lv": t.infuse_level,
		"cost": cost,
	}))
	events.emit_signal("state_changed")
	return true

func get_tower_effective_damage(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	var meta_lv: int = data_repo.get_effective_meta_level(tower.shikigami_id, state.meta_profile)
	var base_dmg: float = sd.get_damage_for_tier(tower.tier, meta_lv)
	return base_dmg * balance.get_infuse_damage_multiplier(tower.infuse_level) * balance.get_barrier_damage_multiplier(state.summon_level)

func get_tower_effective_dps(tower: TowerInstance) -> float:
	if tower == null:
		return 0.0
	var sd: ShikigamiData = data_repo.shikigami_by_id.get(tower.shikigami_id)
	if sd == null:
		return 0.0
	return get_tower_effective_damage(tower) * sd.attack_speed

func can_remove_stone_lantern(cell: Vector2i) -> bool:
	if state.phase == Enums.RunPhase.COMBAT or state.phase == Enums.RunPhase.VICTORY or state.phase == Enums.RunPhase.DEFEAT:
		return false
	if state.spirit < balance.lantern_remove_cost:
		return false
	return state.stone_lanterns.has(cell)

func remove_stone_lantern(cell: Vector2i) -> bool:
	if not can_remove_stone_lantern(cell):
		if state.phase == Enums.RunPhase.COMBAT:
			events.emit_sfx("invalid")
			events.emit_signal("log_message", App.l10n.t("log.lantern_locked"))
		return false
	state.spirit -= balance.lantern_remove_cost
	state.stone_lanterns.erase(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.EMPTY)
	events.emit_sfx("remove")
	events.emit_signal("cell_vfx", "remove", cell, Color("#6E655A"), "")
	events.emit_signal("log_message", App.l10n.t("log.lantern_removed", {
		"cell": str(cell),
		"cost": balance.lantern_remove_cost,
	}))
	events.emit_signal("state_changed")
	return true

func set_tower_target_priority(instance_id: int, priority: int) -> bool:
	var t := state.get_tower_by_id(instance_id)
	if t == null:
		return false
	t.target_priority = clampi(priority, Enums.TargetPriority.FIRST, Enums.TargetPriority.AIR_FIRST)
	events.emit_sfx("tap")
	events.emit_signal("state_changed")
	return true

func cycle_tower_target_priority(instance_id: int) -> int:
	var t := state.get_tower_by_id(instance_id)
	if t == null:
		return -1
	var s_data: ShikigamiData = data_repo.shikigami_by_id.get(t.shikigami_id)
	var next_p: int = (t.target_priority + 1) % 4
	# Skip AIR_FIRST for ground-only towers
	if s_data != null and s_data.target_mode == Enums.TargetMode.GROUND_ONLY and next_p == Enums.TargetPriority.AIR_FIRST:
		next_p = Enums.TargetPriority.FIRST
	t.target_priority = next_p
	events.emit_sfx("tap")
	events.emit_signal("state_changed")
	return t.target_priority

func _choose_best_primary_tower_id(matched_ids: Array, result_tower_id: String) -> int:
	if matched_ids.is_empty():
		return -1
	var best_id: int = int(matched_ids[0])
	if matched_ids.size() == 1 or pathfinder == null:
		return best_id
	var full_path := pathfinder.compute_full_path()
	if full_path.is_empty():
		return best_id
	var res_data: ShikigamiData = data_repo.shikigami_by_id.get(result_tower_id) if data_repo != null else null
	var atk_rng: float = res_data.attack_range if res_data != null else 4.0
	var rng_sq: float = atk_rng * atk_rng
	var best_cov: int = -1
	for raw_tid in matched_ids:
		var tid: int = int(raw_tid)
		var tw := state.get_tower_by_id(tid)
		if tw == null:
			continue
		var t_pos := Vector2(tw.cell)
		var cov: int = 0
		for p in full_path:
			if t_pos.distance_squared_to(p) <= rng_sq:
				cov += 1
		if cov > best_cov:
			best_cov = cov
			best_id = tid
	return best_id

func _add_stone_lantern(cell: Vector2i) -> void:
	if not state.stone_lanterns.has(cell):
		state.stone_lanterns.append(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.STONE_LANTERN)
