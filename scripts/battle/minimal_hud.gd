class_name MinimalHUD
extends Control

signal request_new_run
signal request_continue_endless
signal request_return_menu
signal meta_profile_changed

const RECIPE_PANEL_WIDTH: float = 224.0

var scope: BattleScope
var board_view: BoardView

# Safe area insets
var _safe_left: float = 0.0
var _safe_top: float = 0.0
var _safe_right: float = 0.0
var _safe_bottom: float = 0.0

# Top floating HUD (left status pill + right quick controls)
var _top_row: HBoxContainer
var _phase_chip: PanelContainer
var _lbl_phase_chip: Label
var _lbl_wave: Label
var _lbl_hp: Label
var _lbl_spirit: Label
var _lbl_magatama: Label
var _lbl_seed: Label
var btn_pause: Button
var btn_auto_wave: Button
var btn_speed: Button
var btn_codex: Button
var btn_settings: Button

# Contextual floating banners (top-center)
var _banner_stack: VBoxContainer
var tutorial_banner: PanelContainer
var lbl_tutorial_text: Label
var lbl_air_warning: PanelContainer
var lbl_air_warning_text: Label

# On-board floating placement confirm bubble
var place_bubble: PanelContainer
var _lbl_place_info: Label
var _btn_place_ok: Button
var _btn_place_cancel: Button
var _pending_cell: Vector2i = Vector2i(-1, -1)

# Bottom thumb dock container
var _bottom_host: VBoxContainer
var _action_dock: PanelContainer
var btn_upgrade_summon: Button
var btn_undo_candidate: Button
var btn_skip_wave: Button
var btn_remove_lantern: Button
var btn_clear_hl: Button
var btn_recenter: Button
var btn_endless: Button

# PICK phase horizontal Q-Chibi card dock
var _pick_dock: PanelContainer
var _pick_cards_row: HBoxContainer
var _btn_undo_pick: Button
var _btn_reroll: Button

# Selected Tower compact bottom inspector card
var inspector_card: PanelContainer
var insp_portrait_rect: TextureRect
var insp_kanji_fallback: Label
var lbl_insp_title: Label
var lbl_insp_stats: Label
var lbl_insp_desc: Label
var lbl_insp_perf: Label
var btn_insp_priority: Button
var btn_insp_infuse: Button
var btn_insp_craft: Button
var btn_insp_cancel: Button
var _insp_craft_recipe_id: String = ""
var _insp_tower_id: int = -1

# Persistent right-side recipe panel
var _recipe_panel: PanelContainer
var _recipe_scroll: ScrollContainer
var _box_recipes: VBoxContainer

# Settings / Pause Modal Sheet (hides audio, shrine, restart, menu, combat log, debug)
var _settings_modal: Control
var _settings_card: PanelContainer
var _lbl_settings_map_info: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _lbl_log: RichTextLabel
var _btn_toggle_log: Button

# Overlays & discreet Debug panel
var debug_panel: PanelContainer
var debug_opt_shikigami: OptionButton
var debug_opt_tier: OptionButton
var meta_overlay: MetaShrineOverlay
var codex_overlay: CodexOverlay
var result_overlay: ResultOverlay

var _active_highlight_recipe_id: String = ""
var _combat_ui_tick: float = 0.0
var _countdown_ui_tick: float = 0.0
var _last_shown_countdown_sec: int = -1
var _paused_by_modal: bool = false

func _ready() -> void:
	theme = SumiTheme.create_theme()
	_build_ui()

func _is_any_modal_open() -> bool:
	if _settings_modal != null and _settings_modal.visible:
		return true
	if meta_overlay != null and meta_overlay.visible:
		return true
	if codex_overlay != null and codex_overlay.visible:
		return true
	if result_overlay != null and result_overlay.visible:
		return true
	return false

func _process(delta: float) -> void:
	if scope == null:
		return
	scope.state.countdown_suspended = _is_any_modal_open()
	if scope.state.phase == Enums.RunPhase.COMBAT and _insp_tower_id != -1:
		_combat_ui_tick += delta
		if _combat_ui_tick >= 0.25:
			_combat_ui_tick = 0.0
			_refresh_inspector_card()
	elif (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK) and scope.state.auto_countdown_enabled:
		_countdown_ui_tick += delta
		if _countdown_ui_tick >= 0.15:
			_countdown_ui_tick = 0.0
			var sec: int = maxi(0, ceili(scope.state.build_countdown))
			if sec != _last_shown_countdown_sec:
				_last_shown_countdown_sec = sec
				_update_phase_chip_label()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		if debug_panel != null:
			debug_panel.visible = not debug_panel.visible

func bind(p_scope: BattleScope, p_board_view: BoardView) -> void:
	scope = p_scope
	board_view = p_board_view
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

	_build_top_floating_hud()
	_build_center_banners()
	_build_place_bubble()
	_build_bottom_thumb_dock()
	_build_recipe_panel()
	_build_settings_modal()
	_build_debug_panel()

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

