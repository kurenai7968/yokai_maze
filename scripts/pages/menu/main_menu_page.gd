extends Control

var selected_run_mode: int = Enums.RunMode.STANDARD

var _root_margin: MarginContainer
var _lbl_magatama: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _btn_lang: Button
var _btn_continue: Button
var _btn_start: Button
var _btn_shrine: Button
var _btn_codex: Button
var _btn_back: Button
var _btn_enter: Button
var _lbl_title: Label
var _lbl_sub: Label
var _lbl_mode_header: Label
var _lbl_talisman_hint: Label

# Direct 3-mode selector lives on Page 2
var _mode_buttons: Dictionary = {}  # Enums.RunMode -> Button
var _lbl_mode_info: Label

var _lobby_page: Control
var _mode_page: Control
var _on_mode_page: bool = false

var _meta_overlay: MetaShrineOverlay
var _codex_overlay: CodexOverlay

func _ready() -> void:
	App.initialize_if_needed()
	App.meta_service.load_or_create_profile()
	theme = SumiTheme.create_theme()
	selected_run_mode = App.router.pending_run_mode
	if selected_run_mode == Enums.RunMode.ENDLESS and not _is_endless_unlocked():
		selected_run_mode = Enums.RunMode.STANDARD
	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_show_lobby_page()
	_refresh_ui()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	_refresh_localized_texts()
	_refresh_ui()

func _refresh_localized_texts() -> void:
	App.initialize_if_needed()
	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("app.title")
		SumiTheme.apply_display_font(_lbl_title, 30)
	if _lbl_sub != null:
		_lbl_sub.text = App.l10n.t("app.subtitle")
	if _btn_start != null:
		_btn_start.text = App.l10n.t("menu.start_game")
	if _btn_shrine != null:
		_btn_shrine.text = App.l10n.t("menu.shrine_btn")
	if _btn_codex != null:
		_btn_codex.text = App.l10n.t("menu.codex_btn")
	if _btn_back != null:
		_btn_back.text = App.l10n.t("menu.back")
	if _lbl_mode_header != null:
		_lbl_mode_header.text = App.l10n.t("menu.select_mode_header")
	if _btn_enter != null:
		_btn_enter.text = App.l10n.t("menu.enter_barrier")
	if _btn_lang != null and App.l10n != null:
		_btn_lang.text = L10nService.get_locale_short_label(App.l10n.current_locale)
	if _meta_overlay != null and _meta_overlay.visible:
		_meta_overlay.refresh()
	if _codex_overlay != null and _codex_overlay.visible:
		_codex_overlay.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _codex_overlay != null and _codex_overlay.visible:
			_codex_overlay.close_overlay()
		elif _meta_overlay != null and _meta_overlay.visible:
			_meta_overlay.close_overlay()
		elif _on_mode_page:
			_show_lobby_page()

func _apply_safe_area() -> void:
	SafeAreaHelper.apply_to_margin_container(_root_margin, get_viewport(), 22, 16, 22, 18)
	_fit_menu_cards()

func _fit_menu_cards() -> void:
	var vp := get_viewport().get_visible_rect().size
	var card_w: float = minf(vp.x * 0.86, 520.0)
	card_w = maxf(card_w, 280.0)
	if _lobby_page != null:
		_lobby_page.custom_minimum_size = Vector2(card_w, 0)
	if _mode_page != null:
		_mode_page.custom_minimum_size = Vector2(card_w, 0)

func _is_endless_unlocked() -> bool:
	var prof := App.save_repo.current_profile
	return prof != null and prof.has_cleared_any()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Full-bleed Sumi-e Torii landscape backdrop
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var menu_art := App.asset_repo.get_menu_bg() if App != null and App.asset_repo != null else null
	if menu_art != null:
		bg.texture = menu_art
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:
		bg.texture = App.asset_repo.get_washi_texture() if App != null and App.asset_repo != null else null
		bg.stretch_mode = TextureRect.STRETCH_TILE
	add_child(bg)

	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_root_margin.add_child(root)

	# Top floating status pills (currency left, audio pills right)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	root.add_child(top_row)

	var currency_pill := PanelContainer.new()
	currency_pill.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INK_BORDER, 2, 14, 7))
	top_row.add_child(currency_pill)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 16)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.2))
	currency_pill.add_child(_lbl_magatama)

	var spacer_top := Control.new()
	spacer_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer_top)

	_btn_bgm = Button.new()
	_btn_bgm.custom_minimum_size = Vector2(96, 44)
	SumiTheme.style_pill_button(_btn_bgm)
	_btn_bgm.pressed.connect(_toggle_bgm)
	top_row.add_child(_btn_bgm)

	_btn_sfx = Button.new()
	_btn_sfx.custom_minimum_size = Vector2(96, 44)
	SumiTheme.style_pill_button(_btn_sfx)
	_btn_sfx.pressed.connect(_toggle_sfx)
	top_row.add_child(_btn_sfx)

	_btn_lang = Button.new()
	_btn_lang.custom_minimum_size = Vector2(78, 44)
	SumiTheme.style_pill_button(_btn_lang)
	_btn_lang.pressed.connect(_cycle_locale)
	top_row.add_child(_btn_lang)

	var center_hero := CenterContainer.new()
	center_hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(center_hero)

	_lobby_page = _build_lobby_card()
	center_hero.add_child(_lobby_page)

	_mode_page = _build_mode_card()
	_mode_page.visible = false
	center_hero.add_child(_mode_page)

	_meta_overlay = MetaShrineOverlay.new()
	_meta_overlay.meta_profile_changed.connect(func():
		App.save_repo.save_profile()
		_refresh_ui()
	)
	add_child(_meta_overlay)

	_codex_overlay = CodexOverlay.new()
	_codex_overlay.meta_profile_changed.connect(func():
		App.save_repo.save_profile()
		_refresh_ui()
	)
	add_child(_codex_overlay)

