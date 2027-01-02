class_name BattleSettingsModal
extends ModalBase

# Compact in-battle menu focused on primary actions:
# BGM/SFX audio toggles, Shikigami Codex, and Return to Main Menu.

signal open_shrine_requested
signal open_codex_requested
signal restart_requested
signal return_menu_requested
signal toggle_debug_requested
signal meta_profile_changed

var _scope: BattleScope
var _lbl_title: Label
var _btn_close: Button
var _lbl_settings_map_info: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _btn_codex: Button
var _btn_menu: Button
var _confirm_return_menu: bool = false

func _ready() -> void:
	super._ready()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	refresh()

func _get_dim_color() -> Color:
	return Color(0.12, 0.10, 0.08, 0.58)

func _get_card_panel_style() -> StyleBox:
	return SumiTheme.make_scroll_panel_style(24.0, 0.98)

func _get_card_size_spec() -> Dictionary:
	return {
		"w_ratio": 0.46,
		"h_ratio": 0.52,
		"max_w": 440.0,
		"max_h": 320.0,
		"min_w": 280.0,
		"min_h": 220.0,
	}

func _get_pop_duration() -> float:
	return 0.14

func open_sheet(scope: BattleScope) -> void:
	_scope = scope
	_confirm_return_menu = false
	refresh(scope)
	_show_modal_card()

func close_overlay() -> void:
	_confirm_return_menu = false
	super.close_overlay()

func append_log(_msg: String) -> void:
	pass

func refresh(scope: BattleScope = null) -> void:
	if scope != null:
		_scope = scope
	App.initialize_if_needed()
	if _scope != null and _lbl_settings_map_info != null and _scope.state.map_data != null:
		var mode_txt := Enums.run_mode_name(_scope.state.run_mode)
		if _scope.state.map_data.is_random and _scope.state.map_data.map_seed > 0:
			_lbl_settings_map_info.text = App.l10n.t("settings.map_random_info", {
				"name": mode_txt,
				"seed": _scope.state.map_data.seed_code(),
				"mult": "%.2f" % _scope.state.map_data.magatama_multiplier,
			})
		else:
			_lbl_settings_map_info.text = "%s ｜ %s" % [mode_txt, _scope.state.map_data.display_name]

	if App.audio != null:
		if _btn_bgm != null:
			_btn_bgm.text = App.l10n.t("settings.bgm_off") if App.audio.bgm_muted else App.l10n.t("settings.bgm_on")
		if _btn_sfx != null:
			_btn_sfx.text = App.l10n.t("settings.sfx_off") if App.audio.muted else App.l10n.t("settings.sfx_on")

	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("settings.title")
	if _btn_close != null:
		_btn_close.text = App.l10n.t("common.resume")
	if _btn_codex != null:
		_btn_codex.text = App.l10n.t("settings.codex")
	if _btn_menu != null:
		if _confirm_return_menu:
			_btn_menu.text = App.l10n.t("settings.return_menu_confirm")
			SumiTheme.style_accent_button(_btn_menu, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		else:
			_btn_menu.text = App.l10n.t("settings.return_menu")
			_btn_menu.remove_theme_stylebox_override("normal")
			_btn_menu.remove_theme_stylebox_override("hover")
			_btn_menu.remove_theme_stylebox_override("pressed")
			_btn_menu.remove_theme_color_override("font_color")

func _build_card_content(root: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_title)

	_btn_close = Button.new()
	_btn_close.custom_minimum_size = Vector2(104, 44)
	SumiTheme.style_accent_button(_btn_close, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	_btn_close.pressed.connect(close_overlay)
	hdr.add_child(_btn_close)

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

	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 10)
	root.add_child(main_row)

	_btn_codex = Button.new()
	_btn_codex.custom_minimum_size = Vector2(0, 48)
	_btn_codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_codex, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	_btn_codex.pressed.connect(func():
		visible = false
		emit_signal("open_codex_requested")
	)
	main_row.add_child(_btn_codex)

	_btn_menu = Button.new()
	_btn_menu.custom_minimum_size = Vector2(0, 48)
	_btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_menu.pressed.connect(func():
		MobileUX.haptic_tap()
		if not _confirm_return_menu:
			_confirm_return_menu = true
			refresh()
			return
		_confirm_return_menu = false
		close_overlay()
		emit_signal("return_menu_requested")
	)
	main_row.add_child(_btn_menu)

	refresh()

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
