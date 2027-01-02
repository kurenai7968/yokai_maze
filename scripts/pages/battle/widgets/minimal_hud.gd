class_name MinimalHUD
extends Control

signal request_new_run
signal request_continue_endless
signal request_return_menu
signal meta_profile_changed

const RECIPE_PANEL_WIDTH: float = UiConfig.RECIPE_PANEL_WIDTH

var scope: BattleScope
var board_view: BoardView

var _safe_left: float = 0.0
var _safe_top: float = 0.0
var _safe_right: float = 0.0
var _safe_bottom: float = 0.0

var _top_hud: TopHudBar
var _bottom_dock: BottomDock
var inspector_card: TowerInspectorCard
var _recipe_panel: RecipePanel
var _settings_modal: BattleSettingsModal
var debug_panel: BattleDebugPanel

var btn_pause: Button:
	get: return _top_hud.btn_pause if _top_hud != null else null
var btn_auto_wave: Button:
	get: return _top_hud.btn_auto_wave if _top_hud != null else null
var btn_speed: Button:
	get: return _top_hud.btn_speed if _top_hud != null else null
var btn_codex: Button:
	get: return _top_hud.btn_codex if _top_hud != null else null
var btn_settings: Button:
	get: return _top_hud.btn_settings if _top_hud != null else null
var btn_recenter: Button:
	get: return _top_hud.btn_reset_zoom if _top_hud != null else null

var btn_upgrade_summon: Button:
	get: return _bottom_dock.btn_upgrade_summon if _bottom_dock != null else null
var btn_undo_candidate: Button:
	get: return _bottom_dock.btn_undo_candidate if _bottom_dock != null else null
var btn_skip_wave: Button:
	get: return _bottom_dock.btn_skip_wave if _bottom_dock != null else null
var btn_remove_lantern: Button:
	get: return _bottom_dock.btn_remove_lantern if _bottom_dock != null else null
var btn_endless: Button:
	get: return _bottom_dock.btn_endless if _bottom_dock != null else null
var _btn_undo_pick: Button:
	get: return _bottom_dock._btn_undo_pick if _bottom_dock != null else null
var _btn_reroll: Button:
	get: return _bottom_dock._btn_reroll if _bottom_dock != null else null

var btn_clear_hl: Button:
	get: return _recipe_panel.btn_clear_hl if _recipe_panel != null else null
var _box_recipes: VBoxContainer:
	get: return _recipe_panel.box_recipes if _recipe_panel != null else null

var btn_insp_keep: Button:
	get: return inspector_card.btn_insp_keep if inspector_card != null else null
var btn_insp_cancel: Button:
	get: return inspector_card.btn_insp_cancel if inspector_card != null else null
var btn_insp_priority: Button:
	get: return inspector_card.btn_insp_priority if inspector_card != null else null
var btn_insp_infuse: Button:
	get: return inspector_card.btn_insp_infuse if inspector_card != null else null

var debug_opt_shikigami: OptionButton:
	get: return debug_panel.debug_opt_shikigami if debug_panel != null else null
var debug_opt_tier: OptionButton:
	get: return debug_panel.debug_opt_tier if debug_panel != null else null

var _banner_stack: VBoxContainer
var tutorial_banner: PanelContainer
var _lbl_tut_step: Label
var lbl_tutorial_text: Label
var lbl_air_warning: PanelContainer
var lbl_air_warning_text: Label
var lantern_banner: PanelContainer
var _lbl_lantern_banner: Label
var _btn_cancel_lantern_banner: Button
var toast_panel: PanelContainer
var _lbl_toast: Label
var _toast_timer: float = 0.0
const TOAST_DURATION: float = 1.9
const TOAST_FADE_WINDOW: float = 0.35

var place_bubble: PanelContainer
var _lbl_place_info: Label
var _btn_place_ok: Button
var _btn_place_cancel: Button
var _btn_dismiss_tut: Button
var _pending_cell: Vector2i = Vector2i(-1, -1)
var _last_preview_info: Dictionary = {}

