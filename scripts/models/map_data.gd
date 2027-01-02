class_name MapData
extends Resource

@export var id: String = ""
var _display_name_raw: String = ""
var _description_raw: String = ""
@export var display_name: String:
	get:
		return get_localized_name()
	set(value):
		_display_name_raw = value
@export var description: String:
	get:
		return get_localized_description()
	set(value):
		_description_raw = value
@export var difficulty: int = 1
@export var grid_size: Vector2i = Vector2i(19, 11)
@export var spawn_cell: Vector2i = Vector2i(0, 5)
@export var goal_cell: Vector2i = Vector2i(18, 5)
@export var checkpoints: Array[Vector2i] = []
@export var natural_obstacles: Array[Vector2i] = []
@export var is_random: bool = false
@export var map_seed: int = 0
@export var magatama_multiplier: float = 1.0

static func create(
	p_id: String,
	p_name: String,
	p_size: Vector2i,
	p_spawn: Vector2i,
	p_goal: Vector2i,
	p_checkpoints: Array[Vector2i],
	p_obstacles: Array[Vector2i] = [],
	p_description: String = "",
	p_difficulty: int = 1,
	p_is_random: bool = false,
	p_map_seed: int = 0,
	p_magatama_multiplier: float = 1.0
) -> MapData:
	var data := MapData.new()
	data.id = p_id
	data.display_name = p_name
	data.description = p_description
	data.difficulty = clampi(p_difficulty, 1, 3)
	data.grid_size = p_size
	data.spawn_cell = p_spawn
	data.goal_cell = p_goal
	data.checkpoints = p_checkpoints.duplicate()
	data.natural_obstacles = p_obstacles.duplicate()
	data.is_random = p_is_random
	data.map_seed = p_map_seed
	data.magatama_multiplier = maxf(1.0, p_magatama_multiplier)
	return data

func seed_code() -> String:
	if map_seed <= 0:
		return ""
	return "#%06d" % map_seed

func to_dict() -> Dictionary:
	var cp_arr: Array[Dictionary] = []
	for cp in checkpoints:
		cp_arr.append({"x": cp.x, "y": cp.y})
	var obs_arr: Array[Dictionary] = []
	for obs in natural_obstacles:
		obs_arr.append({"x": obs.x, "y": obs.y})
	return {
		"id": id,
		"display_name": display_name,
		"description": description,
		"difficulty": difficulty,
		"grid_size": {"x": grid_size.x, "y": grid_size.y},
		"spawn_cell": {"x": spawn_cell.x, "y": spawn_cell.y},
		"goal_cell": {"x": goal_cell.x, "y": goal_cell.y},
		"checkpoints": cp_arr,
		"natural_obstacles": obs_arr,
		"is_random": is_random,
		"map_seed": map_seed,
		"magatama_multiplier": magatama_multiplier,
	}

static func from_dict(d: Dictionary) -> MapData:
	var sz_d: Dictionary = d.get("grid_size", {"x": 19, "y": 11})
	var sp_d: Dictionary = d.get("spawn_cell", {"x": 0, "y": 5})
	var gl_d: Dictionary = d.get("goal_cell", {"x": 18, "y": 5})
	var cps: Array[Vector2i] = []
	for cp in d.get("checkpoints", []):
		cps.append(Vector2i(int(cp["x"]), int(cp["y"])))
	var obs: Array[Vector2i] = []
	for o in d.get("natural_obstacles", []):
		obs.append(Vector2i(int(o["x"]), int(o["y"])))
	return MapData.create(
		str(d.get("id", "random_map")),
		str(d.get("display_name", "隨機結界")),
		Vector2i(int(sz_d.get("x", 19)), int(sz_d.get("y", 11))),
		Vector2i(int(sp_d.get("x", 0)), int(sp_d.get("y", 5))),
		Vector2i(int(gl_d.get("x", 18)), int(gl_d.get("y", 5))),
		cps,
		obs,
		str(d.get("description", "")),
		int(d.get("difficulty", 2)),
		bool(d.get("is_random", false)),
		int(d.get("map_seed", 0)),
		float(d.get("magatama_multiplier", 1.0))
	)

func get_ordered_waypoints() -> Array[Vector2i]:
	var pts: Array[Vector2i] = [spawn_cell]
	for cp in checkpoints:
		pts.append(cp)
	pts.append(goal_cell)
	return pts

func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size.x and cell.y < grid_size.y

func is_waypoint(cell: Vector2i) -> bool:
	return cell == spawn_cell or cell == goal_cell or checkpoints.has(cell)

func is_natural_obstacle(cell: Vector2i) -> bool:
	return natural_obstacles.has(cell)

func difficulty_stars() -> String:
	match difficulty:
		1:
			return "★☆☆"
		2:
			return "★★☆"
		_:
			return "★★★"

func get_localized_name() -> String:
	if is_random and map_seed > 0 and App != null and App.l10n != null:
		return App.l10n.t("map.random_name", {"seed": "%06d" % map_seed})
	var key := "map.%s.name" % id
	if App != null and App.l10n != null and not id.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _display_name_raw

func get_localized_description() -> String:
	if is_random and map_seed > 0 and App != null and App.l10n != null:
		var mult_txt := "%.2f" % magatama_multiplier
		if not checkpoints.is_empty() or not natural_obstacles.is_empty():
			return App.l10n.t("map.random_desc", {
				"cp": checkpoints.size(),
				"obs": natural_obstacles.size(),
				"seed": "%06d" % map_seed,
				"mult": mult_txt,
			})
		return App.l10n.t("map.random_fallback_desc", {
			"seed": "%06d" % map_seed,
			"mult": mult_txt,
		})
	var key := "map.%s.desc" % id
	if App != null and App.l10n != null and not id.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _description_raw
