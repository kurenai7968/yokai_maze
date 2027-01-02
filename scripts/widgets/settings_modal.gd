class_name SettingsModal
extends ModalBase

# Shared main-menu Settings modal (audio toggles + 5-language selector).

signal settings_changed

var _lbl_title: Label
var _btn_close: Button
var _btn_bgm: Button
var _btn_sfx: Button
var _lbl_language: Label
var _lang_buttons: Dictionary = {}  # locale_code -> Button

func _ready() -> void:
	super._ready()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	refresh()

func _get_dim_color() -> Color:
	return Color(0.12, 0.10, 0.08, 0.56)

func _get_card_panel_style() -> StyleBox:
	return SumiTheme.make_scroll_panel_style(24.0, 0.98)

func _get_card_size_spec() -> Dictionary:
	return {
		"w_ratio": 0.56,
		"h_ratio": 0.58,
		"max_w": 520.0,
		"max_h": 360.0,
		"min_w": 300.0,
		"min_h": 240.0,
	}

func _get_pop_duration() -> float:
	return 0.14

func open() -> void:
	App.initialize_if_needed()
	refresh()
	_show_modal_card()

func _build_card_content(root: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_title)

	_btn_close = Button.new()
	_btn_close.custom_minimum_size = Vector2(96, 44)
	_btn_close.pressed.connect(close_overlay)
	hdr.add_child(_btn_close)

	root.add_child(HSeparator.new())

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

	_lbl_language = Label.new()
	_lbl_language.add_theme_font_size_override("font_size", 15)
	_lbl_language.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	root.add_child(_lbl_language)

	var lang_grid := GridContainer.new()
	lang_grid.columns = 3
	lang_grid.add_theme_constant_override("h_separation", 8)
	lang_grid.add_theme_constant_override("v_separation", 8)
	root.add_child(lang_grid)

	_lang_buttons.clear()
	for code in L10nService.SUPPORTED_LOCALES:
		var b_lang := Button.new()
		b_lang.text = L10nService.get_locale_label(code)
		b_lang.custom_minimum_size = Vector2(0, 44)
		b_lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_lang.add_theme_font_size_override("font_size", 14)
		var locale_code: String = code
		b_lang.pressed.connect(func():
			_set_locale(locale_code)
		)
		lang_grid.add_child(b_lang)
		_lang_buttons[code] = b_lang

	refresh()

func refresh() -> void:
	App.initialize_if_needed()
	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("menu.settings_title")
	if _btn_close != null:
		_btn_close.text = App.l10n.t("common.close")
	if App.audio != null:
		if _btn_bgm != null:
			_btn_bgm.text = App.l10n.t("settings.bgm_off") if App.audio.bgm_muted else App.l10n.t("settings.bgm_on")
		if _btn_sfx != null:
			_btn_sfx.text = App.l10n.t("settings.sfx_off") if App.audio.muted else App.l10n.t("settings.sfx_on")
	if _lbl_language != null:
		_lbl_language.text = App.l10n.t("settings.language_label")
	_refresh_language_buttons()

func _refresh_language_buttons() -> void:
	if App == null or App.l10n == null:
		return
	for code in _lang_buttons.keys():
		var btn: Button = _lang_buttons[code]
		if btn == null:
			continue
		btn.text = L10nService.get_locale_label(str(code))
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

func _set_locale(code: String) -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service != null:
		App.meta_service.set_locale(code)
	emit_signal("settings_changed")
	refresh()

func _toggle_bgm() -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service != null and App.audio != null:
		App.meta_service.set_bgm_muted(not App.audio.bgm_muted)
	emit_signal("settings_changed")
	refresh()

func _toggle_sfx() -> void:
	MobileUX.haptic_tap()
	App.initialize_if_needed()
	if App.meta_service != null and App.audio != null:
		App.meta_service.set_sfx_muted(not App.audio.muted)
	emit_signal("settings_changed")
	refresh()