func _build_lobby_card() -> PanelContainer:
	var menu_card := PanelContainer.new()
	menu_card.custom_minimum_size = Vector2(520, 0)
	menu_card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(24.0, 0.90))

	var menu_vbox := VBoxContainer.new()
	menu_vbox.add_theme_constant_override("separation", 10)
	menu_card.add_child(menu_vbox)

	var brand_row := HBoxContainer.new()
	brand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_row.add_theme_constant_override("separation", 14)
	menu_vbox.add_child(brand_row)

	var crest_tex := App.asset_repo.get_title_crest() if App != null and App.asset_repo != null else null
	if crest_tex != null:
		var crest := TextureRect.new()
		crest.texture = crest_tex
		crest.custom_minimum_size = Vector2(66, 66)
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand_row.add_child(crest)

	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_row.add_child(title_box)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 30)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	SumiTheme.apply_display_font(_lbl_title, 30)
	title_box.add_child(_lbl_title)

	_lbl_sub = Label.new()
	_lbl_sub.add_theme_font_size_override("font_size", 14)
	_lbl_sub.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_lbl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(_lbl_sub)

	menu_vbox.add_child(HSeparator.new())

	_btn_start = Button.new()
	_btn_start.custom_minimum_size = Vector2(0, 54)
	_btn_start.add_theme_font_size_override("font_size", 20)
	SumiTheme.style_accent_button(_btn_start, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 14)
	_btn_start.pressed.connect(_on_start_pressed)
	menu_vbox.add_child(_btn_start)

	_btn_continue = Button.new()
	_btn_continue.custom_minimum_size = Vector2(0, 48)
	_btn_continue.add_theme_font_size_override("font_size", 16)
	_btn_continue.pressed.connect(_on_continue_pressed)
	menu_vbox.add_child(_btn_continue)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	menu_vbox.add_child(sub_row)

	_btn_shrine = Button.new()
	_btn_shrine.custom_minimum_size = Vector2(0, 58)
	_btn_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shrine.add_theme_font_size_override("font_size", 15)
	SumiTheme.style_accent_button(_btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 14)
	_btn_shrine.pressed.connect(func():
		MobileUX.haptic_tap()
		App.audio.play("tap")
		_meta_overlay.open(App.save_repo.current_profile)
	)
	sub_row.add_child(_btn_shrine)

	_btn_codex = Button.new()
	_btn_codex.custom_minimum_size = Vector2(0, 58)
	_btn_codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_codex.add_theme_font_size_override("font_size", 15)
	_btn_codex.pressed.connect(func():
		MobileUX.haptic_tap()
		App.audio.play("tap")
		_codex_overlay.open(App.save_repo.current_profile, null)
	)
	sub_row.add_child(_btn_codex)

	_lbl_talisman_hint = Label.new()
	_lbl_talisman_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_talisman_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_talisman_hint.add_theme_font_size_override("font_size", 13)
	_lbl_talisman_hint.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	menu_vbox.add_child(_lbl_talisman_hint)

	return menu_card