var _bottom_host: VBoxContainer

var meta_overlay: MetaShrineOverlay
var codex_overlay: CodexOverlay
var result_overlay: ResultOverlay
var recipe_preview_modal: RecipePreviewModal

var _insp_tower_id: int = -1
var _active_highlight_recipe_id: String = ""
var _combat_ui_tick: float = 0.0
var _countdown_ui_tick: float = 0.0
var _last_shown_countdown_sec: int = -1
var _paused_by_modal: bool = false

func _ready() -> void:
	theme = SumiTheme.create_theme()
	_build_ui()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	theme = SumiTheme.create_theme()
	refresh_ui()
	if recipe_preview_modal != null and recipe_preview_modal.visible:
		recipe_preview_modal.refresh()
	if _pending_cell.x >= 0:
		_on_pending_cell_changed(_pending_cell, _last_preview_info)

func _is_any_modal_open() -> bool:
	if _settings_modal != null and _settings_modal.visible:
		return true
	if meta_overlay != null and meta_overlay.visible:
		return true
	if codex_overlay != null and codex_overlay.visible:
		return true
	if recipe_preview_modal != null and recipe_preview_modal.visible:
		return true
	if result_overlay != null and result_overlay.visible:
		return true
	return false

func _process(delta: float) -> void:
	if scope == null:
		return
	var tut_pauses_cd := (tutorial_banner != null and tutorial_banner.visible)
	scope.state.countdown_suspended = _is_any_modal_open() or tut_pauses_cd
	if scope.state.phase == Enums.RunPhase.COMBAT:
		_combat_ui_tick += delta
		if _combat_ui_tick >= 0.20:
			_combat_ui_tick = 0.0
			if _top_hud != null:
				_top_hud.update_combat_counter(scope)
			if _insp_tower_id != -1:
				_refresh_inspector_card()
	elif (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK) and scope.state.auto_countdown_enabled:
		_countdown_ui_tick += delta
		if _countdown_ui_tick >= 0.15:
			_countdown_ui_tick = 0.0
			var sec: int = maxi(0, ceili(scope.state.build_countdown))
			if sec != _last_shown_countdown_sec:
				_last_shown_countdown_sec = sec
				if _top_hud != null:
					_top_hud.update_phase_chip(scope)
	if _toast_timer > 0.0 and toast_panel != null:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			toast_panel.visible = false
			toast_panel.modulate.a = 1.0
		elif _toast_timer < TOAST_FADE_WINDOW:
			toast_panel.modulate.a = clampf(_toast_timer / TOAST_FADE_WINDOW, 0.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		if debug_panel != null:
			debug_panel.toggle_visible()

func bind(p_scope: BattleScope, p_board_view: BoardView) -> void:
	scope = p_scope
	board_view = p_board_view
	if inspector_card != null:
		inspector_card.board_view = board_view
	if debug_panel != null:
		debug_panel.refresh(scope)
	scope.events.state_changed.connect(refresh_ui)
	scope.events.log_message.connect(_append_log)
	scope.events.run_finished.connect(_on_run_finished)
	scope.events.wave_cleared.connect(_on_wave_cleared_tutorial)
	board_view.pending_cell_changed.connect(_on_pending_cell_changed)
	board_view.candidate_clicked.connect(_on_board_candidate_clicked)
	board_view.tower_selected.connect(_on_tower_selected)
	board_view.view_changed.connect(_on_board_view_changed)
	refresh_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_top_hud = TopHudBar.new()
	_top_hud.codex_pressed.connect(_open_codex)
	_top_hud.menu_pressed.connect(_open_settings_modal)
	_top_hud.speed_pressed.connect(func():
		if scope != null:
			scope.combat.cycle_battle_speed()
	)
	_top_hud.pause_pressed.connect(func():
		if scope != null:
			scope.combat.toggle_pause()
	)
	_top_hud.phase_chip_pressed.connect(func():
		if scope != null:
			_top_hud.update_phase_chip(scope)
	)
	_top_hud.reset_zoom_pressed.connect(func():
		if board_view != null:
			board_view.reset_view()
	)
	_top_hud.auto_countdown_pressed.connect(func():
		if scope != null:
			scope.build_pick.toggle_auto_countdown()
	)
	add_child(_top_hud)

	_build_center_banners()
	_build_place_bubble()
	_build_bottom_host()

	_recipe_panel = RecipePanel.new()
	_recipe_panel.highlight_requested.connect(_on_highlight_recipe_requested)
	_recipe_panel.clear_highlight_requested.connect(_clear_recipe_highlight)
	_recipe_panel.preview_requested.connect(_open_recipe_preview)
	add_child(_recipe_panel)

	_settings_modal = BattleSettingsModal.new()
	_settings_modal.closed.connect(_on_battle_modal_closed)
	_settings_modal.open_shrine_requested.connect(func():
		_pause_for_modals()
		_open_meta_shrine()
		_sync_modal_pause()
	)
	_settings_modal.open_codex_requested.connect(func():
		_pause_for_modals()
		_open_codex()
		_sync_modal_pause()
	)
	_settings_modal.restart_requested.connect(func(): emit_signal("request_new_run"))
	_settings_modal.return_menu_requested.connect(func(): emit_signal("request_return_menu"))
	_settings_modal.toggle_debug_requested.connect(func():
		if debug_panel != null:
			debug_panel.toggle_visible()
	)
	_settings_modal.meta_profile_changed.connect(func():
		emit_signal("meta_profile_changed")
		refresh_ui()
	)
	add_child(_settings_modal)

	debug_panel = BattleDebugPanel.new()
	debug_panel.log_requested.connect(_append_log)
	debug_panel.meta_profile_changed.connect(func():
		emit_signal("meta_profile_changed")
		refresh_ui()
	)
	debug_panel.refresh_requested.connect(refresh_ui)
	add_child(debug_panel)

	result_overlay = ResultOverlay.new()
	result_overlay.request_continue_endless.connect(func(): emit_signal("request_continue_endless"))
	result_overlay.request_open_shrine.connect(_open_meta_shrine)
	result_overlay.request_restart.connect(func(): emit_signal("request_new_run"))
	result_overlay.request_return_menu.connect(func(): emit_signal("request_return_menu"))
	add_child(result_overlay)

	meta_overlay = MetaShrineOverlay.new()
	meta_overlay.meta_profile_changed.connect(func():
		emit_signal("meta_profile_changed")
		refresh_ui()
	)
	meta_overlay.closed.connect(_on_battle_modal_closed)
	add_child(meta_overlay)

	codex_overlay = CodexOverlay.new()
	codex_overlay.meta_profile_changed.connect(func():
		emit_signal("meta_profile_changed")
		refresh_ui()
	)
	codex_overlay.highlight_recipe_requested.connect(_on_highlight_recipe_requested)
	codex_overlay.closed.connect(_on_battle_modal_closed)
	add_child(codex_overlay)

	recipe_preview_modal = RecipePreviewModal.new()
	recipe_preview_modal.locate_requested.connect(_on_highlight_recipe_requested)
	recipe_preview_modal.closed.connect(_on_battle_modal_closed)
	add_child(recipe_preview_modal)

func _build_center_banners() -> void:
	_banner_stack = VBoxContainer.new()
	_banner_stack.anchor_left = 0.5
	_banner_stack.anchor_right = 0.5
	_banner_stack.anchor_top = 0.0
	_banner_stack.offset_left = -300.0
	_banner_stack.offset_right = 300.0
	_banner_stack.offset_top = 64.0
	_banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_stack.add_theme_constant_override("separation", 6)
	add_child(_banner_stack)

	tutorial_banner = PanelContainer.new()
	tutorial_banner.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.99, 0.96, 0.89, 0.96), SumiTheme.COL_GOLD, 2, 16, 8))
	tutorial_banner.visible = false
	_banner_stack.add_child(tutorial_banner)

	var tut_row := HBoxContainer.new()
	tut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tut_row.add_theme_constant_override("separation", 8)
	tutorial_banner.add_child(tut_row)

	var step_pill := PanelContainer.new()
	step_pill.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION.darkened(0.15), 1, 8, 4))
	tut_row.add_child(step_pill)

	_lbl_tut_step = Label.new()
	_lbl_tut_step.text = "1/3"
	_lbl_tut_step.add_theme_font_size_override("font_size", 12)
	_lbl_tut_step.add_theme_color_override("font_color", Color("#FAF6EE"))
	step_pill.add_child(_lbl_tut_step)

	lbl_tutorial_text = Label.new()
	lbl_tutorial_text.add_theme_font_size_override("font_size", 14)
	lbl_tutorial_text.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	lbl_tutorial_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_row.add_child(lbl_tutorial_text)

	_btn_dismiss_tut = Button.new()
	_btn_dismiss_tut.custom_minimum_size = Vector2(78, 34)
	_btn_dismiss_tut.add_theme_font_size_override("font_size", 12)
	_btn_dismiss_tut.pressed.connect(_dismiss_tutorial)
	tut_row.add_child(_btn_dismiss_tut)

	lbl_air_warning = PanelContainer.new()
	lbl_air_warning.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.89, 0.93, 0.97, 0.95), SumiTheme.COL_INDIGO, 2, 16, 7))
	lbl_air_warning.visible = false
	_banner_stack.add_child(lbl_air_warning)

	lbl_air_warning_text = Label.new()
	lbl_air_warning_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_air_warning_text.add_theme_font_size_override("font_size", 15)
	lbl_air_warning_text.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	lbl_air_warning.add_child(lbl_air_warning_text)

	lantern_banner = PanelContainer.new()
	lantern_banner.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.99, 0.92, 0.90, 0.96), SumiTheme.COL_VERMILION, 2, 14, 7))
	lantern_banner.visible = false
	_banner_stack.add_child(lantern_banner)

	var lan_row := HBoxContainer.new()
	lan_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lan_row.add_theme_constant_override("separation", 10)
	lantern_banner.add_child(lan_row)

	_lbl_lantern_banner = Label.new()
	_lbl_lantern_banner.add_theme_font_size_override("font_size", 14)
	_lbl_lantern_banner.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_lantern_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_lantern_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan_row.add_child(_lbl_lantern_banner)

	_btn_cancel_lantern_banner = Button.new()
	_btn_cancel_lantern_banner.custom_minimum_size = Vector2(78, 34)
	_btn_cancel_lantern_banner.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.remove_lantern_mode = false
			board_view.queue_redraw()
		refresh_ui()
	)
	lan_row.add_child(_btn_cancel_lantern_banner)

	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.16, 0.14, 0.12, 0.88), SumiTheme.COL_GOLD, 1, 14, 6))
	toast_panel.visible = false
	_banner_stack.add_child(toast_panel)

	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_toast.add_theme_font_size_override("font_size", 14)
	_lbl_toast.add_theme_color_override("font_color", Color("#FAF6EE"))
	_lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(_lbl_toast)

