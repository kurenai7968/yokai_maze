extends Control

const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle_scene.tscn"

var selected_map_id: String = "shrine_courtyard"

var _root_margin: MarginContainer
var _lbl_magatama: Label
var _btn_bgm: Button
var _btn_sfx: Button
var _btn_continue: Button
var _lbl_talisman_hint: Label

# Map Select Modal (opened when clicking "開始遊戲")
var _map_modal: Control
var _map_grid: GridContainer
var _map_card_panels: Dictionary = {}  # map_id -> PanelContainer
var _lbl_modal_selected: Label

var _meta_overlay: MetaShrineOverlay
var _codex_overlay: CodexOverlay

func _ready() -> void:
	GameDatabase.initialize_if_needed()
	SaveManager.load_profile()
	theme = SumiTheme.create_theme()
	if not SaveManager.pending_map_id.is_empty() and GameDatabase.maps_by_id.has(SaveManager.pending_map_id):
		selected_map_id = SaveManager.pending_map_id
	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_refresh_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _codex_overlay != null and _codex_overlay.visible:
			_codex_overlay.close_overlay()
		elif _meta_overlay != null and _meta_overlay.visible:
			_meta_overlay.close_overlay()
		elif _map_modal != null and _map_modal.visible:
			_map_modal.visible = false

func _apply_safe_area() -> void:
	SafeAreaHelper.apply_to_margin_container(_root_margin, get_viewport(), 36, 26, 36, 26)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Full-screen Sumi-e Torii landscape backdrop (left scenic side stays unobstructed!)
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
	root.add_theme_constant_override("separation", 14)
	_root_margin.add_child(root)

	# Top status strip (compact, leaves Torii scenic backdrop breathing cleanly)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	root.add_child(top_row)

	var spacer_top := Control.new()
	spacer_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer_top)

	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", SumiTheme.make_box(Color(0.976, 0.957, 0.918, 0.92), SumiTheme.COL_INK_BORDER, 2, 6, 8))
	top_row.add_child(status_pill)

	var status_hbox := HBoxContainer.new()
	status_hbox.add_theme_constant_override("separation", 12)
	status_pill.add_child(status_hbox)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 15)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	status_hbox.add_child(_lbl_magatama)

	_btn_bgm = Button.new()
	_btn_bgm.pressed.connect(_toggle_bgm)
	status_hbox.add_child(_btn_bgm)

	_btn_sfx = Button.new()
	_btn_sfx.pressed.connect(_toggle_sfx)
	status_hbox.add_child(_btn_sfx)

	# Centered Title & Primary Action Scroll Card (centered cleanly over Sumi-e Torii backdrop)
	var center_hero := CenterContainer.new()
	center_hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(center_hero)

	var menu_card := PanelContainer.new()
	menu_card.custom_minimum_size = Vector2(460, 0)
	menu_card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(28.0, 0.92))
	center_hero.add_child(menu_card)

	var menu_vbox := VBoxContainer.new()
	menu_vbox.add_theme_constant_override("separation", 14)
	menu_card.add_child(menu_vbox)

	# Crest + Title
	var brand_row := HBoxContainer.new()
	brand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_row.add_theme_constant_override("separation", 12)
	menu_vbox.add_child(brand_row)

	var crest_tex := ArtRegistry.get_title_crest() if ArtRegistry != null else null
	if crest_tex != null:
		var crest := TextureRect.new()
		crest.texture = crest_tex
		crest.custom_minimum_size = Vector2(68, 68)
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
	lbl_sub.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	title_box.add_child(lbl_sub)

	menu_vbox.add_child(HSeparator.new())

	# 1. Start New Game -> opens Map Selection Scroll
	var btn_start := Button.new()
	btn_start.text = "開始遊戲"
	btn_start.custom_minimum_size = Vector2(0, 54)
	btn_start.add_theme_font_size_override("font_size", 18)
	SumiTheme.style_accent_button(btn_start, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_start.pressed.connect(_open_map_modal)
	menu_vbox.add_child(btn_start)

	# 2. Continue Saved Run
	_btn_continue = Button.new()
	_btn_continue.custom_minimum_size = Vector2(0, 50)
	_btn_continue.add_theme_font_size_override("font_size", 16)
	_btn_continue.pressed.connect(_on_continue_pressed)
	menu_vbox.add_child(_btn_continue)

	# 3. Unlock Yokai / Upgrade Abilities (Meta Shrine)
	var btn_shrine := Button.new()
	btn_shrine.text = "陰陽神龕（解放妖怪・強化能力）"
	btn_shrine.custom_minimum_size = Vector2(0, 50)
	btn_shrine.add_theme_font_size_override("font_size", 16)
	SumiTheme.style_accent_button(btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	btn_shrine.pressed.connect(func():
		if SoundManager != null:
			SoundManager.play("tap")
		_meta_overlay.open(SaveManager.current_profile)
	)
	menu_vbox.add_child(btn_shrine)

	# Secondary: Shikigami & Recipe Codex
	var btn_codex := Button.new()
	btn_codex.text = "式神與結印圖鑑"
	btn_codex.custom_minimum_size = Vector2(0, 42)
	btn_codex.pressed.connect(func():
		if SoundManager != null:
			SoundManager.play("tap")
		_codex_overlay.open(SaveManager.current_profile, null)
	)
	menu_vbox.add_child(btn_codex)

	_lbl_talisman_hint = Label.new()
	_lbl_talisman_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_talisman_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_talisman_hint.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	menu_vbox.add_child(_lbl_talisman_hint)

	# Build Map Select Modal + Shared Overlays
	_build_map_modal()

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

func _build_map_modal() -> void:
	_map_modal = Control.new()
	_map_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_modal.visible = false
	add_child(_map_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.14, 0.12, 0.10, 0.56)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_map_modal.visible = false
	)
	_map_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(880, 580)
	card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(26.0, 0.98))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "【選擇結界地圖】"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "返回 ×"
	btn_close.pressed.connect(func(): _map_modal.visible = false)
	hdr.add_child(btn_close)

	_map_grid = GridContainer.new()
	_map_grid.columns = 2
	_map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_grid.add_theme_constant_override("h_separation", 12)
	_map_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_map_grid)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vbox.add_child(foot)

	_lbl_modal_selected = Label.new()
	_lbl_modal_selected.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_lbl_modal_selected)

	var btn_launch := Button.new()
	btn_launch.text = "立即開啟結界"
	btn_launch.custom_minimum_size = Vector2(200, 46)
	btn_launch.add_theme_font_size_override("font_size", 16)
	SumiTheme.style_accent_button(btn_launch, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_launch.pressed.connect(_on_start_new_pressed)
	foot.add_child(btn_launch)

func _open_map_modal() -> void:
	if SoundManager != null:
		SoundManager.play("tap")
	_rebuild_map_cards()
	_map_modal.visible = true

func _rebuild_map_cards() -> void:
	for c in _map_grid.get_children():
		c.queue_free()
	_map_card_panels.clear()

	var prof := SaveManager.current_profile
	for m in GameDatabase.maps_ordered:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_map_grid.add_child(card)
		_map_card_panels[m.id] = card

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 6)
		vb.add_child(hdr)

		var name_lbl := Label.new()
		name_lbl.text = "%s  %s" % [m.display_name, m.difficulty_stars()]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(name_lbl)

		# Clear / Endless Vermilion Stamp ("完" / "極")
		var stamp_char := prof.get_map_stamp(m.id) if prof != null else ""
		if not stamp_char.is_empty():
			var stamp_box := PanelContainer.new()
			var stamp_col := SumiTheme.COL_GOLD if stamp_char == "極" else SumiTheme.COL_VERMILION
			stamp_box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), stamp_col, 2, 4, 3))
			var st_lbl := Label.new()
			st_lbl.text = stamp_char
			st_lbl.add_theme_color_override("font_color", stamp_col)
			stamp_box.add_child(st_lbl)
			hdr.add_child(stamp_box)

		var rec := prof.get_map_record(m.id) if prof != null else {"best_wave": 0, "cleared": false}
		var best_w := int(rec["best_wave"])
		var meta_lbl := Label.new()
		meta_lbl.text = "%d鳥居・%d石 ｜ 最高:%s" % [
			m.checkpoints.size(),
			m.natural_obstacles.size(),
			("W%d" % best_w) if best_w > 0 else "未挑戰",
		]
		meta_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		vb.add_child(meta_lbl)

		var preview := MapPreview.new()
		preview.custom_minimum_size = Vector2(0, 92)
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
			_update_map_selection_highlight()
		)
		vb.add_child(btn_sel)

	_update_map_selection_highlight()

