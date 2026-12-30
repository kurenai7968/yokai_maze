extends Control

const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle_scene.tscn"

var selected_map_id: String = "shrine_courtyard"

var _lbl_magatama: Label
var _btn_sfx: Button
var _btn_continue: Button
var _lbl_selected_map: Label
var _map_grid: GridContainer
var _map_card_panels: Dictionary = {}  # map_id -> PanelContainer

var _meta_overlay: MetaShrineOverlay
var _codex_overlay: CodexOverlay

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	SaveManager.load_profile()
	theme = SumiTheme.create_theme()
	if not SaveManager.pending_map_id.is_empty() and GameDatabase.maps_by_id.has(SaveManager.pending_map_id):
		selected_map_id = SaveManager.pending_map_id
	_build_ui()
	_refresh_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Sumi-e landscape backdrop (falls back to seamless washi texture)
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

	# Subtle luminous veil so UI panels read cleanly while letting the Sumi-e Torii landscape shine
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.965, 0.941, 0.894, 0.14)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Top Title Bar
	var top_panel := PanelContainer.new()
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 14)
	top_panel.add_child(top_hbox)

	var crest_tex := ArtRegistry.get_title_crest() if ArtRegistry != null else null
	if crest_tex != null:
		var crest := TextureRect.new()
		crest.texture = crest_tex
		crest.custom_minimum_size = Vector2(58, 58)
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_hbox.add_child(crest)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(title_col)

	var lbl_title := Label.new()
	lbl_title.text = "《百鬼結界 TD》Yokai Maze"
	lbl_title.add_theme_font_size_override("font_size", 28)
	lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title_col.add_child(lbl_title)

	var lbl_sub := Label.new()
	lbl_sub.text = "和紙水墨結界塔防 ｜ 抽卡造迷宮 × 式神雙軌結印 × 局外勾玉養成"
	lbl_sub.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	title_col.add_child(lbl_sub)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 16)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	top_hbox.add_child(_lbl_magatama)

	_btn_sfx = Button.new()
	_btn_sfx.pressed.connect(_toggle_sfx)
	top_hbox.add_child(_btn_sfx)

	# Main split: Left = Map Selector (2x2), Right = Launch & Progression Actions
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Left column: Maps (slightly translucent scroll panel so Torii ink landscape peeks behind)
	var map_panel := PanelContainer.new()
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_stretch_ratio = 2.3
	map_panel.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(12.0, 0.86))
	body.add_child(map_panel)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 10)
	map_panel.add_child(map_vbox)

	var map_hdr := Label.new()
	map_hdr.text = "選擇結界地圖（點選卡片切換）"
	map_hdr.add_theme_font_size_override("font_size", 17)
	map_vbox.add_child(map_hdr)

	_map_grid = GridContainer.new()
	_map_grid.columns = 2
	_map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_grid.add_theme_constant_override("h_separation", 12)
	_map_grid.add_theme_constant_override("v_separation", 12)
	map_vbox.add_child(_map_grid)

	for m in GameDatabase.maps_ordered:
		_add_map_card(m)

	# Right column: Actions
	var act_panel := PanelContainer.new()
	act_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_panel.size_flags_stretch_ratio = 1.0
	body.add_child(act_panel)

	var act_vbox := VBoxContainer.new()
	act_vbox.add_theme_constant_override("separation", 12)
	act_panel.add_child(act_vbox)

	var act_hdr := Label.new()
	act_hdr.text = "出陣準備"
	act_hdr.add_theme_font_size_override("font_size", 18)
	act_hdr.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	act_vbox.add_child(act_hdr)

	_lbl_selected_map = Label.new()
	_lbl_selected_map.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_vbox.add_child(_lbl_selected_map)

	act_vbox.add_child(HSeparator.new())

	_btn_continue = Button.new()
	_btn_continue.custom_minimum_size = Vector2(0, 48)
	_btn_continue.visible = false
	SumiTheme.style_accent_button(_btn_continue, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
	_btn_continue.pressed.connect(_on_continue_pressed)
	act_vbox.add_child(_btn_continue)

	var btn_start := Button.new()
	btn_start.text = "開啟新結界（開始遊戲）"
	btn_start.custom_minimum_size = Vector2(0, 52)
	SumiTheme.style_accent_button(btn_start, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_start.pressed.connect(_on_start_new_pressed)
	act_vbox.add_child(btn_start)

	var btn_shrine := Button.new()
	btn_shrine.text = "陰陽神龕（勾玉強化／御守）"
	btn_shrine.custom_minimum_size = Vector2(0, 44)
	btn_shrine.pressed.connect(func():
		if SoundManager != null:
			SoundManager.play("tap")
		_meta_overlay.open(SaveManager.current_profile)
	)
	act_vbox.add_child(btn_shrine)

	var btn_codex := Button.new()
	btn_codex.text = "式神與結印圖鑑"
	btn_codex.custom_minimum_size = Vector2(0, 44)
	btn_codex.pressed.connect(func():
		if SoundManager != null:
			SoundManager.play("tap")
		_codex_overlay.open(SaveManager.current_profile, null)
	)
	act_vbox.add_child(btn_codex)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	act_vbox.add_child(spacer)

	var tips := Label.new()
	tips.text = "玩法提要：\n• 每回合點擊空格預覽步數，放 4 隻式神、保留 1 隻\n• 其餘 3 隻化為封印石燈繞迷宮\n• 戰鬥中鎖定迷宮，但可臨場結印與升召喚陣\n• 第 7 / 13 / 17 波有空軍，第 5 / 10 / 15 / 20 波為首領"
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tips.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	act_vbox.add_child(tips)

	# Shared Overlays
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

func _add_map_card(m: MapData) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_grid.add_child(card)
	_map_card_panels[m.id] = card

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var name_lbl := Label.new()
	name_lbl.text = "%s  %s" % [m.display_name, m.difficulty_stars()]
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(name_lbl)

	var meta_lbl := Label.new()
	meta_lbl.text = "%d鳥居・%d巨石" % [m.checkpoints.size(), m.natural_obstacles.size()]
	meta_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	hdr.add_child(meta_lbl)

	var preview := MapPreview.new()
	preview.custom_minimum_size = Vector2(0, 118)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.set_map_data(m)
	vb.add_child(preview)

	var desc := Label.new()
	desc.text = m.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	vb.add_child(desc)

	var btn_sel := Button.new()
	btn_sel.text = "選擇此結界"
	btn_sel.pressed.connect(func():
		selected_map_id = m.id
		if SoundManager != null:
			SoundManager.play("tap")
		_refresh_ui()
	)
	vb.add_child(btn_sel)

func _refresh_ui() -> void:
	var prof := SaveManager.current_profile
	if prof != null:
		_lbl_magatama.text = "勾玉：%d ｜ 改命：%d次 ｜ 御守：%d/%d" % [
			prof.magatama,
			prof.get_max_rerolls(),
			prof.equipped_talismans.size(),
			prof.talisman_slot_count,
		]
	if SoundManager != null:
		_btn_sfx.text = "音效：關" if SoundManager.muted else "音效：開"

	# Highlight selected map card
	for mid in _map_card_panels.keys():
		var panel: PanelContainer = _map_card_panels[mid]
		var is_sel: bool = (mid == selected_map_id)
		panel.add_theme_stylebox_override(
			"panel",
			SumiTheme.make_box(
				Color("#FDF9F0") if is_sel else Color("#F3ECE0"),
				SumiTheme.COL_VERMILION if is_sel else SumiTheme.COL_INK_BORDER,
				3 if is_sel else 1,
				6,
				10
			)
		)

	var cur_map := GameDatabase.get_map(selected_map_id)
	if cur_map != null:
		var tal_names: PackedStringArray = []
		if prof != null:
			for sid in prof.equipped_talismans:
				var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
				tal_names.append(sd.display_name if sd != null else sid)
		var tal_txt := "、".join(tal_names) if not tal_names.is_empty() else "無（可至神龕裝備）"
		_lbl_selected_map.text = "當前選擇：%s（%s）\n祈願御守：%s" % [
			cur_map.display_name,
			cur_map.difficulty_stars(),
			tal_txt,
		]

	# Mid-run snapshot resume button
	var snap_info := SaveManager.get_snapshot_summary()
	if bool(snap_info.get("exists", false)):
		var w_txt := "第 %d 波%s" % [
			int(snap_info["wave_number"]),
			"(無盡)" if bool(snap_info["endless_mode"]) else "",
		]
		_btn_continue.text = "繼續進度：%s・%s (血 %d/%d)" % [
			str(snap_info["map_name"]),
			w_txt,
			int(snap_info["shrine_hp"]),
			int(snap_info["max_shrine_hp"]),
		]
		_btn_continue.visible = true
	else:
		_btn_continue.visible = false

func _toggle_sfx() -> void:
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_mute()
	if SaveManager.current_profile != null:
		SaveManager.current_profile.sfx_muted = is_muted
		SaveManager.save_profile()
	_refresh_ui()

func _on_start_new_pressed() -> void:
	if SoundManager != null:
		SoundManager.play("wave_start")
	SaveManager.pending_map_id = selected_map_id
	SaveManager.resume_snapshot_requested = false
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)

func _on_continue_pressed() -> void:
	if SoundManager != null:
		SoundManager.play("keep")
	SaveManager.resume_snapshot_requested = true
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
