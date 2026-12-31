class_name BalanceSimulator
extends RefCounted

# Headless automated 1-20 wave playtest simulator for difficulty curve tuning.
# Simulates a competent player who lengthens the maze, prioritizes merges/recipes,
# and upgrades the summon array as Spirit accumulates.

static func simulate_run(map_id: String, profile: MetaProfile, run_seed: int, max_waves: int = 20) -> Dictionary:
	var rc := RunController.new()
	var m := GameDatabase.get_map(map_id)
	rc.start_new_run(m, profile, run_seed)
	rc.battle_speed = 1.0

	var wave_logs: Array[Dictionary] = []
	var max_steps_per_wave: int = 4000  # 200 seconds at dt=0.05

	while rc.phase != Enums.RunPhase.VICTORY and rc.phase != Enums.RunPhase.DEFEAT and rc.wave_number <= max_waves:
		var w_num: int = rc.wave_number
		var hp_before: int = rc.shrine_hp

		# Upgrade global barrier array or infuse top DPS tower as Spirit accumulates
		var up_cost := GameDatabase.get_summon_upgrade_cost(rc.summon_level)
		if up_cost >= 0 and rc.spirit >= up_cost and rc.summon_level < 10:
			rc.upgrade_summon_array()
		var mvps := rc.get_mvp_towers(1)
		if not mvps.is_empty() and rc.can_infuse_tower(mvps[0].instance_id):
			rc.infuse_tower(mvps[0].instance_id)

		# 1. BUILD: place 4 candidates choosing cells that maximize path length + central coverage
		var placed_ok: int = 0
		for _p in range(RunController.DRAFT_COUNT_PER_ROUND):
			if rc.phase != Enums.RunPhase.BUILD:
				break
			var best_cell := _choose_best_build_cell(rc)
			if best_cell.x < 0:
				break
			if rc.place_candidate(best_cell) != null:
				placed_ok += 1

		if rc.phase != Enums.RunPhase.PICK:
			break

		# 2. PICK: prioritize same-round merges (+2 then +1), then recipe completion, then highest DPS
		_execute_best_pick(rc)

		# 3. Craft any available Great Yokai recipes immediately
		_craft_all_possible(rc)

		# 4. Step COMBAT to completion
		var steps: int = 0
		while rc.phase == Enums.RunPhase.COMBAT and steps < max_steps_per_wave:
			rc.step_combat(0.05)
			steps += 1
			if steps % 40 == 0:
				_craft_all_possible(rc)

		var hp_lost: int = hp_before - rc.shrine_hp
		var wave_info := GameDatabase.get_wave(w_num)
		wave_logs.append({
			"wave": w_num,
			"is_flying": wave_info.is_flying,
			"is_boss": wave_info.is_boss,
			"hp_lost": hp_lost,
			"shrine_hp": rc.shrine_hp,
			"path_len": rc.pathfinder.compute_full_path().size(),
			"towers": rc.get_permanent_towers().size(),
			"summon_lv": rc.summon_level,
		})

		if rc.phase == Enums.RunPhase.VICTORY or rc.phase == Enums.RunPhase.DEFEAT:
			break

	return {
		"map_id": map_id,
		"seed": run_seed,
		"victory": rc.phase == Enums.RunPhase.VICTORY,
		"reached_wave": rc.wave_number,
		"shrine_hp": rc.shrine_hp,
		"final_path_len": rc.pathfinder.compute_full_path().size(),
		"special_towers": _count_special_towers(rc),
		"summon_level": rc.summon_level,
		"wave_logs": wave_logs,
	}

