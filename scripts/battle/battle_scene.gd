extends Control

const MAIN_MENU_SCENE_PATH: String = "res://scenes/menu/main_menu.tscn"

@onready var board_view: BoardView = $BoardView
@onready var hud: MinimalHUD = $MinimalHUD

var controller: RunController = RunController.new()

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	var profile := SaveManager.load_profile()

	# Add handmade washi backdrop beneath BoardView and HUD
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = ArtRegistry.get_washi_texture() if ArtRegistry != null else null
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)

	controller.wave_cleared.connect(_on_wave_cleared)
	controller.run_finished.connect(_on_run_finished)
	hud.request_new_run.connect(_start_fresh_run)
	hud.request_continue_endless.connect(_on_continue_endless)
	hud.request_return_menu.connect(_on_return_menu)
	hud.meta_profile_changed.connect(_on_meta_profile_changed)

	board_view.bind_controller(controller)
	hud.bind(controller, board_view)

	# Honor explicit resume request from MainMenu (or fallback if scene launched directly)
	if SaveManager.resume_snapshot_requested and SaveManager.has_run_snapshot():
		SaveManager.resume_snapshot_requested = false
		var snap := SaveManager.load_run_snapshot()
		if not controller.load_from_snapshot(snap, profile):
			_start_fresh_run()
	else:
		_start_fresh_run()

func _start_fresh_run() -> void:
	SaveManager.clear_run_snapshot()
	var target_map := GameDatabase.get_map(SaveManager.pending_map_id)
	controller.start_new_run(target_map, SaveManager.current_profile)

func _on_wave_cleared(_wave_number: int) -> void:
	# Persist updated map records and auto-save mid-run snapshot after every wave clear
	SaveManager.save_profile()
	if controller.phase != Enums.RunPhase.VICTORY and controller.phase != Enums.RunPhase.DEFEAT:
		SaveManager.save_run_snapshot(controller.to_snapshot())

func _on_continue_endless() -> void:
	if controller.continue_endless():
		SaveManager.save_run_snapshot(controller.to_snapshot())

func _on_run_finished(_victory: bool, _magatama_earned: int) -> void:
	SaveManager.save_profile()
	if not _victory:
		SaveManager.clear_run_snapshot()

func _on_return_menu() -> void:
	SaveManager.save_profile()
	# Persist snapshot cleanly if returning during BUILD phase after progress
	if controller.phase == Enums.RunPhase.BUILD and (controller.wave_number > 1 or not controller.get_permanent_towers().is_empty()):
		SaveManager.save_run_snapshot(controller.to_snapshot())
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)

func _on_meta_profile_changed() -> void:
	SaveManager.save_profile()