func _build_top_floating_hud() -> void:
	_top_row = HBoxContainer.new()
	_top_row.anchor_left = 0.0
	_top_row.anchor_right = 1.0
	_top_row.anchor_top = 0.0
	_top_row.offset_left = 14.0
	_top_row.offset_top = 10.0
	_top_row.offset_right = -14.0
	_top_row.offset_bottom = 58.0
	_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_row.add_theme_constant_override("separation", 10)
	add_child(_top_row)

	# Top-Left Status Pill
	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INK_BORDER, 2, 12, 6))
	_top_row.add_child(status_pill)

	var st_row := HBoxContainer.new()
	st_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_row.add_theme_constant_override("separation", 12)
	status_pill.add_child(st_row)

	_phase_chip = PanelContainer.new()
	_phase_chip.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION.darkened(0.2), 1, 10, 6))
	st_row.add_child(_phase_chip)

	_lbl_phase_chip = Label.new()
	_lbl_phase_chip.add_theme_font_size_override("font_size", 14)
	_lbl_phase_chip.add_theme_color_override("font_color", Color("#FAF6EE"))
	_phase_chip.add_child(_lbl_phase_chip)

	_lbl_wave = Label.new()
	_lbl_wave.add_theme_font_size_override("font_size", 16)
	_lbl_wave.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	st_row.add_child(_lbl_wave)

	_lbl_hp = Label.new()
	_lbl_hp.add_theme_font_size_override("font_size", 16)
	_lbl_hp.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	st_row.add_child(_lbl_hp)

	_lbl_spirit = Label.new()
	_lbl_spirit.add_theme_font_size_override("font_size", 16)
	_lbl_spirit.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	st_row.add_child(_lbl_spirit)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 15)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	st_row.add_child(_lbl_magatama)

	_lbl_seed = Label.new()
	_lbl_seed.add_theme_font_size_override("font_size", 13)
	_lbl_seed.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_lbl_seed.visible = false
	st_row.add_child(_lbl_seed)

	# Flexible spacer
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_row.add_child(sp)

	# Top-Right Compact Controls
	btn_pause = Button.new()
	btn_pause.text = "暫停"
	btn_pause.custom_minimum_size = Vector2(68, 44)
	SumiTheme.style_pill_button(btn_pause)
	btn_pause.pressed.connect(func():
		MobileUX.haptic_tap()
		if scope != null:
			scope.combat.toggle_pause()
	)
	_top_row.add_child(btn_pause)

	btn_auto_wave = Button.new()
	btn_auto_wave.text = "倒數:開"
	btn_auto_wave.custom_minimum_size = Vector2(82, 44)
	SumiTheme.style_pill_button(btn_auto_wave)
	btn_auto_wave.pressed.connect(func():
		MobileUX.haptic_tap()
		if scope != null:
			scope.build_pick.toggle_auto_countdown()
	)
	_top_row.add_child(btn_auto_wave)

	btn_speed = Button.new()
	btn_speed.text = "1x"
	btn_speed.custom_minimum_size = Vector2(60, 44)
	SumiTheme.style_pill_button(btn_speed)
	btn_speed.pressed.connect(func():
		MobileUX.haptic_tap()
		if scope != null:
			scope.combat.cycle_battle_speed()
	)
	_top_row.add_child(btn_speed)

	btn_codex = Button.new()
	btn_codex.text = "圖鑑"
	btn_codex.custom_minimum_size = Vector2(68, 44)
	SumiTheme.style_pill_button(btn_codex)
	btn_codex.pressed.connect(func():
		MobileUX.haptic_tap()
		_open_codex()
	)
	_top_row.add_child(btn_codex)

	btn_settings = Button.new()
	btn_settings.text = "選單"
	btn_settings.custom_minimum_size = Vector2(68, 44)
	SumiTheme.style_pill_button(btn_settings)
	btn_settings.pressed.connect(_open_settings_modal)
	_top_row.add_child(btn_settings)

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

	# 3-step onboarding banner (first run only)
	tutorial_banner = PanelContainer.new()
	tutorial_banner.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.99, 0.96, 0.89, 0.96), SumiTheme.COL_GOLD, 2, 16, 8))
	tutorial_banner.visible = false
	_banner_stack.add_child(tutorial_banner)

	var tut_row := HBoxContainer.new()
	tut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tut_row.add_theme_constant_override("separation", 10)
	tutorial_banner.add_child(tut_row)

	lbl_tutorial_text = Label.new()
	lbl_tutorial_text.add_theme_font_size_override("font_size", 15)
	lbl_tutorial_text.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	lbl_tutorial_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_row.add_child(lbl_tutorial_text)

	var btn_dismiss_tut := Button.new()
	btn_dismiss_tut.text = "知道了"
	btn_dismiss_tut.custom_minimum_size = Vector2(74, 36)
	btn_dismiss_tut.pressed.connect(_dismiss_tutorial)
	tut_row.add_child(btn_dismiss_tut)

	# Air-wave forecast pill
	lbl_air_warning = PanelContainer.new()
	lbl_air_warning.add_theme_stylebox_override("panel", SumiTheme.make_pill(Color(0.89, 0.93, 0.97, 0.95), SumiTheme.COL_INDIGO, 2, 16, 7))
	lbl_air_warning.visible = false
	_banner_stack.add_child(lbl_air_warning)

	lbl_air_warning_text = Label.new()
	lbl_air_warning_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_air_warning_text.add_theme_font_size_override("font_size", 15)
	lbl_air_warning_text.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	lbl_air_warning.add_child(lbl_air_warning_text)

func _build_place_bubble() -> void:
	# Floating on-board confirmation bubble anchored right next to the tapped cell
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
	_btn_place_ok.text = "✓ 落子"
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

