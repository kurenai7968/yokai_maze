extends Control

@onready var board_view: BoardView = $BoardView
@onready var hud: MinimalHUD = $MinimalHUD

var scope: BattleScope = App.create_battle_scope()

func _ready() -> void:
	App.initialize_if_needed()
	if scope == null:
		scope = App.create_battle_scope()
	var profile := App.save_repo.load_profile()

	scope.events.sfx_requested.connect(App.audio.play)
	scope.events.combat_intensity_changed.connect(App.audio.set_combat_intensity)

	# Add handmade washi backdrop beneath BoardView and HUD
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = App.asset_repo.get_washi_texture() if App.asset_repo != null else null
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)

	scope.events.wave_cleared.connect(_on_wave_cleared)
	scope.events.run_finished.connect(_on_run_finished)
	hud.request_new_run.connect(_start_fresh_run)
	hud.request_continue_endless.connect(_on_continue_endless)
	hud.request_return_menu.connect(_on_return_menu)
	hud.meta_profile_changed.connect(_on_meta_profile_changed)

	board_view.bind_scope(scope)
	hud.bind(scope, board_view)

	# Apply mobile Safe Area insets (notch / Dynamic Island / gesture bar)
	_apply_safe_area_layout()
	get_viewport().size_changed.connect(_apply_safe_area_layout)

	# Honor explicit resume request from MainMenu (or fallback if scene launched directly)
	if App.router.resume_snapshot_requested and App.save_repo.has_run_snapshot():
		App.router.resume_snapshot_requested = false
		var snap := App.save_repo.load_run_snapshot()
		if not scope.snapshot.load_from_snapshot(snap, scope.state, scope.pathfinder, scope.events, profile):
			_start_fresh_run()
	else:
		_start_fresh_run()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_handle_background_pause_and_save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android hardware/gesture back button: close open modals first, else open Pause Menu (prevent accidental exit)
		if hud != null and hud.close_top_overlay_if_any():
			return
		if hud != null:
			hud.open_settings_menu()

func _handle_background_pause_and_save() -> void:
	if scope == null:
		return
	if scope.state.phase == Enums.RunPhase.COMBAT:
		scope.combat.set_paused(true)
	App.save_repo.save_profile()
	if scope.state.phase != Enums.RunPhase.VICTORY and scope.state.phase != Enums.RunPhase.DEFEAT:
		if scope.state.wave_number > 1 or not scope.state.get_permanent_towers().is_empty():
			App.save_repo.save_run_snapshot(scope.snapshot.to_snapshot(scope.state))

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
		board_view.set_hud_margins(
			UiConfig.BOARD_MARGIN_LEFT + left_i,
			UiConfig.BOARD_MARGIN_TOP + top_i,
			UiConfig.RECIPE_PANEL_WIDTH + UiConfig.BOARD_MARGIN_RIGHT_EXTRA + right_i,
			UiConfig.BOARD_MARGIN_BOTTOM + bottom_i
		)
	if hud != null:
		hud.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)

func _start_fresh_run() -> void:
	App.save_repo.clear_run_snapshot()
	var mode: int = App.router.pending_run_mode
	var target_map: MapData
	if mode == Enums.RunMode.RANDOM:
		target_map = App.map_generator.generate(App.router.consume_random_seed())
	else:
		target_map = App.data_repo.get_map("shrine_courtyard")
	scope.build_pick.start_new_run(target_map, App.save_repo.current_profile, 0, mode)

func _on_wave_cleared(_wave_number: int) -> void:
	# Persist updated map records and auto-save mid-run snapshot after every wave clear
	App.save_repo.save_profile()
	if scope.state.phase != Enums.RunPhase.VICTORY and scope.state.phase != Enums.RunPhase.DEFEAT:
		App.save_repo.save_run_snapshot(scope.snapshot.to_snapshot(scope.state))

func _on_continue_endless() -> void:
	if scope.combat.continue_endless():
		App.save_repo.save_run_snapshot(scope.snapshot.to_snapshot(scope.state))

func _on_run_finished(_victory: bool, _magatama_earned: int) -> void:
	App.save_repo.save_profile()
	if not _victory:
		App.save_repo.clear_run_snapshot()

func _on_return_menu() -> void:
	App.save_repo.save_profile()
	# Persist snapshot cleanly if returning during BUILD phase after progress
	if scope.state.phase == Enums.RunPhase.BUILD and (scope.state.wave_number > 1 or not scope.state.get_permanent_towers().is_empty()):
		App.save_repo.save_run_snapshot(scope.snapshot.to_snapshot(scope.state))
	App.router.go_to_main_menu()

func _on_meta_profile_changed() -> void:
	App.save_repo.save_profile()