func _build_place_bubble() -> void:
	place_bubble = PanelContainer.new()
	place_bubble.add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_VERMILION, 2, 14, 8, 8))
	place_bubble.visible = false
	add_child(place_bubble)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	place_bubble.add_child(h)

	_lbl_place_info = Label.new()
	_lbl_place_info.add_theme_font_size_override("font_size", 15)
	h.add_child(_lbl_place_info)

	_btn_place_ok = Button.new()
	_btn_place_ok.text = App.l10n.t("place.confirm") if App != null and App.l10n != null else "✓ 落子"
	_btn_place_ok.custom_minimum_size = Vector2(88, 42)
	SumiTheme.style_accent_button(_btn_place_ok, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 10)
	_btn_place_ok.pressed.connect(func():
		if board_view != null:
			board_view.confirm_pending_placement()
	)
	h.add_child(_btn_place_ok)

	_btn_place_cancel = Button.new()
	_btn_place_cancel.text = "×"
	_btn_place_cancel.custom_minimum_size = Vector2(42, 42)
	_btn_place_cancel.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.clear_pending()
	)
	h.add_child(_btn_place_cancel)

func _build_bottom_host() -> void:
	_bottom_host = VBoxContainer.new()
	_bottom_host.anchor_left = 0.0
	_bottom_host.anchor_right = 1.0
	_bottom_host.anchor_top = 1.0
	_bottom_host.anchor_bottom = 1.0
	_bottom_host.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_host.offset_left = 16.0
	_bottom_host.offset_right = -16.0
	_bottom_host.offset_bottom = -12.0
	_bottom_host.alignment = BoxContainer.ALIGNMENT_END
	_bottom_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_host.add_theme_constant_override("separation", 8)
	add_child(_bottom_host)

	var insp_center := CenterContainer.new()
	insp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_host.add_child(insp_center)
	inspector_card = TowerInspectorCard.new()
	inspector_card.closed.connect(func():
		_insp_tower_id = -1
		_sync_bottom_dock_visibility()
	)
	inspector_card.action_performed.connect(refresh_ui)
	insp_center.add_child(inspector_card)

	_bottom_dock = BottomDock.new()
	_bottom_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_dock.ui_refresh_requested.connect(refresh_ui)
	_bottom_dock.continue_endless_requested.connect(func(): emit_signal("request_continue_endless"))
	_bottom_host.add_child(_bottom_dock)