func _build_bottom_thumb_dock() -> void:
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

	# 2. Tower Inspector Bottom Sheet (compact horizontal card)
	var insp_center := CenterContainer.new()
	insp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_host.add_child(insp_center)
	_build_inspector_card(insp_center)

	# 3. PICK Phase Horizontal Q-Chibi Card Dock
	var pick_center := CenterContainer.new()
	pick_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_host.add_child(pick_center)

	_pick_dock = PanelContainer.new()
	_pick_dock.add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_GOLD, 2, 18, 10, 10))
	_pick_dock.visible = false
	pick_center.add_child(_pick_dock)

	var pick_outer := HBoxContainer.new()
	pick_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	pick_outer.add_theme_constant_override("separation", 10)
	_pick_dock.add_child(pick_outer)

	_pick_cards_row = HBoxContainer.new()
	_pick_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pick_cards_row.add_theme_constant_override("separation", 8)
	pick_outer.add_child(_pick_cards_row)

	_btn_undo_pick = Button.new()
	_btn_undo_pick.text = "取消\n重放"
	_btn_undo_pick.custom_minimum_size = Vector2(72, 72)
	_btn_undo_pick.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.clear_pending()
			board_view.select_tower(-1)
		if scope != null:
			scope.build_pick.cancel_last_candidate()
	)
	pick_outer.add_child(_btn_undo_pick)

	_btn_reroll = Button.new()
	_btn_reroll.text = "改命\n重抽"
	_btn_reroll.custom_minimum_size = Vector2(88, 72)
	SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 12)
	_btn_reroll.pressed.connect(func():
		MobileUX.haptic_confirm()
		if scope != null:
			scope.build_pick.reroll_candidates()
	)
	pick_outer.add_child(_btn_reroll)

	# 4. Standard Bottom Action Pill Bar (BUILD / COMBAT / VICTORY)
	var act_center := CenterContainer.new()
	act_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_host.add_child(act_center)

	_action_dock = PanelContainer.new()
	_action_dock.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INK_BORDER, 2, 12, 6))
	act_center.add_child(_action_dock)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	_action_dock.add_child(act_row)

	btn_upgrade_summon = Button.new()
	btn_upgrade_summon.custom_minimum_size = Vector2(160, 46)
	btn_upgrade_summon.pressed.connect(func():
		MobileUX.haptic_confirm()
		if scope != null:
			scope.economy.upgrade_summon_array()
	)
	act_row.add_child(btn_upgrade_summon)

	btn_undo_candidate = Button.new()
	btn_undo_candidate.text = "取消落子"
	btn_undo_candidate.custom_minimum_size = Vector2(104, 46)
	btn_undo_candidate.visible = false
	btn_undo_candidate.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.clear_pending()
			board_view.select_tower(-1)
		if scope != null:
			scope.build_pick.cancel_last_candidate()
	)
	act_row.add_child(btn_undo_candidate)

	btn_skip_wave = Button.new()
	btn_skip_wave.text = "開戰 +◆32"
	btn_skip_wave.custom_minimum_size = Vector2(126, 46)
	SumiTheme.style_accent_button(btn_skip_wave, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 12)
	btn_skip_wave.pressed.connect(func():
		MobileUX.haptic_confirm()
		if board_view != null:
			board_view.clear_pending()
		if scope != null:
			scope.build_pick.start_wave_early(false)
	)
	act_row.add_child(btn_skip_wave)

	btn_remove_lantern = Button.new()
	btn_remove_lantern.text = "拆石燈(15)"
	btn_remove_lantern.custom_minimum_size = Vector2(118, 46)
	btn_remove_lantern.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null and scope != null and scope.state.phase != Enums.RunPhase.COMBAT:
			board_view.remove_lantern_mode = not board_view.remove_lantern_mode
			board_view.queue_redraw()
			refresh_ui()
	)
	act_row.add_child(btn_remove_lantern)

	btn_recenter = Button.new()
	btn_recenter.text = "置中"
	btn_recenter.custom_minimum_size = Vector2(72, 46)
	btn_recenter.visible = false
	btn_recenter.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.reset_view()
	)
	act_row.add_child(btn_recenter)

	btn_endless = Button.new()
	btn_endless.text = "無盡模式 (W21+)"
	btn_endless.custom_minimum_size = Vector2(160, 46)
	btn_endless.visible = false
	SumiTheme.style_accent_button(btn_endless, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
	btn_endless.pressed.connect(func():
		MobileUX.haptic_confirm()
		emit_signal("request_continue_endless")
	)
	act_row.add_child(btn_endless)

func _build_inspector_card(parent: Control) -> void:
	inspector_card = PanelContainer.new()
	inspector_card.custom_minimum_size = Vector2(640, 0)
	inspector_card.add_theme_stylebox_override("panel", SumiTheme.make_card(Color(0.99, 0.97, 0.93, 0.97), SumiTheme.COL_VERMILION, 2, 16, 10, 10))
	inspector_card.visible = false
	parent.add_child(inspector_card)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	inspector_card.add_child(h)

	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(58, 58)
	portrait_box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), SumiTheme.COL_INK_BORDER, 2, 29, 3))
	h.add_child(portrait_box)

	insp_portrait_rect = TextureRect.new()
	insp_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_portrait_rect.visible = false
	portrait_box.add_child(insp_portrait_rect)

	insp_kanji_fallback = Label.new()
	insp_kanji_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	insp_kanji_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	insp_kanji_fallback.add_theme_font_size_override("font_size", 22)
	portrait_box.add_child(insp_kanji_fallback)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 2)
	h.add_child(info_v)

	lbl_insp_title = Label.new()
	lbl_insp_title.add_theme_font_size_override("font_size", 16)
	lbl_insp_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	info_v.add_child(lbl_insp_title)

	lbl_insp_stats = Label.new()
	lbl_insp_stats.add_theme_font_size_override("font_size", 14)
	info_v.add_child(lbl_insp_stats)

	lbl_insp_desc = Label.new()
	lbl_insp_desc.add_theme_font_size_override("font_size", 13)
	lbl_insp_desc.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	info_v.add_child(lbl_insp_desc)

	lbl_insp_perf = Label.new()
	lbl_insp_perf.add_theme_font_size_override("font_size", 13)
	lbl_insp_perf.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	info_v.add_child(lbl_insp_perf)

	var btn_col := HBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 8)
	h.add_child(btn_col)

	btn_insp_priority = Button.new()
	btn_insp_priority.custom_minimum_size = Vector2(104, 46)
	btn_insp_priority.pressed.connect(func():
		MobileUX.haptic_tap()
		if scope != null and _insp_tower_id != -1:
			scope.economy.cycle_tower_target_priority(_insp_tower_id)
	)
	btn_col.add_child(btn_insp_priority)

	btn_insp_infuse = Button.new()
	btn_insp_infuse.custom_minimum_size = Vector2(112, 46)
	btn_insp_infuse.pressed.connect(func():
		MobileUX.haptic_confirm()
		if scope != null and _insp_tower_id != -1:
			scope.economy.infuse_tower(_insp_tower_id)
	)
	btn_col.add_child(btn_insp_infuse)

	btn_insp_craft = Button.new()
	btn_insp_craft.custom_minimum_size = Vector2(124, 46)
	btn_insp_craft.visible = false
	SumiTheme.style_accent_button(btn_insp_craft, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_craft.pressed.connect(func():
		MobileUX.haptic_heavy()
		if scope != null and not _insp_craft_recipe_id.is_empty():
			scope.economy.synthesize_recipe(_insp_craft_recipe_id, _insp_tower_id)
	)
	btn_col.add_child(btn_insp_craft)

	btn_insp_cancel = Button.new()
	btn_insp_cancel.text = "取消重放"
	btn_insp_cancel.custom_minimum_size = Vector2(108, 46)
	btn_insp_cancel.visible = false
	SumiTheme.style_accent_button(btn_insp_cancel, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_cancel.pressed.connect(func():
		MobileUX.haptic_tap()
		if scope != null and _insp_tower_id != -1:
			var tid: int = _insp_tower_id
			if board_view != null:
				board_view.select_tower(-1)
			scope.build_pick.cancel_candidate(tid)
	)
	btn_col.add_child(btn_insp_cancel)

	var b_x := Button.new()
	b_x.text = "×"
	b_x.custom_minimum_size = Vector2(46, 46)
	b_x.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.select_tower(-1)
	)
	btn_col.add_child(b_x)

func _build_recipe_panel() -> void:
	_recipe_panel = PanelContainer.new()
	_recipe_panel.anchor_left = 1.0
	_recipe_panel.anchor_right = 1.0
	_recipe_panel.anchor_top = 0.0
	_recipe_panel.anchor_bottom = 1.0
	_recipe_panel.offset_left = -(RECIPE_PANEL_WIDTH + 10.0)
	_recipe_panel.offset_right = -10.0
	_recipe_panel.offset_top = 64.0
	_recipe_panel.offset_bottom = -100.0
	_recipe_panel.add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_VERMILION, 2, 14, 10, 8))
	add_child(_recipe_panel)

	var rec_v := VBoxContainer.new()
	rec_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_theme_constant_override("separation", 8)
	_recipe_panel.add_child(rec_v)

	var rec_hdr := HBoxContainer.new()
	rec_hdr.add_theme_constant_override("separation", 6)
	rec_v.add_child(rec_hdr)

	var rec_title := Label.new()
	rec_title.text = "【百鬼結印】"
	rec_title.add_theme_font_size_override("font_size", 15)
	rec_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	rec_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_hdr.add_child(rec_title)

	btn_clear_hl = Button.new()
	btn_clear_hl.text = "取消標示"
	btn_clear_hl.custom_minimum_size = Vector2(78, 34)
	btn_clear_hl.add_theme_font_size_override("font_size", 13)
	btn_clear_hl.visible = false
	btn_clear_hl.pressed.connect(_clear_recipe_highlight)
	rec_hdr.add_child(btn_clear_hl)

	_recipe_scroll = ScrollContainer.new()
	_recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_recipe_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_child(_recipe_scroll)

	_box_recipes = VBoxContainer.new()
	_box_recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box_recipes.add_theme_constant_override("separation", 6)
	_recipe_scroll.add_child(_box_recipes)