func _build_mode_card() -> PanelContainer:
	var mode_card := PanelContainer.new()
	mode_card.custom_minimum_size = Vector2(520, 0)
	mode_card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(24.0, 0.90))

	var mode_vbox := VBoxContainer.new()
	mode_vbox.add_theme_constant_override("separation", 10)
	mode_card.add_child(mode_vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	mode_vbox.add_child(hdr)

	_btn_back = Button.new()
	_btn_back.custom_minimum_size = Vector2(96, 44)
	_btn_back.pressed.connect(_on_back_to_lobby_pressed)
	hdr.add_child(_btn_back)

	_lbl_mode_header = Label.new()
	_lbl_mode_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_mode_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_mode_header.add_theme_font_size_override("font_size", 22)
	_lbl_mode_header.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	hdr.add_child(_lbl_mode_header)

	var hdr_pad := Control.new()
	hdr_pad.custom_minimum_size = Vector2(96, 0)
	hdr.add_child(hdr_pad)

	mode_vbox.add_child(HSeparator.new())

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	mode_vbox.add_child(mode_row)

	for mode_id in [Enums.RunMode.STANDARD, Enums.RunMode.RANDOM, Enums.RunMode.ENDLESS]:
		var b_mode := Button.new()
		b_mode.custom_minimum_size = Vector2(0, 50)
		b_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_mode.add_theme_font_size_override("font_size", 15)
		b_mode.pressed.connect(func(): _select_mode(mode_id))
		mode_row.add_child(b_mode)
		_mode_buttons[mode_id] = b_mode

	_lbl_mode_info = Label.new()
	_lbl_mode_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_mode_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_mode_info.add_theme_font_size_override("font_size", 14)
	_lbl_mode_info.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	mode_vbox.add_child(_lbl_mode_info)

	_btn_enter = Button.new()
	_btn_enter.custom_minimum_size = Vector2(0, 54)
	_btn_enter.add_theme_font_size_override("font_size", 20)
	SumiTheme.style_accent_button(_btn_enter, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 14)
	_btn_enter.pressed.connect(_on_enter_barrier_pressed)
	mode_vbox.add_child(_btn_enter)

	return mode_card

func _show_lobby_page() -> void:
	_on_mode_page = false
	if _mode_page != null:
		MobileUX.restore_pop_visuals(_mode_page)
		_mode_page.visible = false
	if _lobby_page != null:
		_lobby_page.visible = true

func _show_mode_page() -> void:
	_on_mode_page = true
	if _lobby_page != null:
		_lobby_page.visible = false
	if _mode_page != null:
		_mode_page.visible = true
		MobileUX.pop_in(_mode_page, 0.16)
	_refresh_mode_selector()

func _on_start_pressed() -> void:
	MobileUX.haptic_tap()
	App.audio.play("tap")
	_show_mode_page()

func _on_back_to_lobby_pressed() -> void:
	MobileUX.haptic_tap()
	App.audio.play("tap")
	_show_lobby_page()

func _select_mode(mode_id: int) -> void:
	if mode_id == Enums.RunMode.ENDLESS and not _is_endless_unlocked():
		MobileUX.haptic_error()
		App.audio.play("invalid")
		return
	selected_run_mode = mode_id
	MobileUX.haptic_tap()
	App.audio.play("tap")
	_refresh_mode_selector()

func _refresh_mode_selector() -> void:
	var prof := App.save_repo.current_profile
	var endless_ok := _is_endless_unlocked()
	if selected_run_mode == Enums.RunMode.ENDLESS and not endless_ok:
		selected_run_mode = Enums.RunMode.STANDARD

	for mode_id in [Enums.RunMode.STANDARD, Enums.RunMode.RANDOM, Enums.RunMode.ENDLESS]:
		var btn: Button = _mode_buttons.get(mode_id)
		if btn == null:
			continue
		var is_sel: bool = (mode_id == selected_run_mode)
		match mode_id:
			Enums.RunMode.STANDARD:
				btn.text = App.l10n.t("menu.mode_standard_btn")
				btn.disabled = false
			Enums.RunMode.RANDOM:
				btn.text = App.l10n.t("menu.mode_random_btn")
				btn.disabled = false
			Enums.RunMode.ENDLESS:
				btn.text = App.l10n.t("menu.mode_endless_btn") if endless_ok else App.l10n.t("menu.mode_endless_locked")
				btn.disabled = not endless_ok

		if is_sel:
			var accent := SumiTheme.COL_VERMILION
			if mode_id == Enums.RunMode.RANDOM:
				accent = SumiTheme.COL_GOLD
			elif mode_id == Enums.RunMode.ENDLESS:
				accent = SumiTheme.COL_INDIGO
			SumiTheme.style_accent_button(btn, accent, accent.lightened(0.08), Color("#FAF6EE"), 12)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")
			btn.remove_theme_stylebox_override("pressed")
			btn.remove_theme_color_override("font_color")

	if _lbl_mode_info != null:
		match selected_run_mode:
			Enums.RunMode.STANDARD:
				var rec := prof.get_map_record("shrine_courtyard") if prof != null else {"best_wave": 0, "cleared": false}
				var best_w := int(rec["best_wave"])
				var stamp := prof.get_map_stamp("shrine_courtyard") if prof != null else ""
				var stamp_txt := "【%s】" % stamp if not stamp.is_empty() else ""
				_lbl_mode_info.text = App.l10n.t("menu.mode_standard_info", {
					"stamp": stamp_txt,
					"best": ("W%d" % best_w) if best_w > 0 else App.l10n.t("common.unattempted"),
				})
			Enums.RunMode.RANDOM:
				var rec_r := prof.get_map_record("random") if prof != null else {"best_wave": 0, "cleared": false}
				var best_r := int(rec_r["best_wave"])
				_lbl_mode_info.text = App.l10n.t("menu.mode_random_info", {
					"best": ("W%d" % best_r) if best_r > 0 else App.l10n.t("common.unattempted"),
				})
			Enums.RunMode.ENDLESS:
				var rec_e := prof.get_map_record("endless") if prof != null else {"best_wave": 0, "cleared": false}
				var best_e := int(rec_e["best_wave"])
				_lbl_mode_info.text = App.l10n.t("menu.mode_endless_info", {
					"best": ("W%d" % best_e) if best_e > 0 else App.l10n.t("common.unattempted"),
				})

func _refresh_ui() -> void:
	_refresh_localized_texts()
	var prof := App.save_repo.current_profile
	if prof != null:
		_lbl_magatama.text = App.l10n.t("menu.status_bar", {
			"magatama": prof.magatama,
			"rerolls": prof.get_max_rerolls(),
			"equipped": prof.equipped_talismans.size(),
			"slots": prof.talisman_slot_count,
		})
		var tal_names: PackedStringArray = []
		for sid in prof.equipped_talismans:
			var sd: ShikigamiData = App.data_repo.shikigami_by_id.get(sid)
			tal_names.append(sd.display_name if sd != null else sid)
		var tal_txt := App.l10n.t("common.list_sep").join(tal_names) if not tal_names.is_empty() else App.l10n.t("menu.talisman_none")
		_lbl_talisman_hint.text = App.l10n.t("menu.talisman_hint", {"list": tal_txt})

	_refresh_mode_selector()

	if App != null and App.audio != null:
		_btn_bgm.text = App.l10n.t("common.bgm_off") if App.audio.bgm_muted else App.l10n.t("common.bgm_on")
		_btn_sfx.text = App.l10n.t("common.sfx_off") if App.audio.muted else App.l10n.t("common.sfx_on")
		App.audio.set_combat_intensity(false)
		App.audio.ensure_bgm_playing()

	var snap_info := App.save_repo.get_snapshot_summary()
	if bool(snap_info.get("exists", false)):
		var w_txt := "W%d%s" % [
			int(snap_info["wave_number"]),
			App.l10n.t("menu.endless_tag") if bool(snap_info["endless_mode"]) else "",
		]
		_btn_continue.text = App.l10n.t("menu.continue_with_info", {
			"map": str(snap_info["map_name"]),
			"wave": w_txt,
		})
		_btn_continue.disabled = false
		SumiTheme.style_accent_button(_btn_continue, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08), Color("#FAF6EE"), 14)
	else:
		_btn_continue.text = App.l10n.t("menu.continue_empty")
		_btn_continue.disabled = true
		_btn_continue.remove_theme_stylebox_override("normal")
		_btn_continue.remove_theme_stylebox_override("hover")
		_btn_continue.remove_theme_stylebox_override("pressed")
		_btn_continue.remove_theme_color_override("font_color")

func _cycle_locale() -> void:
	MobileUX.haptic_tap()
	App.audio.play("tap")
	var locales: Array[String] = L10nService.SUPPORTED_LOCALES
	var idx: int = locales.find(App.l10n.current_locale)
	var next_code: String = locales[(idx + 1) % locales.size()]
	App.meta_service.set_locale(next_code)
	_refresh_localized_texts()
	_refresh_ui()

func _toggle_bgm() -> void:
	MobileUX.haptic_tap()
	App.meta_service.set_bgm_muted(not App.audio.bgm_muted)
	_refresh_ui()

func _toggle_sfx() -> void:
	MobileUX.haptic_tap()
	App.meta_service.set_sfx_muted(not App.audio.muted)
	_refresh_ui()

func _on_enter_barrier_pressed() -> void:
	MobileUX.haptic_confirm()
	App.audio.play("wave_start")
	App.router.set_tree(get_tree())
	App.router.start_battle(selected_run_mode, 0, "shrine_courtyard")

func _on_continue_pressed() -> void:
	if _btn_continue.disabled:
		return
	MobileUX.haptic_confirm()
	App.audio.play("keep")
	App.router.set_tree(get_tree())
	App.router.resume_battle()
