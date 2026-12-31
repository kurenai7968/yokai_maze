class_name MapGenerator
extends RefCounted

# Procedural Sumi-e Maze Map Generator (19x11)
# Guarantees:
# 1. Minimum Manhattan distance between all waypoints (Spawn, Torii checkpoints, Goal)
# 2. Natural obstacles never block or pinch waypoints (Manhattan distance >= 2)
# 3. Full GridPathfinder validation (valid path, minimum baseline path length, >=2 walkable exits per waypoint)
# 4. Deterministic output for any 6-digit seed code + elevated Magatama reward multiplier

const GRID_SIZE: Vector2i = Vector2i(19, 11)
const MIN_WAYPOINT_MANHATTAN: int = 5
const MIN_OBSTACLE_WAYPOINT_DIST: int = 2
const MIN_BASELINE_PATH_LEN: int = 26
const RANDOM_MAGATAMA_MULTIPLIER: float = 1.25
const MAX_GENERATION_ATTEMPTS: int = 40

static func generate_random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(100000, 999999)

static func generate(p_seed: int = 0) -> MapData:
	var actual_seed: int = p_seed if p_seed > 0 else generate_random_seed()
	var rng := RandomNumberGenerator.new()
	rng.seed = actual_seed

	for _attempt in range(MAX_GENERATION_ATTEMPTS):
		var candidate := _try_build_candidate(rng, actual_seed)
		if candidate != null and validate_map(candidate):
			return candidate

	# Deterministic guaranteed-valid fallback (should practically never be reached)
	return MapData.create(
		"random_%06d" % actual_seed,
		"隨機結界 #%06d" % actual_seed,
		GRID_SIZE,
		Vector2i(0, 5),
		Vector2i(18, 5),
		[Vector2i(5, 2), Vector2i(9, 8), Vector2i(13, 2)],
		[Vector2i(3, 5), Vector2i(7, 5), Vector2i(11, 5), Vector2i(15, 5)],
		"隨機生成之結界佈局（種子碼 #%06d，勾玉倍率 ×1.25）。" % actual_seed,
		2,
		true,
		actual_seed,
		RANDOM_MAGATAMA_MULTIPLIER
	)

static func _try_build_candidate(rng: RandomNumberGenerator, actual_seed: int) -> MapData:
	var spawn := Vector2i(0, rng.randi_range(1, GRID_SIZE.y - 2))
	var goal := Vector2i(GRID_SIZE.x - 1, rng.randi_range(1, GRID_SIZE.y - 2))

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
				cy = rng.randi_range(GRID_SIZE.y - 4, GRID_SIZE.y - 2)
			var pt := Vector2i(cx, cy)
			if _respects_waypoint_spacing(pt, all_waypoints, MIN_WAYPOINT_MANHATTAN):
				checkpoints.append(pt)
				all_waypoints.append(pt)
				placed = true
				break

		# Fallback: allow any interior y in this column band if preferred half was tight
		if not placed:
			for _try_any in range(24):
				var cx2: int = rng.randi_range(band.x, band.y)
				var cy2: int = rng.randi_range(1, GRID_SIZE.y - 2)
				var pt2 := Vector2i(cx2, cy2)
				if _respects_waypoint_spacing(pt2, all_waypoints, MIN_WAYPOINT_MANHATTAN):
					checkpoints.append(pt2)
					all_waypoints.append(pt2)
					placed = true
					break

		if not placed:
			return null

	# Generate 3..6 natural boulders away from waypoints
	var obs_target: int = rng.randi_range(3, 6)
	var obstacles: Array[Vector2i] = []
	for _try_obs in range(obs_target * 14):
		if obstacles.size() >= obs_target:
			break
		var ox: int = rng.randi_range(2, GRID_SIZE.x - 3)
		var oy: int = rng.randi_range(1, GRID_SIZE.y - 2)
		var cell := Vector2i(ox, oy)
		if obstacles.has(cell):
			continue
		if not _respects_waypoint_spacing(cell, all_waypoints, MIN_OBSTACLE_WAYPOINT_DIST):
			continue
		obstacles.append(cell)

	return MapData.create(
		"random_%06d" % actual_seed,
		"隨機結界 #%06d" % actual_seed,
		GRID_SIZE,
		spawn,
		goal,
		checkpoints,
		obstacles,
		"隨機生成之結界佈局（%d 鳥居・%d 巨石｜種子碼 #%06d｜勾玉 ×1.25）。" % [
			checkpoints.size(),
			obstacles.size(),
			actual_seed,
		],
		2 if cp_count == 3 else 3,
		true,
		actual_seed,
		RANDOM_MAGATAMA_MULTIPLIER
	)

static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func _respects_waypoint_spacing(pt: Vector2i, existing: Array[Vector2i], min_dist: int) -> bool:
	for other in existing:
		if _manhattan(pt, other) < min_dist:
			return false
	return true

static func validate_map(m: MapData) -> bool:
	if m == null:
		return false
	var wps := m.get_ordered_waypoints()
	if wps.size() < 4:
		return false

	# 1. Verify minimum spacing between every pair of waypoints
	for i in range(wps.size()):
		if not m.is_in_bounds(wps[i]):
			return false
		for j in range(i + 1, wps.size()):
			if _manhattan(wps[i], wps[j]) < MIN_WAYPOINT_MANHATTAN:
				return false

	# 2. Verify obstacles do not overlap or touch waypoints
	for obs in m.natural_obstacles:
		if not m.is_in_bounds(obs):
			return false
		for wp in wps:
			if _manhattan(obs, wp) < MIN_OBSTACLE_WAYPOINT_DIST:
				return false

	# 3. Verify path connectivity & reasonable baseline length via GridPathfinder
	var pf := GridPathfinder.new()
	pf.setup(m)
	if not pf.is_path_valid():
		return false
	var full_path := pf.compute_full_path()
	if full_path.size() < MIN_BASELINE_PATH_LEN:
		return false

	# 4. Verify each waypoint has at least 2 open orthogonal neighbors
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