func _build_settings_modal() -> void:
	_settings_modal = Control.new()
	_settings_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_modal.visible = false
	add_child(_settings_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.12, 0.10, 0.08, 0.58)
	MobileUX.bind_backdrop_close(dim, _close_settings_modal)
	_settings_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_modal.add_child(center)

	_settings_card = PanelContainer.new()
	_settings_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_card.custom_minimum_size = Vector2(460, 0)
	_settings_card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(24.0, 0.98))
	center.add_child(_settings_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_settings_card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	var title := Label.new()
	title.text = "【結界選單】"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var b_close := Button.new()
	b_close.text = "繼續遊戲"
	b_close.custom_minimum_size = Vector2(104, 44)
	SumiTheme.style_accent_button(b_close, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	b_close.pressed.connect(_close_settings_modal)
	hdr.add_child(b_close)

	v.add_child(HSeparator.new())

	_lbl_settings_map_info = Label.new()
	_lbl_settings_map_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_settings_map_info.add_theme_font_size_override("font_size", 14)
	_lbl_settings_map_info.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	v.add_child(_lbl_settings_map_info)

	# Audio row
	var aud_row := HBoxContainer.new()
	aud_row.add_theme_constant_override("separation", 10)
	v.add_child(aud_row)

	_btn_bgm = Button.new()
	_btn_bgm.custom_minimum_size = Vector2(0, 48)
	_btn_bgm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_bgm.pressed.connect(_toggle_bgm)
	aud_row.add_child(_btn_bgm)

	_btn_sfx = Button.new()
	_btn_sfx.custom_minimum_size = Vector2(0, 48)
	_btn_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sfx.pressed.connect(_toggle_sfx)
	aud_row.add_child(_btn_sfx)

	# Quick overlays row
	var ov_row := HBoxContainer.new()
	ov_row.add_theme_constant_override("separation", 10)
	v.add_child(ov_row)

	var b_shrine := Button.new()
	b_shrine.text = "陰陽神龕"
	b_shrine.custom_minimum_size = Vector2(0, 48)
	b_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(b_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	b_shrine.pressed.connect(func():
		_pause_for_modals()
		_open_meta_shrine()
		_settings_modal.visible = false
		_sync_modal_pause()
	)
	ov_row.add_child(b_shrine)

	var b_cod := Button.new()
	b_cod.text = "式神圖鑑"
	b_cod.custom_minimum_size = Vector2(0, 48)
	b_cod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cod.pressed.connect(func():
		_pause_for_modals()
		_open_codex()
		_settings_modal.visible = false
		_sync_modal_pause()
	)
	ov_row.add_child(b_cod)

	# Run actions row
	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 10)
	v.add_child(run_row)

	var b_restart := Button.new()
	b_restart.text = "重新開局"
	b_restart.custom_minimum_size = Vector2(0, 48)
	b_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_restart.pressed.connect(func():
		_close_settings_modal()
		emit_signal("request_new_run")
	)
	run_row.add_child(b_restart)

	var b_menu := Button.new()
	b_menu.text = "返回主選單"
	b_menu.custom_minimum_size = Vector2(0, 48)
	b_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_menu.pressed.connect(func():
		_close_settings_modal()
		emit_signal("request_return_menu")
	)
	run_row.add_child(b_menu)

	# Secondary row: Combat log + discreet Debug toggle
	var extra_row := HBoxContainer.new()
	extra_row.add_theme_constant_override("separation", 10)
	v.add_child(extra_row)

	_btn_toggle_log = Button.new()
	_btn_toggle_log.text = "戰鬥紀錄 ▶"
	_btn_toggle_log.custom_minimum_size = Vector2(0, 40)
	_btn_toggle_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_toggle_log.pressed.connect(func():
		_lbl_log.visible = not _lbl_log.visible
		_btn_toggle_log.text = "戰鬥紀錄 ▼" if _lbl_log.visible else "戰鬥紀錄 ▶"
	)
	extra_row.add_child(_btn_toggle_log)

	var b_dbg := Button.new()
	b_dbg.text = "Debug"
	b_dbg.custom_minimum_size = Vector2(96, 40)
	b_dbg.pressed.connect(func():
		_close_settings_modal()
		debug_panel.visible = not debug_panel.visible
	)
	extra_row.add_child(b_dbg)

	_lbl_log = RichTextLabel.new()
	_lbl_log.custom_minimum_size = Vector2(0, 120)
	_lbl_log.scroll_following = true
	_lbl_log.visible = false
	v.add_child(_lbl_log)

func _build_debug_panel() -> void:
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(16, 68)
	debug_panel.custom_minimum_size = Vector2(300, 0)
	debug_panel.visible = false
	add_child(debug_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	debug_panel.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := Label.new()
	title.text = "Debug 測試面板 (F1)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var b_close := Button.new()
	b_close.text = "×"
	b_close.pressed.connect(func(): debug_panel.visible = false)
	hdr.add_child(b_close)

	var r1 := HBoxContainer.new()
	v.add_child(r1)
	var b_sp := Button.new()
	b_sp.text = "+500 靈力"
	b_sp.pressed.connect(func():
		if scope != null:
			scope.state.spirit += 500
			scope.events.emit_signal("state_changed")
	)
	r1.add_child(b_sp)

	var b_mg := Button.new()
	b_mg.text = "+500 勾玉"
	b_mg.pressed.connect(func():
		if scope != null and scope.state.meta_profile != null:
			scope.state.meta_profile.magatama += 500
			emit_signal("meta_profile_changed")
			refresh_ui()
	)
	r1.add_child(b_mg)

	var r2 := HBoxContainer.new()
	v.add_child(r2)
	for w_jump in [7, 10, 20]:
		var bw := Button.new()
		bw.text = "跳W%d" % w_jump
		bw.pressed.connect(func():
			if scope != null:
				scope.combat.debug_jump_to_wave(w_jump)
		)
		r2.add_child(bw)

	var r3 := HBoxContainer.new()
	v.add_child(r3)
	debug_opt_shikigami = OptionButton.new()
	for sid in GameDatabase.base_shikigami_ids:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[sid]
		debug_opt_shikigami.add_item(sd.display_name)
	r3.add_child(debug_opt_shikigami)

	debug_opt_tier = OptionButton.new()
	for t in [Enums.Tier.PAPER, Enums.Tier.VERMILION, Enums.Tier.GOLD, Enums.Tier.DIVINE]:
		debug_opt_tier.add_item(Enums.tier_name(t))
	r3.add_child(debug_opt_tier)

	var b_force := Button.new()
	b_force.text = "指定下次抽卡"
	b_force.pressed.connect(func():
		if scope != null:
			var sid := GameDatabase.base_shikigami_ids[debug_opt_shikigami.selected]
			var tier := debug_opt_tier.selected
			scope.draw.enqueue_forced_draw(sid, tier)
			_append_log("[Debug] 已預約下次抽卡：%s(%s)" % [GameDatabase.shikigami_by_id[sid].display_name, Enums.tier_name(tier)])
	)
	v.add_child(b_force)

	var b_block_test := Button.new()
	b_block_test.text = "測試異常堵路兜底"
	b_block_test.pressed.connect(func():
		if scope != null:
			var sp := scope.state.map_data.spawn_cell
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				scope.build_pick.force_block_cell_for_debug(sp + offset)
			scope.build_pick.ensure_path_or_break_blockers()
	)
	v.add_child(b_block_test)

func apply_safe_area_insets(left_i: float, top_i: float, right_i: float, bottom_i: float) -> void:
	_safe_left = left_i
	_safe_top = top_i
	_safe_right = right_i
	_safe_bottom = bottom_i
	if _top_row != null:
		_top_row.offset_left = 14.0 + left_i
		_top_row.offset_top = 10.0 + top_i
		_top_row.offset_right = -14.0 - right_i
		_top_row.offset_bottom = 58.0 + top_i
	if _banner_stack != null:
		_banner_stack.offset_top = 64.0 + top_i
	if _bottom_host != null:
		_bottom_host.offset_left = 14.0 + left_i
		_bottom_host.offset_right = -14.0 - right_i - RECIPE_PANEL_WIDTH - 8.0
		_bottom_host.offset_bottom = -10.0 - bottom_i
	if _recipe_panel != null:
		_recipe_panel.offset_left = -(RECIPE_PANEL_WIDTH + 10.0 + right_i)
		_recipe_panel.offset_right = -10.0 - right_i
		_recipe_panel.offset_top = 64.0 + top_i
		_recipe_panel.offset_bottom = -100.0 - bottom_i
	if debug_panel != null:
		debug_panel.position = Vector2(16.0 + left_i, 68.0 + top_i)
	_reposition_place_bubble()

func close_top_overlay_if_any() -> bool:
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

func _open_settings_modal() -> void:
	MobileUX.haptic_tap()
	if SoundManager != null:
		SoundManager.play("tap")
	_pause_for_modals()
	_settings_modal.visible = true
	MobileUX.pop_in(_settings_card, 0.14)

func _close_settings_modal() -> void:
	MobileUX.haptic_tap()
	MobileUX.restore_pop_visuals(_settings_card)
	_settings_modal.visible = false
	_sync_modal_pause()

func _open_meta_shrine() -> void:
	_pause_for_modals()
	if scope != null and scope.state.meta_profile != null:
		meta_overlay.open(scope.state.meta_profile)
	else:
		meta_overlay.open(SaveManager.current_profile)

func _open_codex() -> void:
	_pause_for_modals()
	if scope != null and scope.state.meta_profile != null:
		codex_overlay.open(scope.state.meta_profile, scope)
	else:
		codex_overlay.open(SaveManager.current_profile, scope)

func _toggle_bgm() -> void:
	MobileUX.haptic_tap()
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_bgm_mute()
	if scope != null and scope.state.meta_profile != null:
		scope.state.meta_profile.bgm_muted = is_muted
		emit_signal("meta_profile_changed")
	refresh_ui()

func _toggle_sfx() -> void:
	MobileUX.haptic_tap()
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_mute()
	if scope != null and scope.state.meta_profile != null:
		scope.state.meta_profile.sfx_muted = is_muted
		emit_signal("meta_profile_changed")
	refresh_ui()

func _on_highlight_recipe_requested(recipe_id: String, tower_ids: Array[int]) -> void:
	_active_highlight_recipe_id = recipe_id
	if board_view != null:
		board_view.set_highlighted_recipe_towers(tower_ids)
	btn_clear_hl.visible = not tower_ids.is_empty()

func _clear_recipe_highlight() -> void:
	MobileUX.haptic_tap()
	_active_highlight_recipe_id = ""
	if board_view != null:
		board_view.clear_recipe_highlights()
	btn_clear_hl.visible = false

func _on_tower_selected(instance_id: int) -> void:
	var was_open := (_insp_tower_id != -1)
	_insp_tower_id = instance_id
	_refresh_inspector_card()
	if _insp_tower_id != -1 and not was_open:
		MobileUX.pop_in(inspector_card, 0.14)

func _refresh_inspector_card() -> void:
	if scope == null or _insp_tower_id == -1:
		inspector_card.visible = false
		_sync_bottom_dock_visibility()
		return
	var t := scope.state.get_tower_by_id(_insp_tower_id)
	if t == null:
		_insp_tower_id = -1
		inspector_card.visible = false
		_sync_bottom_dock_visibility()
		return
	var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	if sd == null:
		inspector_card.visible = false
		_sync_bottom_dock_visibility()
		return

	inspector_card.visible = true
	var portrait := ArtRegistry.get_shikigami_portrait(t.shikigami_id) if ArtRegistry != null else null
	if portrait != null:
		insp_portrait_rect.texture = portrait
		insp_portrait_rect.visible = true
		insp_kanji_fallback.visible = false
	else:
		insp_portrait_rect.visible = false
		insp_kanji_fallback.visible = true
		insp_kanji_fallback.text = sd.kanji_seal
		insp_kanji_fallback.add_theme_color_override("font_color", sd.ink_color)

	var dmg: float = scope.economy.get_tower_effective_damage(t)
	var dps: float = scope.economy.get_tower_effective_dps(t)
	var inf_tag: String = "・注靈+%d" % t.infuse_level if t.infuse_level > 0 else ""
	var cand_tag: String = "・候選" if t.is_candidate else ""
	lbl_insp_title.text = "【%s】%s（%s%s%s）" % [sd.kanji_seal, sd.display_name, Enums.tier_name(t.tier), inf_tag, cand_tag]
	lbl_insp_stats.text = "攻 %.0f  ｜  速 %.2f/s  ｜  DPS %.0f  ｜  程 %.1f" % [dmg, sd.attack_speed, dps, sd.attack_range]
	lbl_insp_desc.text = "%s（%s）" % [sd.description, Enums.target_mode_name(sd.target_mode)]
	lbl_insp_perf.text = "本回合候選，可點「取消重放」改放其他位置" if t.is_candidate else "總傷 %.0f  ｜  擊破 %d" % [t.total_damage_dealt, t.kills]
	btn_insp_priority.visible = not t.is_candidate
	btn_insp_priority.text = "索敵：%s" % Enums.target_priority_name(t.target_priority)
	if btn_insp_cancel != null:
		btn_insp_cancel.visible = t.is_candidate and scope.build_pick.can_cancel_candidate(t.instance_id)

	if btn_insp_infuse != null:
		var inf_cost: int = GameDatabase.get_tower_infuse_cost(t.infuse_level)
		var can_inf: bool = scope.economy.can_infuse_tower(t.instance_id)
		btn_insp_infuse.visible = not t.is_candidate
		btn_insp_infuse.text = "注靈+%d ◆%d" % [t.infuse_level + 1, inf_cost]
		btn_insp_infuse.disabled = not can_inf
		if can_inf:
			SumiTheme.style_accent_button(btn_insp_infuse, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
		else:
			btn_insp_infuse.remove_theme_stylebox_override("normal")
			btn_insp_infuse.remove_theme_stylebox_override("hover")
			btn_insp_infuse.remove_theme_stylebox_override("pressed")
			btn_insp_infuse.remove_theme_color_override("font_color")

	_insp_craft_recipe_id = ""
	var eval := scope.economy.evaluate_current_recipes()
	for entry in eval["craftable"]:
		if entry["matched_ids"].has(t.instance_id):
			_insp_craft_recipe_id = entry["recipe"].id
			var bonus_lv: int = int(entry.get("total_infuse_bonus", 0))
			var b_suffix: String = " (+%d)" % bonus_lv if bonus_lv > 0 else ""
			btn_insp_craft.text = "★ 結印 %s%s" % [entry["recipe"].display_name, b_suffix]
			break
	btn_insp_craft.visible = not _insp_craft_recipe_id.is_empty()
	_sync_bottom_dock_visibility()

func _on_pending_cell_changed(cell: Vector2i, preview_info: Dictionary) -> void:
	_pending_cell = cell
	if cell.x < 0:
		place_bubble.visible = false
		return
	var valid := bool(preview_info.get("valid", false))
	place_bubble.visible = true
	_btn_place_ok.visible = valid
	if valid:
		var d: int = int(preview_info.get("delta_steps", 0))
		if d > 0:
			_lbl_place_info.text = "路徑 +%d 步" % d
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_JADE)
		elif d < 0:
			_lbl_place_info.text = "路徑 %d 步" % d
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		else:
			_lbl_place_info.text = "步數不變"
			_lbl_place_info.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	else:
		_lbl_place_info.text = str(preview_info.get("reason", "不可落子"))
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
	# Prefer floating cleanly above the tapped cell; flip below if near the top HUD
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
	if btn_recenter != null:
		btn_recenter.visible = zoom_val > 1.05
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

func _append_log(msg: String) -> void:
	if _lbl_log != null:
		_lbl_log.append_text(msg + "\n")

func _sync_bottom_dock_visibility() -> void:
	if scope == null:
		return
	var is_pick := (scope.state.phase == Enums.RunPhase.PICK)
	var is_insp := (inspector_card != null and inspector_card.visible)
	if _pick_dock != null:
		_pick_dock.visible = is_pick and not is_insp
	if _action_dock != null:
		_action_dock.visible = not is_pick and not is_insp

func _update_phase_chip_label() -> void:
	if scope == null or _lbl_phase_chip == null or _phase_chip == null:
		return
	var cands := scope.state.get_candidates()
	var chip_col := SumiTheme.COL_VERMILION
	var sec: int = maxi(0, ceili(scope.state.build_countdown))
	match scope.state.phase:
		Enums.RunPhase.BUILD:
			_lbl_phase_chip.text = (
				"佈陣 %d/4 (%ds)" % [cands.size(), sec]
				if scope.state.auto_countdown_enabled
				else "佈陣 %d/4" % cands.size()
			)
			chip_col = SumiTheme.COL_VERMILION if (scope.state.auto_countdown_enabled and sec <= 5) else SumiTheme.COL_INDIGO
		Enums.RunPhase.PICK:
			_lbl_phase_chip.text = (
				"五選一 (%ds)" % sec
				if scope.state.auto_countdown_enabled
				else "五選一"
			)
			chip_col = SumiTheme.COL_VERMILION if (scope.state.auto_countdown_enabled and sec <= 5) else SumiTheme.COL_GOLD
		Enums.RunPhase.COMBAT:
			_lbl_phase_chip.text = "暫停中" if scope.state.is_paused else "夜行中"
			chip_col = SumiTheme.COL_VERMILION
		Enums.RunPhase.VICTORY:
			_lbl_phase_chip.text = "大捷"
			chip_col = SumiTheme.COL_GOLD
		Enums.RunPhase.DEFEAT:
			_lbl_phase_chip.text = "結界碎"
			chip_col = SumiTheme.COL_INK_MUTED
	_phase_chip.add_theme_stylebox_override("panel", SumiTheme.make_box(chip_col, chip_col.darkened(0.2), 1, 10, 6))

func refresh_ui() -> void:
	if scope == null or scope.state.map_data == null:
		return

	var mag := scope.state.meta_profile.magatama if scope.state.meta_profile != null else 0
	var cands := scope.state.get_candidates()

	# Top-left status pill
	var wave_str := "W%d 無盡" % scope.state.wave_number if scope.state.endless_mode else "W%d/%d" % [scope.state.wave_number, GameDatabase.STANDARD_MAX_WAVE]
	_lbl_wave.text = wave_str
	_lbl_hp.text = "♥ %d" % scope.state.shrine_hp
	_lbl_spirit.text = "◆ %d" % scope.state.spirit
	_lbl_magatama.text = "◇ %d" % mag

	if _lbl_seed != null:
		if scope.state.map_data.is_random and scope.state.map_data.map_seed > 0:
			_lbl_seed.visible = true
			_lbl_seed.text = "%s ×%.2f" % [scope.state.map_data.seed_code(), scope.state.map_data.magatama_multiplier]
		else:
			_lbl_seed.visible = false

	if _lbl_settings_map_info != null:
		var mode_txt := Enums.run_mode_name(scope.state.run_mode)
		if scope.state.map_data.is_random and scope.state.map_data.map_seed > 0:
			_lbl_settings_map_info.text = "%s ｜ 種子碼 %s ｜ 勾玉倍率 ×%.2f" % [
				mode_txt,
				scope.state.map_data.seed_code(),
				scope.state.map_data.magatama_multiplier,
			]
		else:
			_lbl_settings_map_info.text = "%s ｜ %s" % [mode_txt, scope.state.map_data.display_name]

	_last_shown_countdown_sec = maxi(0, ceili(scope.state.build_countdown))
	_update_phase_chip_label()

	# Top-right controls
	btn_speed.text = "%dx" % int(scope.state.battle_speed)
	var is_combat := (scope.state.phase == Enums.RunPhase.COMBAT)
	btn_pause.visible = is_combat
	btn_pause.text = "繼續" if scope.state.is_paused else "暫停"
	if scope.state.is_paused and is_combat:
		SumiTheme.style_pill_button(btn_pause, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION.darkened(0.2), Color("#FAF6EE"))
	else:
		SumiTheme.style_pill_button(btn_pause)

	if btn_auto_wave != null:
		btn_auto_wave.text = "倒數:開" if scope.state.auto_countdown_enabled else "倒數:關"
		if scope.state.auto_countdown_enabled:
			SumiTheme.style_pill_button(btn_auto_wave, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.darkened(0.2), Color("#FAF6EE"))
		else:
			SumiTheme.style_pill_button(btn_auto_wave)

	if SoundManager != null:
		_btn_bgm.text = "背景音樂：關" if SoundManager.bgm_muted else "背景音樂：開"
		_btn_sfx.text = "打擊音效：關" if SoundManager.muted else "打擊音效：開"

	# Refresh recipe highlight if active
	if not _active_highlight_recipe_id.is_empty():
		var ids := scope.economy.get_recipe_matching_tower_ids(_active_highlight_recipe_id)
		if board_view != null:
			board_view.set_highlighted_recipe_towers(ids)
		btn_clear_hl.visible = not ids.is_empty()
		if ids.is_empty():
			_active_highlight_recipe_id = ""

	# Onboarding banner (Wave 1 only)
	var show_tut := (
		scope.state.meta_profile != null
		and not scope.state.meta_profile.tutorial_completed
		and scope.state.wave_number == 1
		and (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK or scope.state.phase == Enums.RunPhase.COMBAT)
	)
	tutorial_banner.visible = show_tut
	if show_tut:
		match scope.state.phase:
			Enums.RunPhase.BUILD:
				lbl_tutorial_text.text = "【引導 1/3】點空格預覽路徑，點浮動「✓ 落子」或連點兩下放滿 4 隻！"
			Enums.RunPhase.PICK:
				lbl_tutorial_text.text = "【引導 2/3】點下方卡片保留 1 隻式神（2 同可直合），其餘化為石燈！"
			Enums.RunPhase.COMBAT:
				lbl_tutorial_text.text = "【引導 3/3】點式神可調索敵與單塔注靈，底部可升結界陣加傷或結印大妖怪！"

	# Air-wave forecast pill
	var upcoming := scope.combat.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK):
		lbl_air_warning_text.text = "空軍預警：第 %d 波「%s」將無視石燈直線飛越！" % [upcoming.wave_number, upcoming.enemy_name]
		lbl_air_warning.visible = true
	else:
		lbl_air_warning.visible = false

	# Bottom action dock controls (Global Barrier Array: infinite scaling global damage aura)
	var up_cost := GameDatabase.get_summon_upgrade_cost(scope.state.summon_level)
	var cur_aura_pct: int = int(roundf((GameDatabase.get_barrier_damage_multiplier(scope.state.summon_level) - 1.0) * 100.0))
	btn_upgrade_summon.text = "升陣 Lv.%d (+%d%%) ◆%d" % [scope.state.summon_level, cur_aura_pct, up_cost]
	btn_upgrade_summon.disabled = scope.state.spirit < up_cost or scope.state.phase == Enums.RunPhase.VICTORY or scope.state.phase == Enums.RunPhase.DEFEAT

	if btn_undo_candidate != null:
		btn_undo_candidate.visible = (scope.state.phase == Enums.RunPhase.BUILD and not cands.is_empty())

	if btn_skip_wave != null:
		btn_skip_wave.visible = (scope.state.phase == Enums.RunPhase.BUILD)
		var comp: int = scope.build_pick.get_skip_build_compensation()
		btn_skip_wave.text = "開戰 +◆%d" % comp if comp > 0 else "直接開戰"

	btn_remove_lantern.visible = not is_combat and scope.state.phase != Enums.RunPhase.VICTORY and scope.state.phase != Enums.RunPhase.DEFEAT
	btn_remove_lantern.disabled = scope.state.spirit < GameDatabase.LANTERN_REMOVE_COST
	if board_view != null and board_view.remove_lantern_mode:
		btn_remove_lantern.text = "取消拆燈"
		SumiTheme.style_accent_button(btn_remove_lantern, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	else:
		btn_remove_lantern.text = "拆石燈(15)"
		btn_remove_lantern.remove_theme_stylebox_override("normal")
		btn_remove_lantern.remove_theme_stylebox_override("hover")
		btn_remove_lantern.remove_theme_stylebox_override("pressed")
		btn_remove_lantern.remove_theme_color_override("font_color")

	btn_endless.visible = (scope.state.phase == Enums.RunPhase.VICTORY)

	# Build PICK phase Q-Chibi card dock
	_rebuild_pick_cards(cands)

	# Refresh the persistent right-side recipe panel
	_rebuild_recipe_panel()

	_refresh_inspector_card()
	_sync_bottom_dock_visibility()

func _rebuild_pick_cards(cands: Array[TowerInstance]) -> void:
	for c in _pick_cards_row.get_children():
		_pick_cards_row.remove_child(c)
		c.queue_free()
	if scope == null or scope.state.phase != Enums.RunPhase.PICK:
		return

	if scope.state.rerolls_remaining > 0:
		_btn_reroll.text = "改命\n(%d次)" % scope.state.rerolls_remaining
		_btn_reroll.disabled = false
		SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 12)
	else:
		var sp_cost: int = scope.build_pick.get_next_reroll_spirit_cost()
		var can_sp_reroll: bool = scope.build_pick.can_reroll_candidates()
		_btn_reroll.text = "靈力重抽\n◆%d" % sp_cost
		_btn_reroll.disabled = not can_sp_reroll
		if can_sp_reroll:
			SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08), Color("#FAF6EE"), 12)
		else:
			_btn_reroll.remove_theme_stylebox_override("normal")
			_btn_reroll.remove_theme_stylebox_override("hover")
			_btn_reroll.remove_theme_stylebox_override("pressed")
			_btn_reroll.remove_theme_color_override("font_color")

	# Same-round merge cards first (highlighted in gold!)
	var merges := SynthesisService.get_same_round_merge_options(cands)
	for m in merges:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[m["shikigami_id"]]
		var to_tier: int = int(m["to_tier"])
		var target_id: int = int(m["matching_ids"][0])
		var steps: int = int(m["upgrade_steps"])
		var badge_txt := "4同跳2階" if steps == 2 else "2同升1階"
		var card_btn := _make_shikigami_card_button(
			sd,
			to_tier,
			"★ %s" % badge_txt,
			SumiTheme.COL_GOLD,
			func():
				MobileUX.haptic_heavy()
				scope.build_pick.same_round_merge(target_id, steps)
		)
		_pick_cards_row.add_child(card_btn)

	# Individual candidate Q-Chibi cards
	for cand in cands:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[cand.shikigami_id]
		var cid: int = cand.instance_id
		var card_btn := _make_shikigami_card_button(
			sd,
			cand.tier,
			Enums.tier_name(cand.tier),
			Enums.tier_color(cand.tier),
			func():
				MobileUX.haptic_confirm()
				scope.build_pick.keep_candidate(cid)
		)
		_pick_cards_row.add_child(card_btn)