func apply_safe_area_insets(left_i: float, top_i: float, right_i: float, bottom_i: float) -> void:
	_safe_left = left_i
	_safe_top = top_i
	_safe_right = right_i
	_safe_bottom = bottom_i
	if _top_hud != null:
		_top_hud.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)
	if _banner_stack != null:
		_banner_stack.offset_top = 64.0 + top_i
	if _bottom_host != null:
		_bottom_host.offset_left = 14.0 + left_i
		_bottom_host.offset_right = -14.0 - right_i - RECIPE_PANEL_WIDTH - 8.0
		_bottom_host.offset_bottom = -10.0 - bottom_i
	if _bottom_dock != null:
		_bottom_dock.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)
	if _recipe_panel != null:
		_recipe_panel.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)
	if debug_panel != null:
		debug_panel.apply_safe_area_insets(left_i, top_i, right_i, bottom_i)
	_reposition_place_bubble()

func close_top_overlay_if_any() -> bool:
	if recipe_preview_modal != null and recipe_preview_modal.visible:
		recipe_preview_modal.close_overlay()
		return true
	if codex_overlay != null and codex_overlay.visible:
		codex_overlay.close_overlay()
		return true
	if meta_overlay != null and meta_overlay.visible:
		meta_overlay.close_overlay()
		return true
	if _settings_modal != null and _settings_modal.visible:
		_close_settings_modal()
		return true
	if debug_panel != null and debug_panel.visible:
		debug_panel.visible = false
		return true
	if _insp_tower_id != -1 and board_view != null:
		board_view.select_tower(-1)
		return true
	return false

