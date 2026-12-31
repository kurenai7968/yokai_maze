extends Control

const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle_scene.tscn"

var selected_run_mode: int = Enums.RunMode.STANDARD

var _root_margin: MarginContainer
var _lbl_magatama: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _btn_continue: Button
var _lbl_talisman_hint: Label

# Direct 3-mode selector (一般結界 / 隨機結界 / 無盡模式) lives on Page 2
var _mode_buttons: Dictionary = {}  # Enums.RunMode -> Button
var _lbl_mode_info: Label

var _lobby_page: Control
var _mode_page: Control
var _on_mode_page: bool = false

var _meta_overlay: MetaShrineOverlay
var _codex_overlay: CodexOverlay

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	SaveManager.load_profile()
	theme = SumiTheme.create_theme()
	selected_run_mode = SaveManager.pending_run_mode
	if selected_run_mode == Enums.RunMode.ENDLESS and not _is_endless_unlocked():
		selected_run_mode = Enums.RunMode.STANDARD
	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_show_lobby_page()
	_refresh_ui()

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
	var prof := SaveManager.current_profile
	return prof != null and prof.has_cleared_any()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Full-bleed Sumi-e Torii landscape backdrop
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var menu_art := ArtRegistry.get_menu_bg() if ArtRegistry != null else null
	if menu_art != null:
		bg.texture = menu_art
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:
		bg.texture = ArtRegistry.get_washi_texture() if ArtRegistry != null else null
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
		SaveManager.save_profile()
		_refresh_ui()
	)
	add_child(_meta_overlay)

	_codex_overlay = CodexOverlay.new()
	_codex_overlay.meta_profile_changed.connect(func():
		SaveManager.save_profile()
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

	var crest_tex := ArtRegistry.get_title_crest() if ArtRegistry != null else null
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

	var lbl_title := Label.new()
	lbl_title.text = "《百鬼結界 TD》"
	lbl_title.add_theme_font_size_override("font_size", 30)
	lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title_box.add_child(lbl_title)

	var lbl_sub := Label.new()
	lbl_sub.text = "Yokai Maze ｜ 和紙水墨迷宮塔防"
	lbl_sub.add_theme_font_size_override("font_size", 14)
	lbl_sub.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	title_box.add_child(lbl_sub)

	menu_vbox.add_child(HSeparator.new())

	var btn_start := Button.new()
	btn_start.text = "開始遊戲"
	btn_start.custom_minimum_size = Vector2(0, 54)
	btn_start.add_theme_font_size_override("font_size", 20)
	SumiTheme.style_accent_button(btn_start, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 14)
	btn_start.pressed.connect(_on_start_pressed)
	menu_vbox.add_child(btn_start)

	_btn_continue = Button.new()
	_btn_continue.custom_minimum_size = Vector2(0, 48)
	_btn_continue.add_theme_font_size_override("font_size", 16)
	_btn_continue.pressed.connect(_on_continue_pressed)
	menu_vbox.add_child(_btn_continue)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	menu_vbox.add_child(sub_row)

	var btn_shrine := Button.new()
	btn_shrine.text = "陰陽神龕\n強化・解放"
	btn_shrine.custom_minimum_size = Vector2(0, 58)
	btn_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_shrine.add_theme_font_size_override("font_size", 15)
	SumiTheme.style_accent_button(btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 14)
	btn_shrine.pressed.connect(func():
		MobileUX.haptic_tap()
		if SoundManager != null:
			SoundManager.play("tap")
		_meta_overlay.open(SaveManager.current_profile)
	)
	sub_row.add_child(btn_shrine)

	var btn_codex := Button.new()
	btn_codex.text = "百鬼圖鑑\n式神・結印"
	btn_codex.custom_minimum_size = Vector2(0, 58)
	btn_codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_codex.add_theme_font_size_override("font_size", 15)
	btn_codex.pressed.connect(func():
		MobileUX.haptic_tap()
		if SoundManager != null:
			SoundManager.play("tap")
		_codex_overlay.open(SaveManager.current_profile, null)
	)
	sub_row.add_child(btn_codex)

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

	var btn_back := Button.new()
	btn_back.text = "← 返回"
	btn_back.custom_minimum_size = Vector2(96, 44)
	btn_back.pressed.connect(_on_back_to_lobby_pressed)
	hdr.add_child(btn_back)

	var lbl_hdr := Label.new()
	lbl_hdr.text = "【選擇結界模式】"
	lbl_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hdr.add_theme_font_size_override("font_size", 22)
	lbl_hdr.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	hdr.add_child(lbl_hdr)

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

	var btn_enter := Button.new()
	btn_enter.text = "進入結界"
	btn_enter.custom_minimum_size = Vector2(0, 54)
	btn_enter.add_theme_font_size_override("font_size", 20)
	SumiTheme.style_accent_button(btn_enter, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 14)
	btn_enter.pressed.connect(_on_enter_barrier_pressed)
	mode_vbox.add_child(btn_enter)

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
	if SoundManager != null:
		SoundManager.play("tap")
	_show_mode_page()

func _on_back_to_lobby_pressed() -> void:
	MobileUX.haptic_tap()
	if SoundManager != null:
		SoundManager.play("tap")
	_show_lobby_page()

func _select_mode(mode_id: int) -> void:
	if mode_id == Enums.RunMode.ENDLESS and not _is_endless_unlocked():
		MobileUX.haptic_error()
		if SoundManager != null:
			SoundManager.play("invalid")
		return
	selected_run_mode = mode_id
	MobileUX.haptic_tap()
	if SoundManager != null:
		SoundManager.play("tap")
	_refresh_mode_selector()

func _refresh_mode_selector() -> void:
	var prof := SaveManager.current_profile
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
				btn.text = "一般結界\n標準 ×1.0"
				btn.disabled = false
			Enums.RunMode.RANDOM:
				btn.text = "隨機結界\n勾玉 ×1.25"
				btn.disabled = false
			Enums.RunMode.ENDLESS:
				btn.text = "無盡模式\n突破20波" if endless_ok else "無盡模式\n通關後解鎖"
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
				_lbl_mode_info.text = "古社幽庭・標準 20 波%s ｜ 最高：%s" % [
					stamp_txt,
					("W%d" % best_w) if best_w > 0 else "未挑戰",
				]
			Enums.RunMode.RANDOM:
				var rec_r := prof.get_map_record("random") if prof != null else {"best_wave": 0, "cleared": false}
				var best_r := int(rec_r["best_wave"])
				_lbl_mode_info.text = "隨機鳥居與巨石（含種子碼）｜ 勾玉倍率 ×1.25 ｜ 最高：%s" % [
					("W%d" % best_r) if best_r > 0 else "未挑戰",
				]
			Enums.RunMode.ENDLESS:
				var rec_e := prof.get_map_record("endless") if prof != null else {"best_wave": 0, "cleared": false}
				var best_e := int(rec_e["best_wave"])
				_lbl_mode_info.text = "無盡挑戰・直通第 20 波以上突破極限 ｜ 最高：%s" % [
					("W%d" % best_e) if best_e > 0 else "未挑戰",
				]

func _refresh_ui() -> void:
	var prof := SaveManager.current_profile
	if prof != null:
		_lbl_magatama.text = "◇ 勾玉 %d  ｜  改命 %d  ｜  御守 %d/%d" % [
			prof.magatama,
			prof.get_max_rerolls(),
			prof.equipped_talismans.size(),
			prof.talisman_slot_count,
		]
		var tal_names: PackedStringArray = []
		for sid in prof.equipped_talismans:
			var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
			tal_names.append(sd.display_name if sd != null else sid)
		var tal_txt := "、".join(tal_names) if not tal_names.is_empty() else "未裝備（可於神龕配置）"
		_lbl_talisman_hint.text = "出戰御守：%s" % tal_txt

	_refresh_mode_selector()

	if SoundManager != null:
		_btn_bgm.text = "音樂：關" if SoundManager.bgm_muted else "音樂：開"
		_btn_sfx.text = "音效：關" if SoundManager.muted else "音效：開"
		SoundManager.set_combat_intensity(false)
		SoundManager.ensure_bgm_playing()

	var snap_info := SaveManager.get_snapshot_summary()
	if bool(snap_info.get("exists", false)):
		var w_txt := "W%d%s" % [
			int(snap_info["wave_number"]),
			" 無盡" if bool(snap_info["endless_mode"]) else "",
		]
		_btn_continue.text = "繼續遊戲（%s・%s）" % [str(snap_info["map_name"]), w_txt]
		_btn_continue.disabled = false
		SumiTheme.style_accent_button(_btn_continue, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08), Color("#FAF6EE"), 14)
	else:
		_btn_continue.text = "繼續遊戲（尚無存檔進度）"
		_btn_continue.disabled = true
		_btn_continue.remove_theme_stylebox_override("normal")
		_btn_continue.remove_theme_stylebox_override("hover")
		_btn_continue.remove_theme_stylebox_override("pressed")
		_btn_continue.remove_theme_color_override("font_color")

func _toggle_bgm() -> void:
	MobileUX.haptic_tap()
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_bgm_mute()
	if SaveManager.current_profile != null:
		SaveManager.current_profile.bgm_muted = is_muted
		SaveManager.save_profile()
	_refresh_ui()

func _toggle_sfx() -> void:
	MobileUX.haptic_tap()
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_mute()
	if SaveManager.current_profile != null:
		SaveManager.current_profile.sfx_muted = is_muted
		SaveManager.save_profile()
	_refresh_ui()

func _on_enter_barrier_pressed() -> void:
	MobileUX.haptic_confirm()
	if SoundManager != null:
		SoundManager.play("wave_start")
	SaveManager.pending_map_id = "shrine_courtyard"
	SaveManager.pending_run_mode = selected_run_mode
	SaveManager.pending_random_seed = 0
	SaveManager.resume_snapshot_requested = false
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)

func _on_continue_pressed() -> void:
	if _btn_continue.disabled:
		return
	MobileUX.haptic_confirm()
	if SoundManager != null:
		SoundManager.play("keep")
	SaveManager.resume_snapshot_requested = true
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
