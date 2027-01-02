class_name BattleSettingsModal
extends ModalBase

signal open_shrine_requested
signal open_codex_requested
signal restart_requested
signal return_menu_requested
signal toggle_debug_requested
signal meta_profile_changed

var _scope: BattleScope
var _lbl_settings_map_info: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _btn_auto_wave: Button
var _lbl_log: RichTextLabel
var _btn_toggle_log: Button

func _get_dim_color() -> Color:
	return Color(0.12, 0.10, 0.08, 0.58)

func _get_card_panel_style() -> StyleBox:
	return SumiTheme.make_scroll_panel_style(24.0, 0.98)

func _get_card_size_spec() -> Dictionary:
	return {
		"w_ratio": 0.48,
		"h_ratio": 0.88,
		"max_w": 460.0,
		"max_h": 620.0,
		"min_w": 280.0,
		"min_h": 240.0,
	}

func _get_pop_duration() -> float:
	return 0.14

func open_sheet(scope: BattleScope) -> void:
	_scope = scope
	refresh(scope)
	_show_modal_card()

func append_log(msg: String) -> void:
	if _lbl_log != null:
		_lbl_log.append_text(msg + "\n")

func refresh(scope: BattleScope = null) -> void:
	if scope != null:
		_scope = scope
	App.initialize_if_needed()
	if _scope != null and _lbl_settings_map_info != null and _scope.state.map_data != null:
		var mode_txt := Enums.run_mode_name(_scope.state.run_mode)
		if _scope.state.map_data.is_random and _scope.state.map_data.map_seed > 0:
			_lbl_settings_map_info.text = "%s ｜ 種子碼 %s ｜ 勾玉倍率 ×%.2f" % [
				mode_txt,
				_scope.state.map_data.seed_code(),
				_scope.state.map_data.magatama_multiplier,
			]
		else:
			_lbl_settings_map_info.text = "%s ｜ %s" % [mode_txt, _scope.state.map_data.display_name]

	if App.audio != null:
		if _btn_bgm != null:
			_btn_bgm.text = "背景音樂：關" if App.audio.bgm_muted else "背景音樂：開"
		if _btn_sfx != null:
			_btn_sfx.text = "打擊音效：關" if App.audio.muted else "打擊音效：開"

	if _btn_auto_wave != null and _scope != null:
		_btn_auto_wave.text = "倒數:開" if _scope.state.auto_countdown_enabled else "倒數:關"

func _build_card_content(root: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	root.add_child(hdr)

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
	b_close.pressed.connect(close_overlay)
	hdr.add_child(b_close)

	root.add_child(HSeparator.new())

	_lbl_settings_map_info = Label.new()
	_lbl_settings_map_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_settings_map_info.add_theme_font_size_override("font_size", 14)
	_lbl_settings_map_info.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	root.add_child(_lbl_settings_map_info)

	var aud_row := HBoxContainer.new()
	aud_row.add_theme_constant_override("separation", 10)
	root.add_child(aud_row)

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

	_btn_auto_wave = Button.new()
	_btn_auto_wave.custom_minimum_size = Vector2(0, 48)
	_btn_auto_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_auto_wave.pressed.connect(_toggle_auto_countdown)
	root.add_child(_btn_auto_wave)

	var ov_row := HBoxContainer.new()
	ov_row.add_theme_constant_override("separation", 10)
	root.add_child(ov_row)

	var b_shrine := Button.new()
	b_shrine.text = "陰陽神龕"
	b_shrine.custom_minimum_size = Vector2(0, 48)
	b_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(b_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	b_shrine.pressed.connect(func():
		visible = false
		emit_signal("open_shrine_requested")
	)
	ov_row.add_child(b_shrine)

	var b_cod := Button.new()
	b_cod.text = "式神圖鑑"
	b_cod.custom_minimum_size = Vector2(0, 48)
	b_cod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cod.pressed.connect(func():
		visible = false
		emit_signal("open_codex_requested")
	)
	ov_row.add_child(b_cod)

	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 10)
	root.add_child(run_row)

	var b_restart := Button.new()
	b_restart.text = "重新開局"
	b_restart.custom_minimum_size = Vector2(0, 48)
	b_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_restart.pressed.connect(func():
		close_overlay()
		emit_signal("restart_requested")
	)
	run_row.add_child(b_restart)

	var b_menu := Button.new()
	b_menu.text = "返回主選單"
	b_menu.custom_minimum_size = Vector2(0, 48)
	b_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_menu.pressed.connect(func():
		close_overlay()
		emit_signal("return_menu_requested")
	)
	run_row.add_child(b_menu)

	var extra_row := HBoxContainer.new()
	extra_row.add_theme_constant_override("separation", 10)
	root.add_child(extra_row)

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
		close_overlay()
		emit_signal("toggle_debug_requested")
	)
	extra_row.add_child(b_dbg)

	_lbl_log = RichTextLabel.new()
	_lbl_log.custom_minimum_size = Vector2(0, 120)
	_lbl_log.scroll_following = true
	_lbl_log.visible = false
	root.add_child(_lbl_log)

func _toggle_bgm() -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service == null:
		return
	var currently_muted := App.audio.bgm_muted if App.audio != null else false
	App.meta_service.set_bgm_muted(not currently_muted)
	if _scope != null and _scope.state.meta_profile != null and App.meta_service.current_profile != null:
		_scope.state.meta_profile.bgm_muted = App.meta_service.current_profile.bgm_muted
	emit_signal("meta_profile_changed")
	refresh()

func _toggle_sfx() -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service == null:
		return
	var currently_muted := App.audio.muted if App.audio != null else false
	App.meta_service.set_sfx_muted(not currently_muted)
	if _scope != null and _scope.state.meta_profile != null and App.meta_service.current_profile != null:
		_scope.state.meta_profile.sfx_muted = App.meta_service.current_profile.sfx_muted
	emit_signal("meta_profile_changed")
	refresh()

func _toggle_auto_countdown() -> void:
	MobileUX.haptic_tap()
	if _scope != null:
		_scope.build_pick.toggle_auto_countdown()
	refresh()
