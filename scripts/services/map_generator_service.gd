class_name MapGeneratorService
extends RefCounted

# Procedural Sumi-e Maze Map Generator backed by BalanceConfig parameters.

var balance: BalanceConfig

func _init(p_balance: BalanceConfig = null) -> void:
	balance = p_balance if p_balance != null else BalanceConfig.load_from_json()

func generate_random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(100000, 999999)

func generate(p_seed: int = 0) -> MapData:
	var actual_seed: int = p_seed if p_seed > 0 else generate_random_seed()
	var rng := RandomNumberGenerator.new()
	rng.seed = actual_seed

	for _attempt in range(balance.max_generation_attempts):
		var candidate := _try_build_candidate(rng, actual_seed)
		if candidate != null and validate_map(candidate):
			return candidate

	var seed_txt := "%06d" % actual_seed
	var mult_txt := "%.2f" % balance.random_magatama_multiplier
	var rand_name := "隨機結界 #%s" % seed_txt
	var rand_desc := "隨機生成之結界佈局（種子碼 #%s，勾玉倍率 ×%s）。" % [seed_txt, mult_txt]
	if App != null and App.l10n != null:
		rand_name = App.l10n.t("map.random_name", {"seed": seed_txt})
		rand_desc = App.l10n.t("map.random_fallback_desc", {"seed": seed_txt, "mult": mult_txt})
	return MapData.create(
		"random_%06d" % actual_seed,
		rand_name,
		balance.map_grid_size,
		Vector2i(0, 5),
		Vector2i(18, 5),
		[Vector2i(5, 2), Vector2i(9, 8), Vector2i(13, 2)],
		[Vector2i(3, 5), Vector2i(7, 5), Vector2i(11, 5), Vector2i(15, 5)],
		rand_desc,
		2,
		true,
		actual_seed,
		balance.random_magatama_multiplier
	)

func _try_build_candidate(rng: RandomNumberGenerator, actual_seed: int) -> MapData:
	var grid_size := balance.map_grid_size
	var min_wp_dist: int = balance.min_waypoint_manhattan
	var min_obs_dist: int = balance.min_obstacle_waypoint_dist

	var spawn := Vector2i(0, rng.randi_range(1, grid_size.y - 2))
	var goal := Vector2i(grid_size.x - 1, rng.randi_range(1, grid_size.y - 2))

	var cp_count: int = 3 if rng.randf() < 0.65 else 4
	var x_bands: Array = (
		[Vector2i(3, 6), Vector2i(8, 10), Vector2i(12, 15)]
		if cp_count == 3
		else [Vector2i(3, 5), Vector2i(7, 9), Vector2i(11, 13), Vector2i(14, 16)]
	)

	var checkpoints: Array[Vector2i] = []
	var all_waypoints: Array[Vector2i] = [spawn, goal]
	var start_top: bool = rng.randf() < 0.5

	for idx in range(cp_count):
		var band: Vector2i = x_bands[idx]
		var prefer_top: bool = ((idx % 2 == 0) == start_top)
		var placed := false

		for _try_cp in range(24):
			var cx: int = rng.randi_range(band.x, band.y)
			var cy: int
			if prefer_top:
				cy = rng.randi_range(1, 3)
			else:
				cy = rng.randi_range(grid_size.y - 4, grid_size.y - 2)
			var pt := Vector2i(cx, cy)
			if _respects_waypoint_spacing(pt, all_waypoints, min_wp_dist):
				checkpoints.append(pt)
				all_waypoints.append(pt)
				placed = true
				break

		if not placed:
			for _try_any in range(24):
				var cx2: int = rng.randi_range(band.x, band.y)
				var cy2: int = rng.randi_range(1, grid_size.y - 2)
				var pt2 := Vector2i(cx2, cy2)
				if _respects_waypoint_spacing(pt2, all_waypoints, min_wp_dist):
					checkpoints.append(pt2)
					all_waypoints.append(pt2)
					placed = true
					break

		if not placed:
			return null

	var obs_target: int = rng.randi_range(3, 6)
	var obstacles: Array[Vector2i] = []
	for _try_obs in range(obs_target * 14):
		if obstacles.size() >= obs_target:
			break
		var ox: int = rng.randi_range(2, grid_size.x - 3)
		var oy: int = rng.randi_range(1, grid_size.y - 2)
		var cell := Vector2i(ox, oy)
		if obstacles.has(cell):
			continue
		if not _respects_waypoint_spacing(cell, all_waypoints, min_obs_dist):
			continue
		obstacles.append(cell)

	var seed_txt := "%06d" % actual_seed
	var mult_txt := "%.2f" % balance.random_magatama_multiplier
	var rand_name := "隨機結界 #%s" % seed_txt
	var rand_desc := "隨機生成之結界佈局（%d 鳥居・%d 巨石｜種子碼 #%s｜勾玉 ×%s）。" % [
		checkpoints.size(),
		obstacles.size(),
		seed_txt,
		mult_txt,
	]
	if App != null and App.l10n != null:
		rand_name = App.l10n.t("map.random_name", {"seed": seed_txt})
		rand_desc = App.l10n.t("map.random_desc", {
			"cp": checkpoints.size(),
			"obs": obstacles.size(),
			"seed": seed_txt,
			"mult": mult_txt,
		})
	return MapData.create(
		"random_%06d" % actual_seed,
		rand_name,
		grid_size,
		spawn,
		goal,
		checkpoints,
		obstacles,
		rand_desc,
		2 if cp_count == 3 else 3,
		true,
		actual_seed,
		balance.random_magatama_multiplier
	)

func validate_map(m: MapData) -> bool:
	if m == null:
		return false
	var wps := m.get_ordered_waypoints()
	if wps.size() < 4:
		return false

	for i in range(wps.size()):
		if not m.is_in_bounds(wps[i]):
			return false
		for j in range(i + 1, wps.size()):
			if _manhattan(wps[i], wps[j]) < balance.min_waypoint_manhattan:
				return false

	for obs in m.natural_obstacles:
		if not m.is_in_bounds(obs):
			return false
		for wp in wps:
			if _manhattan(obs, wp) < balance.min_obstacle_waypoint_dist:
				return false

	var pf := GridPathfinder.new()
	pf.setup(m)
	if not pf.is_path_valid():
		return false
	var full_path := pf.compute_full_path()
	if full_path.size() < balance.min_baseline_path_len:
		return false

	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for wp in wps:
		var open_neighbors: int = 0
		for d in dirs:
			var n := wp + d
			if m.is_in_bounds(n) and pf.get_cell_type(n) != Enums.CellType.BLOCKED_FIXED:
				open_neighbors += 1
		if open_neighbors < 2:
			return false

	return true

static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func _respects_waypoint_spacing(pt: Vector2i, existing: Array[Vector2i], min_dist: int) -> bool:
	for other in existing:
		if _manhattan(pt, other) < min_dist:
			return false
	return true