func _is_pause_modal_open() -> bool:
	if _settings_modal != null and _settings_modal.visible:
		return true
	if meta_overlay != null and meta_overlay.visible:
		return true
	if codex_overlay != null and codex_overlay.visible:
		return true
	if recipe_preview_modal != null and recipe_preview_modal.visible:
		return true
	return false

func _pause_for_modals() -> void:
	if scope == null:
		return
	if not scope.state.is_paused:
		_paused_by_modal = true
		scope.combat.set_paused(true)

func _sync_modal_pause() -> void:
	if _is_pause_modal_open():
		return
	if _paused_by_modal and scope != null:
		_paused_by_modal = false
		scope.combat.set_paused(false)

func _on_battle_modal_closed() -> void:
	_sync_modal_pause()

func open_settings_menu() -> void:
	_open_settings_modal()

func _open_settings_modal() -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.audio != null:
		App.audio.play("tap")
	_pause_for_modals()
	_settings_modal.open_sheet(scope)

func _close_settings_modal() -> void:
	MobileUX.haptic_tap()
	if _settings_modal != null:
		_settings_modal.close_overlay()
	_sync_modal_pause()

func _open_meta_shrine() -> void:
	_pause_for_modals()
	App.initialize_if_needed()
	if scope != null and scope.state.meta_profile != null:
		meta_overlay.open(scope.state.meta_profile)
	else:
		meta_overlay.open(App.save_repo.current_profile)