func _make_shikigami_card_button(sd: ShikigamiData, tier: int, sub_label: String, border_col: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(138, 72)
	btn.add_theme_stylebox_override("normal", SumiTheme.make_card(Color("#FDF9F0"), border_col, 2, 12, 6, 4))
	btn.add_theme_stylebox_override("hover", SumiTheme.make_card(Color("#F6ECD9"), SumiTheme.COL_VERMILION, 3, 12, 6, 5))
	btn.add_theme_stylebox_override("pressed", SumiTheme.make_card(Color("#EAD9BC"), SumiTheme.COL_VERMILION, 3, 12, 6, 1))
	btn.pressed.connect(on_press)

	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6.0
	h.offset_right = -6.0
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	btn.add_child(h)

	var portrait := ArtRegistry.get_shikigami_portrait(sd.id) if ArtRegistry != null else null
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.custom_minimum_size = Vector2(46, 46)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tr)
	else:
		var kl := Label.new()
		kl.text = sd.kanji_seal
		kl.add_theme_font_size_override("font_size", 22)
		kl.add_theme_color_override("font_color", sd.ink_color)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(kl)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 1)
	h.add_child(tv)

	var nl := Label.new()
	nl.text = sd.display_name
	nl.add_theme_font_size_override("font_size", 15)
	nl.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(nl)

	var sl := Label.new()
	sl.text = sub_label
	sl.add_theme_font_size_override("font_size", 12)
	sl.add_theme_color_override("font_color", Enums.tier_color(tier).darkened(0.1))
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(sl)

	return btn

