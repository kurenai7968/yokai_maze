class_name MapData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var difficulty: int = 1
@export var grid_size: Vector2i = Vector2i(19, 11)
@export var spawn_cell: Vector2i = Vector2i(0, 5)
@export var goal_cell: Vector2i = Vector2i(18, 5)
@export var checkpoints: Array[Vector2i] = []
@export var natural_obstacles: Array[Vector2i] = []

static func create(
	p_id: String,
	p_name: String,
	p_size: Vector2i,
	p_spawn: Vector2i,
	p_goal: Vector2i,
	p_checkpoints: Array[Vector2i],
	p_obstacles: Array[Vector2i] = [],
	p_description: String = "",
	p_difficulty: int = 1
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
	return data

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