func _update_map_selection_highlight() -> void:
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
				8
			)
		)
	var cur_map := GameDatabase.get_map(selected_map_id)
	if cur_map != null and _lbl_modal_selected != null:
		_lbl_modal_selected.text = "已選結界：%s（%s）" % [cur_map.display_name, cur_map.difficulty_stars()]

func _refresh_ui() -> void:
	var prof := SaveManager.current_profile
	if prof != null:
		_lbl_magatama.text = "勾玉：%d ｜ 改命：%d次 ｜ 御守：%d/%d" % [
			prof.magatama,
			prof.get_max_rerolls(),
			prof.equipped_talismans.size(),
			prof.talisman_slot_count,
		]
		var tal_names: PackedStringArray = []
		for sid in prof.equipped_talismans:
			var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
			tal_names.append(sd.display_name if sd != null else sid)
		var tal_txt := "、".join(tal_names) if not tal_names.is_empty() else "未裝備（可於陰陽神龕配置）"
		_lbl_talisman_hint.text = "出戰祈願御守：%s" % tal_txt

	if SoundManager != null:
		_btn_bgm.text = "音樂：關" if SoundManager.bgm_muted else "音樂：開"
		_btn_sfx.text = "音效：關" if SoundManager.muted else "音效：開"
		SoundManager.set_combat_intensity(false)
		SoundManager.ensure_bgm_playing()

	# Continue Saved Run button (always visible per clean 3-button menu design)
	var snap_info := SaveManager.get_snapshot_summary()
	if bool(snap_info.get("exists", false)):
		var w_txt := "第 %d 波%s" % [
			int(snap_info["wave_number"]),
			"(無盡)" if bool(snap_info["endless_mode"]) else "",
		]
		_btn_continue.text = "繼續遊戲（%s・%s）" % [str(snap_info["map_name"]), w_txt]
		_btn_continue.disabled = false
		SumiTheme.style_accent_button(_btn_continue, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
	else:
		_btn_continue.text = "繼續遊戲（尚無存檔進度）"
		_btn_continue.disabled = true
		_btn_continue.remove_theme_stylebox_override("normal")
		_btn_continue.remove_theme_stylebox_override("hover")
		_btn_continue.remove_theme_stylebox_override("pressed")
		_btn_continue.remove_theme_color_override("font_color")

func _toggle_bgm() -> void:
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_bgm_mute()
	if SaveManager.current_profile != null:
		SaveManager.current_profile.bgm_muted = is_muted
		SaveManager.save_profile()
	_refresh_ui()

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
	if _btn_continue.disabled:
		return
	if SoundManager != null:
		SoundManager.play("keep")
	SaveManager.resume_snapshot_requested = true
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