func _open_codex() -> void:
	_pause_for_modals()
	App.initialize_if_needed()
	if scope != null and scope.state.meta_profile != null:
		codex_overlay.open(scope.state.meta_profile, scope)
	else:
		codex_overlay.open(App.save_repo.current_profile, scope)

func _open_recipe_preview(recipe_id: String) -> void:
	if recipe_preview_modal == null or recipe_id.is_empty():
		return
	_pause_for_modals()
	recipe_preview_modal.open_recipe(recipe_id, scope)

func _on_highlight_recipe_requested(recipe_id: String, tower_ids: Array[int]) -> void:
	_active_highlight_recipe_id = recipe_id
	if board_view != null:
		board_view.set_highlighted_recipe_towers(tower_ids)
	if _recipe_panel != null:
		_recipe_panel.set_clear_highlight_visible(not tower_ids.is_empty())

func _clear_recipe_highlight() -> void:
	_active_highlight_recipe_id = ""
	if board_view != null:
		board_view.clear_recipe_highlights()
	if _recipe_panel != null:
		_recipe_panel.set_clear_highlight_visible(false)

func _on_tower_selected(instance_id: int) -> void:
	var was_open := (_insp_tower_id != -1)
	_insp_tower_id = instance_id
	if _recipe_panel != null:
		_recipe_panel.preferred_primary_tower_id = instance_id
	_refresh_inspector_card()
	if _insp_tower_id != -1 and not was_open:
		MobileUX.pop_in(inspector_card, 0.14)

func _refresh_inspector_card() -> void:
	if inspector_card != null:
		inspector_card.refresh(scope, _insp_tower_id)
		if inspector_card.visible == false and _insp_tower_id != -1:
			_insp_tower_id = -1
	_sync_bottom_dock_visibility()

func _on_pending_cell_changed(cell: Vector2i, preview_info: Dictionary) -> void:
	_pending_cell = cell
	_last_preview_info = preview_info
	if cell.x < 0:
		place_bubble.visible = false
		return
	App.initialize_if_needed()
	if _btn_place_ok != null:
		_btn_place_ok.text = App.l10n.t("place.confirm")
	var valid := bool(preview_info.get("valid", false))
	place_bubble.visible = true
	_btn_place_ok.visible = valid
	if valid:
		var d: int = int(preview_info.get("delta_steps", 0))
		if d > 0:
			_lbl_place_info.text = App.l10n.t("place.delta_pos", {"steps": d})
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_JADE)
		elif d < 0:
			_lbl_place_info.text = App.l10n.t("place.delta_neg", {"steps": d})
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		else:
			_lbl_place_info.text = App.l10n.t("place.delta_zero")
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	else:
		_lbl_place_info.text = str(preview_info.get("reason", App.l10n.t("place.invalid")))
		_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	call_deferred("_reposition_place_bubble")

