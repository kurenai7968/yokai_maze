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

	# Apply mobile Safe Area insets (notch / Dynamic Island / gesture bar)
	_apply_safe_area_layout()
	get_viewport().size_changed.connect(_apply_safe_area_layout)

	# Honor explicit resume request from MainMenu (or fallback if scene launched directly)
	if SaveManager.resume_snapshot_requested and SaveManager.has_run_snapshot():
		SaveManager.resume_snapshot_requested = false
		var snap := SaveManager.load_run_snapshot()
		if not controller.load_from_snapshot(snap, profile):
			_start_fresh_run()
	else:
		_start_fresh_run()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_handle_background_pause_and_save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android hardware/gesture back button: close open modals first, else return to MainMenu
		if hud != null and hud.close_top_overlay_if_any():
			return
		_on_return_menu()

func _handle_background_pause_and_save() -> void:
	if controller == null:
		return
	if controller.phase == Enums.RunPhase.COMBAT:
		controller.set_paused(true)
	SaveManager.save_profile()
	if controller.phase != Enums.RunPhase.VICTORY and controller.phase != Enums.RunPhase.DEFEAT:
		if controller.wave_number > 1 or not controller.get_permanent_towers().is_empty():
			SaveManager.save_run_snapshot(controller.to_snapshot())

func _apply_safe_area_layout() -> void:
	var insets := SafeAreaHelper.get_viewport_insets(get_viewport())
	var left_i: float = float(insets["left"])
	var top_i: float = float(insets["top"])
	var right_i: float = float(insets["right"])
	var bottom_i: float = float(insets["bottom"])
	if board_view != null:
		# Full-bleed mobile battlefield: BoardView spans 100% of the screen,
		# while reserving clean visual margins for top floating pills and bottom thumb dock.
		board_view.set_anchors_preset(Control.PRESET_FULL_RECT)
		board_view.offset_left = 0.0
		board_view.offset_top = 0.0
		board_view.offset_right = 0.0
		board_view.offset_bottom = 0.0
		board_view.set_hud_margins(16.0 + left_i, 64.0 + top_i, MinimalHUD.RECIPE_PANEL_WIDTH + 22.0 + right_i, 92.0 + bottom_i)
	if hud != null:
		hud.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)

func _start_fresh_run() -> void:
	SaveManager.clear_run_snapshot()
	var mode: int = SaveManager.pending_run_mode
	var target_map: MapData
	if mode == Enums.RunMode.RANDOM:
		target_map = MapGenerator.generate(SaveManager.pending_random_seed)
		SaveManager.pending_random_seed = 0
	else:
		target_map = GameDatabase.get_map("shrine_courtyard")
	controller.start_new_run(target_map, SaveManager.current_profile, 0, mode)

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