func _clear_recipe_list() -> void:
	if _box_recipes == null:
		return
	for c in _box_recipes.get_children():
		_box_recipes.remove_child(c)
		c.queue_free()

func _recipe_ingredient_status(recipe: RecipeData) -> String:
	var matched_ids: Array[int] = []
	if scope != null:
		matched_ids = scope.economy.get_recipe_matching_tower_ids(recipe.id)
	var used_check: Array[int] = []
	var parts: PackedStringArray = []
	for ing in recipe.ingredients:
		var sid: String = ing["shikigami_id"]
		var tier: int = int(ing["tier"])
		var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
		var sname := sd.display_name if sd != null else sid
		var has_it := false
		if scope != null:
			for tid in matched_ids:
				if used_check.has(tid):
					continue
				var tw := scope.state.get_tower_by_id(tid)
				if tw != null and tw.shikigami_id == sid and tw.tier >= tier:
					has_it = true
					used_check.append(tid)
					break
		var mark := "✓" if has_it else "○"
		parts.append("%s%s" % [mark, sname])
	return " ".join(parts)

func _rebuild_recipe_panel() -> void:
	_clear_recipe_list()
	if scope == null:
		return
	var eval := scope.economy.evaluate_current_recipes()
	var shown_ids: Dictionary = {}

	for entry in eval["craftable"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		_box_recipes.add_child(card)

		var bonus_lv: int = int(entry.get("total_infuse_bonus", 0))
		var b := Button.new()
		b.text = (
			"★ 結印 %s（+%d）" % [r.display_name, bonus_lv]
			if bonus_lv > 0
			else "★ 結印 %s" % r.display_name
		)
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SumiTheme.style_accent_button(b, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		b.pressed.connect(func():
			MobileUX.haptic_heavy()
			scope.economy.synthesize_recipe(r.id)
		)
		card.add_child(b)

		var b_hl := Button.new()
		b_hl.text = "定位"
		b_hl.custom_minimum_size = Vector2(0, 34)
		b_hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_hl.add_theme_font_size_override("font_size", 13)
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_hl.pressed.connect(func():
			MobileUX.haptic_tap()
			_on_highlight_recipe_requested(r.id, ids)
		)
		card.add_child(b_hl)

	for entry in eval["missing_one"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		var miss: Dictionary = entry["missing_ingredient"]
		var m_sd: ShikigamiData = GameDatabase.shikigami_by_id[miss["shikigami_id"]]
		var b_m := Button.new()
		b_m.text = "○ %s\n差：%s・%s+" % [r.display_name, m_sd.display_name, Enums.tier_name(int(miss["tier"]))]
		b_m.custom_minimum_size = Vector2(0, 52)
		b_m.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_m.add_theme_font_size_override("font_size", 13)
		b_m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_m.pressed.connect(func():
			MobileUX.haptic_tap()
			_on_highlight_recipe_requested(r.id, ids)
		)
		_box_recipes.add_child(b_m)

	var unlocked: Array[String] = (
		scope.state.meta_profile.unlocked_recipes
		if scope.state.meta_profile != null
		else GameDatabase.get_default_unlocked_recipe_ids()
	)
	for recipe in GameDatabase.recipes_ordered:
		if shown_ids.has(recipe.id):
			continue
		if not unlocked.has(recipe.id):
			continue
		var rest_recipe: RecipeData = recipe
		var b_rest := Button.new()
		b_rest.text = "%s\n%s" % [rest_recipe.display_name, _recipe_ingredient_status(rest_recipe)]
		b_rest.custom_minimum_size = Vector2(0, 52)
		b_rest.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_rest.add_theme_font_size_override("font_size", 12)
		b_rest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var rest_ids: Array[int] = scope.economy.get_recipe_matching_tower_ids(rest_recipe.id)
		b_rest.pressed.connect(func():
			MobileUX.haptic_tap()
			_on_highlight_recipe_requested(rest_recipe.id, rest_ids)
		)
		_box_recipes.add_child(b_rest)

	if _box_recipes.get_child_count() == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "尚無已解鎖配方（可點右上「圖鑑」查看）"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		_box_recipes.add_child(empty_lbl)
