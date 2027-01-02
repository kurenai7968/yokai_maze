class_name AppRouter
extends RefCounted

# Centralized scene navigation and launch parameters (equivalent to Flutter AppRouter).

enum Route {
	MAIN_MENU,
	BATTLE,
}

var _tree: SceneTree

# Launch parameters passed when navigating MainMenu -> Battle
var pending_map_id: String = "shrine_courtyard"
var pending_run_mode: int = Enums.RunMode.STANDARD
var pending_random_seed: int = 0
var resume_snapshot_requested: bool = false

func _init(p_tree: SceneTree = null) -> void:
	_tree = p_tree

func set_tree(p_tree: SceneTree) -> void:
	_tree = p_tree

func route_to_path(route: int) -> String:
	match route:
		Route.BATTLE:
			return AppConfig.BATTLE_SCENE_PATH
		_:
			return AppConfig.MAIN_MENU_SCENE_PATH

func go_to(route: int) -> Error:
	if _tree == null:
		return ERR_UNCONFIGURED
	return _tree.change_scene_to_file(route_to_path(route))

func go_to_main_menu() -> Error:
	resume_snapshot_requested = false
	return go_to(Route.MAIN_MENU)

func start_battle(run_mode: int = Enums.RunMode.STANDARD, random_seed: int = 0, map_id: String = "shrine_courtyard") -> Error:
	pending_run_mode = run_mode
	pending_random_seed = random_seed
	pending_map_id = map_id
	resume_snapshot_requested = false
	return go_to(Route.BATTLE)

func resume_battle() -> Error:
	resume_snapshot_requested = true
	return go_to(Route.BATTLE)

func consume_resume_request() -> bool:
	var flag: bool = resume_snapshot_requested
	resume_snapshot_requested = false
	return flag

func consume_random_seed() -> int:
	var s: int = pending_random_seed
	pending_random_seed = 0
	return s