func _reposition_place_bubble() -> void:
	if place_bubble == null or not place_bubble.visible or board_view == null or _pending_cell.x < 0:
		return
	var cell_rect := board_view.get_cell_global_rect(_pending_cell)
	var b_size := place_bubble.get_combined_minimum_size()
	var vp := get_viewport_rect().size
	var right_limit: float = vp.x - b_size.x - 12.0 - _safe_right - RECIPE_PANEL_WIDTH - 10.0
	var x: float = clampf(cell_rect.get_center().x - b_size.x * 0.5, 12.0 + _safe_left, right_limit)
	var y: float = cell_rect.position.y - b_size.y - 10.0
	if y < 66.0 + _safe_top:
		y = cell_rect.end.y + 10.0
	y = clampf(y, 64.0 + _safe_top, vp.y - b_size.y - 96.0 - _safe_bottom)
	place_bubble.position = Vector2(x, y)

func _on_board_candidate_clicked(instance_id: int) -> void:
	if scope != null and scope.state.phase == Enums.RunPhase.PICK:
		MobileUX.haptic_confirm()
		scope.build_pick.keep_candidate(instance_id)

func _on_board_view_changed(zoom_val: float) -> void:
	if _top_hud != null and scope != null:
		_top_hud.refresh(scope, zoom_val)
	_reposition_place_bubble()

func _on_run_finished(victory: bool, magatama_earned: int) -> void:
	if result_overlay != null:
		result_overlay.show_result(scope, victory, magatama_earned)

func _on_wave_cleared_tutorial(cleared_wave: int) -> void:
	if cleared_wave >= 1 and scope != null and scope.state.meta_profile != null and not scope.state.meta_profile.tutorial_completed:
		_dismiss_tutorial()

func _dismiss_tutorial() -> void:
	MobileUX.haptic_tap()
	if scope != null and scope.state.meta_profile != null:
		scope.state.meta_profile.tutorial_completed = true
		emit_signal("meta_profile_changed")
	if tutorial_banner != null:
		tutorial_banner.visible = false
	if board_view != null:
		board_view.set_tutorial_hint_cell(Vector2i(-1, -1))
	if scope != null:
		scope.state.countdown_suspended = _is_any_modal_open()
		if _top_hud != null:
			_top_hud.update_phase_chip(scope)

func _compute_tutorial_hint_cell() -> Vector2i:
	if scope == null or scope.state.map_data == null or scope.pathfinder == null:
		return Vector2i(-1, -1)
	if scope.state.phase != Enums.RunPhase.BUILD:
		return Vector2i(-1, -1)
	if scope.state.get_candidates().size() >= App.balance.draft_count_per_round:
		return Vector2i(-1, -1)
	var full_path := scope.pathfinder.compute_full_path()
	var best_cell := Vector2i(-1, -1)
	var best_delta: int = 0
	var checked: Dictionary = {}
	for pt in full_path:
		var c := Vector2i(int(roundf(pt.x)), int(roundf(pt.y)))
		if checked.has(c):
			continue
		checked[c] = true
		if not scope.pathfinder.can_place_at(c):
			continue
		var prev := scope.pathfinder.preview_placement(c)
		if bool(prev.get("valid", false)):
			var d: int = int(prev.get("delta_steps", 0))
			if d > best_delta:
				best_delta = d
				best_cell = c
			elif best_cell.x < 0:
				best_cell = c
	return best_cell

func _append_log(msg: String) -> void:
	if not msg.is_empty():
		show_toast(msg)
	if _settings_modal != null:
		_settings_modal.append_log(msg)

func show_toast(msg: String) -> void:
	if toast_panel == null or _lbl_toast == null or msg.is_empty():
		return
	_lbl_toast.text = msg
	toast_panel.modulate.a = 1.0
	toast_panel.visible = true
	_toast_timer = TOAST_DURATION