static func _choose_best_build_cell(rc: RunController) -> Vector2i:
	var cur_path := rc.pathfinder.compute_full_path()
	var tried: Dictionary = {}
	var best_cell := Vector2i(-1, -1)
	var best_score: float = -INF

	# Prioritize cells directly on or adjacent to the current path for fast maze lengthening
	var candidates_to_check: Array[Vector2i] = []
	var offsets: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for pt in cur_path:
		var base := Vector2i(int(pt.x), int(pt.y))
		for offset in offsets:
			var c: Vector2i = base + offset
			if not tried.has(c) and rc.map_data.is_in_bounds(c):
				tried[c] = true
				if rc.pathfinder.get_cell_type(c) == Enums.CellType.EMPTY:
					candidates_to_check.append(c)

	# Fallback scan if path-adjacent empty cells are exhausted
	if candidates_to_check.is_empty():
		for x in range(rc.map_data.grid_size.x):
			for y in range(rc.map_data.grid_size.y):
				var c := Vector2i(x, y)
				if rc.pathfinder.get_cell_type(c) == Enums.CellType.EMPTY:
					candidates_to_check.append(c)

	var center := Vector2(rc.map_data.grid_size) * 0.5
	for c in candidates_to_check:
		var prev := rc.preview_place_candidate(c)
		if not bool(prev.get("valid", false)):
			continue
		var delta_steps: float = float(prev.get("delta_steps", 0))
		var dist_center: float = Vector2(c).distance_to(center)
		var score: float = delta_steps * 12.0 - dist_center * 0.45
		if score > best_score:
			best_score = score
			best_cell = c

	return best_cell

static func _execute_best_pick(rc: RunController) -> void:
	var cands := rc.get_candidates()
	if cands.is_empty():
		return

	# Priority 1: Same-round merge (+2 preferred over +1, higher resulting tier first)
	var merges := SynthesisEngine.get_same_round_merge_options(cands)
	if not merges.is_empty():
		merges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["to_tier"]) != int(b["to_tier"]):
				return int(a["to_tier"]) > int(b["to_tier"])
			return int(a["upgrade_steps"]) > int(b["upgrade_steps"])
		)
		var best_m: Dictionary = merges[0]
		if rc.same_round_merge(int(best_m["matching_ids"][0]), int(best_m["upgrade_steps"])):
			return

	# Priority 2: Candidate that immediately completes an unlocked Great Yokai recipe
	for cand in cands:
		var eval := rc.evaluate_current_recipes(cand)
		if not eval["craftable"].is_empty():
			if rc.keep_candidate(cand.instance_id):
				return

	# Priority 3: Highest effective DPS + utility bonus (anti-air/slow/shred)
	var best_cand: TowerInstance = cands[0]
	var best_val: float = -INF
	var center := Vector2(rc.map_data.grid_size) * 0.5
	for cand in cands:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[cand.shikigami_id]
		var meta_lv := rc.meta_profile.get_tower_upgrade_level(cand.shikigami_id) if rc.meta_profile != null else 0
		var val: float = sd.get_dps_for_tier(cand.tier, meta_lv)
		if sd.special_effect_id == "slow" or sd.special_effect_id == "shred":
			val *= 1.15
		if sd.target_mode == Enums.TargetMode.AIR_PRIORITY and rc.wave_number >= 5:
			val *= 1.25
		# Slight bonus for completing missing_one recipes
		var eval := rc.evaluate_current_recipes(cand)
		if not eval["missing_one"].is_empty():
			val += 14.0
		val -= Vector2(cand.cell).distance_to(center) * 0.6
		if val > best_val:
			best_val = val
			best_cand = cand

	rc.keep_candidate(best_cand.instance_id)

static func _craft_all_possible(rc: RunController) -> void:
	for _guard in range(6):
		var eval := rc.evaluate_current_recipes()
		if eval["craftable"].is_empty():
			return
		var recipe: RecipeData = eval["craftable"][0]["recipe"]
		if not rc.synthesize_recipe(recipe.id):
			return

static func _count_special_towers(rc: RunController) -> int:
	var n: int = 0
	for t in rc.get_permanent_towers():
		var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
		if sd != null and sd.is_special:
			n += 1
	return n
