class_name BattleSettingsModal
extends ModalBase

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
var _btn_auto_wave: Button
var _lbl_language: Label
var _lang_buttons: Dictionary = {}
var _btn_shrine: Button
var _btn_codex: Button
var _btn_restart: Button
var _btn_menu: Button
var _lbl_log: RichTextLabel
var _btn_toggle_log: Button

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

	if _btn_auto_wave != null and _scope != null:
		_btn_auto_wave.text = App.l10n.t("hud.countdown_on") if _scope.state.auto_countdown_enabled else App.l10n.t("hud.countdown_off")

	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("settings.title")
	if _btn_close != null:
		_btn_close.text = App.l10n.t("common.resume")
	if _lbl_language != null:
		_lbl_language.text = App.l10n.t("settings.language_label")
	if _btn_shrine != null:
		_btn_shrine.text = App.l10n.t("settings.shrine")
	if _btn_codex != null:
		_btn_codex.text = App.l10n.t("settings.codex")
	if _btn_restart != null:
		_btn_restart.text = App.l10n.t("settings.restart")
	if _btn_menu != null:
		_btn_menu.text = App.l10n.t("settings.return_menu")
	if _btn_toggle_log != null and _lbl_log != null:
		_btn_toggle_log.text = App.l10n.t("settings.log_hide") if _lbl_log.visible else App.l10n.t("settings.log_show")
	_refresh_language_buttons()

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

	_btn_auto_wave = Button.new()
	_btn_auto_wave.custom_minimum_size = Vector2(0, 48)
	_btn_auto_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_auto_wave.pressed.connect(_toggle_auto_countdown)
	root.add_child(_btn_auto_wave)

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 6)
	root.add_child(lang_row)

	_lbl_language = Label.new()
	_lbl_language.add_theme_font_size_override("font_size", 14)
	_lbl_language.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	lang_row.add_child(_lbl_language)

	_lang_buttons.clear()
	for code in L10nService.SUPPORTED_LOCALES:
		var b_lang := Button.new()
		b_lang.text = L10nService.get_locale_short_label(code)
		b_lang.custom_minimum_size = Vector2(0, 40)
		b_lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_lang.add_theme_font_size_override("font_size", 13)
		var locale_code: String = code
		b_lang.pressed.connect(func():
			_set_locale(locale_code)
		)
		lang_row.add_child(b_lang)
		_lang_buttons[code] = b_lang

	var ov_row := HBoxContainer.new()
	ov_row.add_theme_constant_override("separation", 10)
	root.add_child(ov_row)

	_btn_shrine = Button.new()
	_btn_shrine.custom_minimum_size = Vector2(0, 48)
	_btn_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	_btn_shrine.pressed.connect(func():
		visible = false
		emit_signal("open_shrine_requested")
	)
	ov_row.add_child(_btn_shrine)

	_btn_codex = Button.new()
	_btn_codex.custom_minimum_size = Vector2(0, 48)
	_btn_codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_codex.pressed.connect(func():
		visible = false
		emit_signal("open_codex_requested")
	)
	ov_row.add_child(_btn_codex)

	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 10)
	root.add_child(run_row)

	_btn_restart = Button.new()
	_btn_restart.custom_minimum_size = Vector2(0, 48)
	_btn_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_restart.pressed.connect(func():
		close_overlay()
		emit_signal("restart_requested")
	)
	run_row.add_child(_btn_restart)

	_btn_menu = Button.new()
	_btn_menu.custom_minimum_size = Vector2(0, 48)
	_btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_menu.pressed.connect(func():
		close_overlay()
		emit_signal("return_menu_requested")
	)
	run_row.add_child(_btn_menu)

	var extra_row := HBoxContainer.new()
	extra_row.add_theme_constant_override("separation", 10)
	root.add_child(extra_row)

	_btn_toggle_log = Button.new()
	_btn_toggle_log.custom_minimum_size = Vector2(0, 40)
	_btn_toggle_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_toggle_log.pressed.connect(func():
		_lbl_log.visible = not _lbl_log.visible
		_btn_toggle_log.text = App.l10n.t("settings.log_hide") if _lbl_log.visible else App.l10n.t("settings.log_show")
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
	refresh()

func _set_locale(code: String) -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service != null:
		App.meta_service.set_locale(code)
	refresh()

func _refresh_language_buttons() -> void:
	if App == null or App.l10n == null:
		return
	for code in _lang_buttons.keys():
		var btn: Button = _lang_buttons[code]
		if btn == null:
			continue
		btn.text = L10nService.get_locale_short_label(str(code))
		if str(code) == App.l10n.current_locale:
			SumiTheme.style_accent_button(btn, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")
			btn.remove_theme_stylebox_override("pressed")
			btn.remove_theme_stylebox_override("focus")
			btn.remove_theme_color_override("font_color")
			btn.remove_theme_color_override("font_hover_color")
			btn.remove_theme_color_override("font_pressed_color")
			btn.remove_theme_color_override("font_focus_color")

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
