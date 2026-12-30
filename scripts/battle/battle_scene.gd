extends Control

@onready var board_view: BoardView = $BoardView
@onready var hud: MinimalHUD = $MinimalHUD

var controller: RunController = RunController.new()

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	var profile := SaveManager.load_profile()

	controller.wave_cleared.connect(_on_wave_cleared)
	controller.run_finished.connect(_on_run_finished)
	hud.request_new_run.connect(_start_fresh_run)
	hud.request_continue_endless.connect(_on_continue_endless)
	hud.meta_profile_changed.connect(_on_meta_profile_changed)

	board_view.bind_controller(controller)
	hud.bind(controller, board_view)

	# Auto-resume mid-run snapshot if present
	if SaveManager.has_run_snapshot():
		var snap := SaveManager.load_run_snapshot()
		if not controller.load_from_snapshot(snap, profile):
			_start_fresh_run()
	else:
		_start_fresh_run()

func _start_fresh_run() -> void:
	SaveManager.clear_run_snapshot()
	var default_map := GameDatabase.get_map("shrine_courtyard")
	controller.start_new_run(default_map, SaveManager.current_profile)

func _on_wave_cleared(_wave_number: int) -> void:
	# Auto-save mid-run snapshot after every wave clear
	if controller.phase != Enums.RunPhase.VICTORY and controller.phase != Enums.RunPhase.DEFEAT:
		SaveManager.save_run_snapshot(controller.to_snapshot())

func _on_continue_endless() -> void:
	if controller.continue_endless():
		SaveManager.save_run_snapshot(controller.to_snapshot())

func _on_run_finished(_victory: bool, _magatama_earned: int) -> void:
	SaveManager.save_profile()
	if not _victory:
		SaveManager.clear_run_snapshot()

func _on_meta_profile_changed() -> void:
	SaveManager.save_profile()