func _sync_bottom_dock_visibility() -> void:
	if scope == null or _bottom_dock == null:
		return
	var is_insp := (inspector_card != null and inspector_card.visible)
	_bottom_dock.sync_visibility(scope, is_insp)

func refresh_ui() -> void:
	if scope == null or scope.state.map_data == null:
		return
	App.initialize_if_needed()
	if _btn_dismiss_tut != null:
		_btn_dismiss_tut.text = App.l10n.t("tutorial.got_it")
	if _btn_place_ok != null:
		_btn_place_ok.text = App.l10n.t("place.confirm")
	if debug_panel != null:
		debug_panel.refresh(scope)

	var zoom_val := board_view.zoom_level if board_view != null else 1.0
	if _top_hud != null:
		_top_hud.refresh(scope, zoom_val)
	if _settings_modal != null:
		_settings_modal.refresh(scope)

	_last_shown_countdown_sec = maxi(0, ceili(scope.state.build_countdown))

	if not _active_highlight_recipe_id.is_empty():
		var ids := scope.economy.get_recipe_matching_tower_ids(_active_highlight_recipe_id)
		if board_view != null:
			board_view.set_highlighted_recipe_towers(ids)
		if _recipe_panel != null:
			_recipe_panel.set_clear_highlight_visible(not ids.is_empty())
		if ids.is_empty():
			_active_highlight_recipe_id = ""

	var show_tut := (
		scope.state.meta_profile != null
		and not scope.state.meta_profile.tutorial_completed
		and scope.state.wave_number == 1
		and (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK or scope.state.phase == Enums.RunPhase.COMBAT)
	)
	tutorial_banner.visible = show_tut
	scope.state.countdown_suspended = _is_any_modal_open() or show_tut
	if _top_hud != null:
		_top_hud.update_phase_chip(scope)
	if show_tut:
		var c_count := scope.state.get_candidates().size()
		match scope.state.phase:
			Enums.RunPhase.BUILD:
				if _lbl_tut_step != null:
					_lbl_tut_step.text = "1/3"
				lbl_tutorial_text.text = App.l10n.t("tutorial.step1_progress", {
					"count": c_count,
					"max": App.balance.draft_count_per_round,
				})
			Enums.RunPhase.PICK:
				if _lbl_tut_step != null:
					_lbl_tut_step.text = "2/3"
				lbl_tutorial_text.text = App.l10n.t("tutorial.step2")
			Enums.RunPhase.COMBAT:
				if _lbl_tut_step != null:
					_lbl_tut_step.text = "3/3"
				lbl_tutorial_text.text = App.l10n.t("tutorial.step3")
		if board_view != null:
			board_view.set_tutorial_hint_cell(_compute_tutorial_hint_cell())
	elif board_view != null:
		board_view.set_tutorial_hint_cell(Vector2i(-1, -1))

	var upcoming := scope.combat.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK):
		lbl_air_warning_text.text = App.l10n.t("warning.air_wave", {
			"wave": upcoming.wave_number,
			"enemy": upcoming.enemy_name,
		})
		lbl_air_warning_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_air_warning.visible = true
	else:
		lbl_air_warning.visible = false

	if lantern_banner != null:
		var show_lan := (board_view != null and board_view.remove_lantern_mode and scope.state.phase != Enums.RunPhase.COMBAT)
		lantern_banner.visible = show_lan
		if show_lan:
			_lbl_lantern_banner.text = App.l10n.t("warning.remove_lantern_mode", {"cost": App.balance.lantern_remove_cost})
			_btn_cancel_lantern_banner.text = App.l10n.t("dock.cancel_remove_lantern")

	if _recipe_panel != null:
		_recipe_panel.refresh(scope)

	_refresh_inspector_card()
	var is_insp := (inspector_card != null and inspector_card.visible)
	if _bottom_dock != null:
		_bottom_dock.refresh(scope, board_view, is_insp)
