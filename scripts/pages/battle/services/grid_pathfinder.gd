class_name GridPathfinder
extends RefCounted

var map_data: MapData
var astar: AStarGrid2D = AStarGrid2D.new()
var cell_types: Dictionary = {}  # Vector2i -> Enums.CellType

func setup(p_map_data: MapData) -> void:
	map_data = p_map_data
	cell_types.clear()

	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, map_data.grid_size)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()

	for x in range(map_data.grid_size.x):
		for y in range(map_data.grid_size.y):
			var c := Vector2i(x, y)
			cell_types[c] = Enums.CellType.EMPTY

	for wp in map_data.get_ordered_waypoints():
		if map_data.is_in_bounds(wp):
			cell_types[wp] = Enums.CellType.CHECKPOINT
			astar.set_point_solid(wp, false)

	for obs in map_data.natural_obstacles:
		if map_data.is_in_bounds(obs) and not map_data.is_waypoint(obs):
			cell_types[obs] = Enums.CellType.BLOCKED_FIXED
			astar.set_point_solid(obs, true)

func get_cell_type(cell: Vector2i) -> int:
	return int(cell_types.get(cell, Enums.CellType.BLOCKED_FIXED))

func set_cell_type(cell: Vector2i, cell_type: int) -> void:
	if not map_data.is_in_bounds(cell):
		return
	cell_types[cell] = cell_type
	var is_solid: bool = (
		cell_type == Enums.CellType.BLOCKED_FIXED
		or cell_type == Enums.CellType.STONE_LANTERN
		or cell_type == Enums.CellType.TOWER
		or cell_type == Enums.CellType.DRAFT_CANDIDATE
	)
	astar.set_point_solid(cell, is_solid)

func is_path_valid() -> bool:
	var waypoints := map_data.get_ordered_waypoints()
	for i in range(waypoints.size() - 1):
		var seg := astar.get_id_path(waypoints[i], waypoints[i + 1])
		if seg.is_empty():
			return false
	return true

func compute_full_path() -> PackedVector2Array:
	var full := PackedVector2Array()
	var waypoints := map_data.get_ordered_waypoints()
	for i in range(waypoints.size() - 1):
		var seg := astar.get_id_path(waypoints[i], waypoints[i + 1])
		if seg.is_empty():
			return PackedVector2Array()
		for j in range(seg.size()):
			if i > 0 and j == 0:
				continue
			full.append(Vector2(seg[j]))
	return full

func compute_flying_path() -> PackedVector2Array:
	var full := PackedVector2Array()
	for wp in map_data.get_ordered_waypoints():
		full.append(Vector2(wp))
	return full

func can_place_at(cell: Vector2i) -> bool:
	return preview_placement(cell)["valid"]

# Two-step placement preview: validates cell and computes new path + step delta
func preview_placement(cell: Vector2i) -> Dictionary:
	var current_path := compute_full_path()
	var current_len: int = maxi(0, current_path.size() - 1)
	if not map_data.is_in_bounds(cell):
		return {
			"valid": false,
			"reason": _place_reason("place.err_out_of_bounds", "超出棋盤範圍"),
			"new_path": PackedVector2Array(),
			"current_length": current_len,
			"new_length": current_len,
			"delta_steps": 0,
		}
	if get_cell_type(cell) != Enums.CellType.EMPTY:
		return {
			"valid": false,
			"reason": _place_reason("place.err_occupied", "此格已被佔用"),
			"new_path": PackedVector2Array(),
			"current_length": current_len,
			"new_length": current_len,
			"delta_steps": 0,
		}

	astar.set_point_solid(cell, true)
	var new_path := compute_full_path()
	astar.set_point_solid(cell, false)

	if new_path.is_empty():
		return {
			"valid": false,
			"reason": _place_reason("place.err_blocks_path", "會封死穢鬼路徑"),
			"new_path": PackedVector2Array(),
			"current_length": current_len,
			"new_length": 0,
			"delta_steps": 0,
		}

	var new_len: int = maxi(0, new_path.size() - 1)
	return {
		"valid": true,
		"reason": "",
		"new_path": new_path,
		"current_length": current_len,
		"new_length": new_len,
		"delta_steps": new_len - current_len,
	}

# Gem TD style emergency fallback: if path is somehow blocked (e.g. corrupt snapshot or debug force),
# finds removable cells (preferring stone lanterns over towers) to break until path is open again.
func find_emergency_breakers(removable_cells: Array[Vector2i]) -> Array[Vector2i]:
	if is_path_valid():
		return []

	var broken: Array[Vector2i] = []
	# Sort candidates: STONE_LANTERN first, then DRAFT_CANDIDATE, then TOWER
	var sorted_cells := removable_cells.duplicate()
	sorted_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var pa := _break_priority(get_cell_type(a))
		var pb := _break_priority(get_cell_type(b))
		if pa != pb:
			return pa < pb
		return a.x < b.x if a.x != b.x else a.y < b.y
	)

	var temporarily_cleared: Array[Vector2i] = []
	# Step 1: check if removing a single blocker immediately restores the path
	for c in sorted_cells:
		if not astar.is_point_solid(c):
			continue
		astar.set_point_solid(c, false)
		var ok := is_path_valid()
		astar.set_point_solid(c, true)
		if ok:
			return [c]

	# Step 2: greedy multi-breaker fallback if multiple walls seal the path
	for c in sorted_cells:
		if not astar.is_point_solid(c):
			continue
		astar.set_point_solid(c, false)
		temporarily_cleared.append(c)
		broken.append(c)
		if is_path_valid():
			break

	# Restore astar state (caller applies actual destruction)
	for c in temporarily_cleared:
		astar.set_point_solid(c, true)

	return broken

func _place_reason(key: String, fallback: String) -> String:
	if App != null and App.l10n != null:
		return App.l10n.t(key)
	return fallback

func _break_priority(cell_type: int) -> int:
	match cell_type:
		Enums.CellType.STONE_LANTERN:
			return 0
		Enums.CellType.DRAFT_CANDIDATE:
			return 1
		Enums.CellType.TOWER:
			return 2
		_:
			return 99
