class_name MinimalHUD
extends Control

signal request_new_run
signal request_continue_endless
signal request_return_menu
signal meta_profile_changed

var controller: RunController
var board_view: BoardView

# Top status bar
var top_bar: PanelContainer
var sidebar: PanelContainer
var zoom_bar: PanelContainer
var lbl_status: Label
var btn_menu: Button
var btn_codex: Button
var btn_meta: Button
var btn_bgm: Button
var btn_sfx: Button
var btn_pause: Button
var btn_speed: Button
var btn_debug: Button
var _safe_left: float = 0.0
var _safe_top: float = 0.0
var _safe_right: float = 0.0
var _safe_bottom: float = 0.0
var lbl_air_warning: PanelContainer
var lbl_air_warning_text: Label
var tutorial_banner: PanelContainer
var lbl_tutorial_text: Label
var lbl_zoom_pct: Label

# Selected Tower Inspector Card
var inspector_card: PanelContainer
var insp_portrait_rect: TextureRect
var insp_kanji_fallback: Label
var lbl_insp_title: Label
var lbl_insp_stats: Label
var lbl_insp_desc: Label
var lbl_insp_perf: Label
var btn_insp_priority: Button
var btn_insp_craft: Button
var _insp_craft_recipe_id: String = ""
var _insp_tower_id: int = -1

# Right sidebar dynamic containers
var lbl_phase_hint: Label
var btn_confirm_place: Button
var btn_upgrade_summon: Button
var btn_remove_lantern: Button
var btn_reroll: Button
var box_candidates: VBoxContainer
var box_merges: VBoxContainer
var box_recipes: VBoxContainer
var btn_clear_hl: Button
var btn_toggle_log: Button
var lbl_log: RichTextLabel
var btn_endless: Button
var btn_restart: Button

# Overlays & Debug panel
var debug_panel: PanelContainer
var debug_opt_shikigami: OptionButton
var debug_opt_tier: OptionButton
var meta_overlay: MetaShrineOverlay
var codex_overlay: CodexOverlay
var result_overlay: ResultOverlay

var _active_highlight_recipe_id: String = ""
var _combat_ui_tick: float = 0.0

func _ready() -> void:
	theme = SumiTheme.create_theme()
	_build_ui()

func _process(delta: float) -> void:
	# Periodically refresh selected tower live damage/kills during COMBAT
	if controller != null and controller.phase == Enums.RunPhase.COMBAT and _insp_tower_id != -1:
		_combat_ui_tick += delta
		if _combat_ui_tick >= 0.25:
			_combat_ui_tick = 0.0
			_refresh_inspector_card()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		if debug_panel != null:
			debug_panel.visible = not debug_panel.visible

func bind(p_controller: RunController, p_board_view: BoardView) -> void:
	controller = p_controller
	board_view = p_board_view
	controller.state_changed.connect(refresh_ui)
	controller.log_message.connect(_append_log)
	controller.run_finished.connect(_on_run_finished)
	controller.wave_cleared.connect(_on_wave_cleared_tutorial)
	board_view.pending_cell_changed.connect(_on_pending_cell_changed)
	board_view.candidate_clicked.connect(_on_board_candidate_clicked)
	board_view.tower_selected.connect(_on_tower_selected)
	board_view.view_changed.connect(_on_board_view_changed)
	refresh_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top bar (compact border so 9-slice corners don't crowd 46px height)
	top_bar = PanelContainer.new()
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 46.0
	top_bar.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_PANEL_BG, SumiTheme.COL_INK_BORDER, 2, 4, 6))
	add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 8)
	top_bar.add_child(top_hbox)

	btn_menu = Button.new()
	btn_menu.text = "← 主選單"
	btn_menu.pressed.connect(func(): emit_signal("request_return_menu"))
	top_hbox.add_child(btn_menu)

	lbl_status = Label.new()
	lbl_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(lbl_status)

	btn_pause = Button.new()
	btn_pause.text = "暫停"
	btn_pause.pressed.connect(func():
		if controller != null:
			controller.toggle_pause()
	)
	top_hbox.add_child(btn_pause)

	btn_speed = Button.new()
	btn_speed.text = "倍速 1x"
	btn_speed.pressed.connect(func():
		if controller != null:
			controller.cycle_battle_speed()
	)
	top_hbox.add_child(btn_speed)

	btn_codex = Button.new()
	btn_codex.text = "圖鑑"
	btn_codex.pressed.connect(_open_codex)
	top_hbox.add_child(btn_codex)

	btn_meta = Button.new()
	btn_meta.text = "神龕"
	btn_meta.pressed.connect(_open_meta_shrine)
	top_hbox.add_child(btn_meta)

	btn_bgm = Button.new()
	btn_bgm.text = "音樂:開"
	btn_bgm.pressed.connect(_toggle_bgm)
	top_hbox.add_child(btn_bgm)

	btn_sfx = Button.new()
	btn_sfx.text = "音效:開"
	btn_sfx.pressed.connect(_toggle_sfx)
	top_hbox.add_child(btn_sfx)

	btn_debug = Button.new()
	btn_debug.text = "Debug"
	btn_debug.pressed.connect(func():
		debug_panel.visible = not debug_panel.visible
	)
	top_hbox.add_child(btn_debug)

	# 3-step onboarding tutorial banner (first run only, dismissible)
	tutorial_banner = PanelContainer.new()
	tutorial_banner.position = Vector2(14, 52)
	tutorial_banner.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FDF6E3"), SumiTheme.COL_GOLD, 2, 6, 8))
	tutorial_banner.visible = false
	add_child(tutorial_banner)

	var tut_row := HBoxContainer.new()
	tut_row.add_theme_constant_override("separation", 10)
	tutorial_banner.add_child(tut_row)

	lbl_tutorial_text = Label.new()
	lbl_tutorial_text.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	tut_row.add_child(lbl_tutorial_text)

	var btn_dismiss_tut := Button.new()
	btn_dismiss_tut.text = "知道了 ×"
	btn_dismiss_tut.pressed.connect(_dismiss_tutorial)
	tut_row.add_child(btn_dismiss_tut)

	# Air-wave warning banner (top-left under top bar)
	lbl_air_warning = PanelContainer.new()
	lbl_air_warning.position = Vector2(14, 98)
	lbl_air_warning.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#E3EEF7"), SumiTheme.COL_INDIGO, 2, 5, 6))
	lbl_air_warning.visible = false
	add_child(lbl_air_warning)

	lbl_air_warning_text = Label.new()
	lbl_air_warning_text.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	lbl_air_warning.add_child(lbl_air_warning_text)

	# Board zoom controls (bottom-left for mobile convenience)
	zoom_bar = PanelContainer.new()
	zoom_bar.anchor_top = 1.0
	zoom_bar.anchor_bottom = 1.0
	zoom_bar.offset_left = 14.0
	zoom_bar.offset_top = -52.0
	zoom_bar.offset_right = 232.0
	zoom_bar.offset_bottom = -10.0
	zoom_bar.add_theme_stylebox_override("panel", SumiTheme.make_box(Color(0.976, 0.957, 0.918, 0.92), SumiTheme.COL_INK_BORDER, 2, 6, 4))
	add_child(zoom_bar)

	var z_row := HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 6)
	zoom_bar.add_child(z_row)

	var b_zout := Button.new()
	b_zout.text = "－"
	b_zout.custom_minimum_size = Vector2(36, 30)
	b_zout.pressed.connect(func():
		if board_view != null:
			board_view.zoom_out()
	)
	z_row.add_child(b_zout)

	lbl_zoom_pct = Label.new()
	lbl_zoom_pct.text = "100%"
	lbl_zoom_pct.custom_minimum_size = Vector2(46, 0)
	lbl_zoom_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_row.add_child(lbl_zoom_pct)

	var b_zin := Button.new()
	b_zin.text = "＋"
	b_zin.custom_minimum_size = Vector2(36, 30)
	b_zin.pressed.connect(func():
		if board_view != null:
			board_view.zoom_in()
	)
	z_row.add_child(b_zin)

	var b_zrst := Button.new()
	b_zrst.text = "置中"
	b_zrst.pressed.connect(func():
		if board_view != null:
			board_view.reset_view()
	)
	z_row.add_child(b_zrst)

	# Right sidebar (width 340px)
	sidebar = PanelContainer.new()
	sidebar.anchor_left = 1.0
	sidebar.anchor_right = 1.0
	sidebar.anchor_bottom = 1.0
	sidebar.offset_left = -340.0
	sidebar.offset_top = 48.0
	add_child(sidebar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	# Tower Inspector Card (shown when a tower is tapped)
	_build_inspector_card(vbox)

	lbl_phase_hint = Label.new()
	lbl_phase_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl_phase_hint)

	btn_confirm_place = Button.new()
	btn_confirm_place.text = "確認落子"
	btn_confirm_place.custom_minimum_size = Vector2(0, 44)
	btn_confirm_place.visible = false
	SumiTheme.style_accent_button(btn_confirm_place, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_confirm_place.pressed.connect(func():
		if board_view != null:
			board_view.confirm_pending_placement()
	)
	vbox.add_child(btn_confirm_place)

	var econ_row := HBoxContainer.new()
	econ_row.add_theme_constant_override("separation", 6)
	vbox.add_child(econ_row)

	btn_upgrade_summon = Button.new()
	btn_upgrade_summon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_upgrade_summon.pressed.connect(func():
		if controller != null:
			controller.upgrade_summon_array()
	)
	econ_row.add_child(btn_upgrade_summon)

	btn_remove_lantern = Button.new()
	btn_remove_lantern.text = "拆石燈(15)"
	btn_remove_lantern.pressed.connect(func():
		if board_view != null and controller != null and controller.phase != Enums.RunPhase.COMBAT:
			board_view.remove_lantern_mode = not board_view.remove_lantern_mode
			board_view.queue_redraw()
			refresh_ui()
	)
	econ_row.add_child(btn_remove_lantern)

	btn_reroll = Button.new()
	btn_reroll.text = "改命重抽"
	btn_reroll.visible = false
	btn_reroll.pressed.connect(func():
		if controller != null:
			controller.reroll_candidates()
	)
	vbox.add_child(btn_reroll)

	box_candidates = VBoxContainer.new()
	box_candidates.add_theme_constant_override("separation", 4)
	vbox.add_child(box_candidates)

	box_merges = VBoxContainer.new()
	box_merges.add_theme_constant_override("separation", 4)
	vbox.add_child(box_merges)

	vbox.add_child(HSeparator.new())

	var rec_hdr_row := HBoxContainer.new()
	vbox.add_child(rec_hdr_row)

	var lbl_rec_title := Label.new()
	lbl_rec_title.text = "【結印合成（戰鬥中可施展）】"
	lbl_rec_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_hdr_row.add_child(lbl_rec_title)

	btn_clear_hl = Button.new()
	btn_clear_hl.text = "取消標示"
	btn_clear_hl.visible = false
	btn_clear_hl.pressed.connect(_clear_recipe_highlight)
	rec_hdr_row.add_child(btn_clear_hl)

	box_recipes = VBoxContainer.new()
	box_recipes.add_theme_constant_override("separation", 4)
	vbox.add_child(box_recipes)

	btn_endless = Button.new()
	btn_endless.text = "進入無盡模式 (Wave 21+)"
	btn_endless.custom_minimum_size = Vector2(0, 42)
	btn_endless.visible = false
	SumiTheme.style_accent_button(btn_endless, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
	btn_endless.pressed.connect(func(): emit_signal("request_continue_endless"))
	vbox.add_child(btn_endless)

	btn_restart = Button.new()
	btn_restart.text = "重新開局"
	btn_restart.custom_minimum_size = Vector2(0, 38)
	btn_restart.pressed.connect(func(): emit_signal("request_new_run"))
	vbox.add_child(btn_restart)

	# Collapsible combat log (collapsed by default on mobile to keep touch controls prominent)
	btn_toggle_log = Button.new()
	btn_toggle_log.text = "戰鬥紀錄 ▶"
	btn_toggle_log.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_toggle_log.pressed.connect(func():
		lbl_log.visible = not lbl_log.visible
		btn_toggle_log.text = "戰鬥紀錄 ▼" if lbl_log.visible else "戰鬥紀錄 ▶"
	)
	vbox.add_child(btn_toggle_log)

	lbl_log = RichTextLabel.new()
	lbl_log.custom_minimum_size = Vector2(0, 125)
	lbl_log.scroll_following = true
	lbl_log.visible = false
	vbox.add_child(lbl_log)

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
	add_child(meta_overlay)

	codex_overlay = CodexOverlay.new()
	codex_overlay.meta_profile_changed.connect(func():
		emit_signal("meta_profile_changed")
		refresh_ui()
	)
	codex_overlay.highlight_recipe_requested.connect(_on_highlight_recipe_requested)
	add_child(codex_overlay)

func _build_inspector_card(parent: VBoxContainer) -> void:
	inspector_card = PanelContainer.new()
	inspector_card.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FDF9F0"), SumiTheme.COL_VERMILION, 2, 6, 8))
	inspector_card.visible = false
	parent.add_child(inspector_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	inspector_card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)

	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(46, 46)
	portrait_box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), SumiTheme.COL_INK_BORDER, 2, 23, 2))
	hdr.add_child(portrait_box)

	insp_portrait_rect = TextureRect.new()
	insp_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_portrait_rect.visible = false
	portrait_box.add_child(insp_portrait_rect)

	insp_kanji_fallback = Label.new()
	insp_kanji_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	insp_kanji_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	insp_kanji_fallback.add_theme_font_size_override("font_size", 18)
	portrait_box.add_child(insp_kanji_fallback)

	lbl_insp_title = Label.new()
	lbl_insp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_insp_title.add_theme_font_size_override("font_size", 15)
	lbl_insp_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	hdr.add_child(lbl_insp_title)

	var b_x := Button.new()
	b_x.text = "×"
	b_x.pressed.connect(func():
		if board_view != null:
			board_view.select_tower(-1)
	)
	hdr.add_child(b_x)

	lbl_insp_stats = Label.new()
	v.add_child(lbl_insp_stats)

	lbl_insp_desc = Label.new()
	lbl_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_insp_desc.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	v.add_child(lbl_insp_desc)

	lbl_insp_perf = Label.new()
	lbl_insp_perf.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	v.add_child(lbl_insp_perf)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	v.add_child(btn_row)

	btn_insp_priority = Button.new()
	btn_insp_priority.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_insp_priority.pressed.connect(func():
		if controller != null and _insp_tower_id != -1:
			controller.cycle_tower_target_priority(_insp_tower_id)
	)
	btn_row.add_child(btn_insp_priority)

	btn_insp_craft = Button.new()
	btn_insp_craft.visible = false
	SumiTheme.style_accent_button(btn_insp_craft, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_craft.pressed.connect(func():
		if controller != null and not _insp_craft_recipe_id.is_empty():
			controller.synthesize_recipe(_insp_craft_recipe_id, _insp_tower_id)
	)
	btn_row.add_child(btn_insp_craft)

func _build_debug_panel() -> void:
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(14, 92)
	debug_panel.custom_minimum_size = Vector2(280, 0)
	debug_panel.visible = false
	add_child(debug_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	debug_panel.add_child(v)

	var title := Label.new()
	title.text = "=== Debug 測試面板 (F1) ==="
	v.add_child(title)

	var r1 := HBoxContainer.new()
	v.add_child(r1)
	var b_sp := Button.new()
	b_sp.text = "+500 靈力"
	b_sp.pressed.connect(func():
		if controller != null:
			controller.spirit += 500
			controller.emit_signal("state_changed")
	)
	r1.add_child(b_sp)

	var b_mg := Button.new()
	b_mg.text = "+500 勾玉"
	b_mg.pressed.connect(func():
		if controller != null and controller.meta_profile != null:
			controller.meta_profile.magatama += 500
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
			if controller != null:
				controller.debug_jump_to_wave(w_jump)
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
		if controller != null:
			var sid := GameDatabase.base_shikigami_ids[debug_opt_shikigami.selected]
			var tier := debug_opt_tier.selected
			controller.draw_engine.enqueue_forced_draw(sid, tier)
			_append_log("[Debug] 已預約下次抽卡：%s(%s)" % [GameDatabase.shikigami_by_id[sid].display_name, Enums.tier_name(tier)])
	)
	v.add_child(b_force)

	var b_block_test := Button.new()
	b_block_test.text = "測試異常堵路兜底"
	b_block_test.pressed.connect(func():
		if controller != null:
			var sp := controller.map_data.spawn_cell
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				controller.force_block_cell_for_debug(sp + offset)
			controller.ensure_path_or_break_blockers()
	)
	v.add_child(b_block_test)

func apply_safe_area_insets(left_i: float, top_i: float, right_i: float, bottom_i: float) -> void:
	_safe_left = left_i
	_safe_top = top_i
	_safe_right = right_i
	_safe_bottom = bottom_i
	if top_bar != null:
		top_bar.offset_left = left_i
		top_bar.offset_top = top_i
		top_bar.offset_right = -right_i
		top_bar.offset_bottom = 46.0 + top_i
	if sidebar != null:
		sidebar.offset_left = -340.0 - right_i
		sidebar.offset_right = -right_i
		sidebar.offset_top = 48.0 + top_i
		sidebar.offset_bottom = -bottom_i
	if zoom_bar != null:
		zoom_bar.offset_left = 14.0 + left_i
		zoom_bar.offset_right = 232.0 + left_i
		zoom_bar.offset_top = -52.0 - bottom_i
		zoom_bar.offset_bottom = -10.0 - bottom_i
	if tutorial_banner != null:
		tutorial_banner.position = Vector2(14.0 + left_i, 52.0 + top_i)
	if debug_panel != null:
		debug_panel.position = Vector2(14.0 + left_i, 92.0 + top_i)

func close_top_overlay_if_any() -> bool:
	if codex_overlay != null and codex_overlay.visible:
		codex_overlay.close_overlay()
		return true
	if meta_overlay != null and meta_overlay.visible:
		meta_overlay.close_overlay()
		return true
	if debug_panel != null and debug_panel.visible:
		debug_panel.visible = false
		return true
	return false

func _open_meta_shrine() -> void:
	if controller != null and controller.meta_profile != null:
		meta_overlay.open(controller.meta_profile)

func _open_codex() -> void:
	if controller != null and controller.meta_profile != null:
		codex_overlay.open(controller.meta_profile, controller)

func _toggle_bgm() -> void:
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_bgm_mute()
	if controller != null and controller.meta_profile != null:
		controller.meta_profile.bgm_muted = is_muted
		emit_signal("meta_profile_changed")
	refresh_ui()

func _toggle_sfx() -> void:
	if SoundManager == null:
		return
	var is_muted := SoundManager.toggle_mute()
	if controller != null and controller.meta_profile != null:
		controller.meta_profile.sfx_muted = is_muted
		emit_signal("meta_profile_changed")
	refresh_ui()

func _on_highlight_recipe_requested(recipe_id: String, tower_ids: Array[int]) -> void:
	_active_highlight_recipe_id = recipe_id
	if board_view != null:
		board_view.set_highlighted_recipe_towers(tower_ids)
	btn_clear_hl.visible = not tower_ids.is_empty()

func _clear_recipe_highlight() -> void:
	_active_highlight_recipe_id = ""
	if board_view != null:
		board_view.clear_recipe_highlights()
	btn_clear_hl.visible = false

func _on_tower_selected(instance_id: int) -> void:
	_insp_tower_id = instance_id
	_refresh_inspector_card()

func _refresh_inspector_card() -> void:
	if controller == null or _insp_tower_id == -1:
		inspector_card.visible = false
		return
	var t := controller.get_tower_by_id(_insp_tower_id)
	if t == null:
		_insp_tower_id = -1
		inspector_card.visible = false
		return
	var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	if sd == null:
		inspector_card.visible = false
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

	var meta_lv: int = GameDatabase.get_effective_meta_level(t.shikigami_id, controller.meta_profile)
	var dmg: float = sd.get_damage_for_tier(t.tier, meta_lv)
	var dps: float = sd.get_dps_for_tier(t.tier, meta_lv)
	lbl_insp_title.text = "【%s】%s（%s）@ %s" % [sd.kanji_seal, sd.display_name, Enums.tier_name(t.tier), str(t.cell)]
	lbl_insp_stats.text = "攻擊:%.0f ｜ 攻速:%.2f/s ｜ DPS:%.0f ｜ 射程:%.1f" % [dmg, sd.attack_speed, dps, sd.attack_range]
	lbl_insp_desc.text = "%s（%s）" % [sd.description, Enums.target_mode_name(sd.target_mode)]
	lbl_insp_perf.text = "累計傷害：%.0f ｜ 擊破穢鬼：%d" % [t.total_damage_dealt, t.kills]
	btn_insp_priority.text = "索敵：%s" % Enums.target_priority_name(t.target_priority)

	# Check if this tower is part of any currently craftable recipe
	_insp_craft_recipe_id = ""
	var eval := controller.evaluate_current_recipes()
	for entry in eval["craftable"]:
		if entry["matched_ids"].has(t.instance_id):
			_insp_craft_recipe_id = entry["recipe"].id
			btn_insp_craft.text = "★ 結印:%s" % entry["recipe"].display_name
			break
	btn_insp_craft.visible = not _insp_craft_recipe_id.is_empty()

func _on_pending_cell_changed(cell: Vector2i, preview_info: Dictionary) -> void:
	if cell.x < 0:
		btn_confirm_place.visible = false
		return
	var valid := bool(preview_info.get("valid", false))
	btn_confirm_place.visible = true
	btn_confirm_place.disabled = not valid
	if valid:
		var d: int = int(preview_info.get("delta_steps", 0))
		var d_txt := "+%d 步" % d if d > 0 else ("%d 步" % d if d < 0 else "步數不變")
		btn_confirm_place.text = "確認落子 %s（路徑 %s）" % [str(cell), d_txt]
	else:
		btn_confirm_place.text = "不可落子：%s" % str(preview_info.get("reason", ""))

func _on_board_candidate_clicked(instance_id: int) -> void:
	if controller != null and controller.phase == Enums.RunPhase.PICK:
		controller.keep_candidate(instance_id)

func _on_board_view_changed(zoom_val: float) -> void:
	if lbl_zoom_pct != null:
		lbl_zoom_pct.text = "%d%%" % int(roundf(zoom_val * 100.0))

func _on_run_finished(victory: bool, magatama_earned: int) -> void:
	if result_overlay != null:
		result_overlay.show_result(controller, victory, magatama_earned)

func _on_wave_cleared_tutorial(cleared_wave: int) -> void:
	if cleared_wave >= 1 and controller != null and controller.meta_profile != null and not controller.meta_profile.tutorial_completed:
		_dismiss_tutorial()

func _dismiss_tutorial() -> void:
	if controller != null and controller.meta_profile != null:
		controller.meta_profile.tutorial_completed = true
		emit_signal("meta_profile_changed")
	if tutorial_banner != null:
		tutorial_banner.visible = false

func _append_log(msg: String) -> void:
	if lbl_log != null:
		lbl_log.append_text(msg + "\n")

func refresh_ui() -> void:
	if controller == null or controller.map_data == null:
		return
	var mag := controller.meta_profile.magatama if controller.meta_profile != null else 0
	var wave_str := "W%d(無盡)" % controller.wave_number if controller.endless_mode else "W%d/%d" % [controller.wave_number, GameDatabase.STANDARD_MAX_WAVE]
	lbl_status.text = "%s ｜ %s ｜ 結界:%d/%d ｜ 靈力:%d ｜ 勾玉:%d ｜ %s" % [
		controller.map_data.display_name,
		wave_str,
		controller.shrine_hp,
		controller.max_shrine_hp,
		controller.spirit,
		mag,
		Enums.phase_name(controller.phase),
	]
	btn_speed.text = "倍速 %dx" % int(controller.battle_speed)
	btn_pause.text = "繼續" if controller.is_paused else "暫停"
	btn_pause.disabled = (controller.phase != Enums.RunPhase.COMBAT)
	if controller.is_paused and controller.phase == Enums.RunPhase.COMBAT:
		SumiTheme.style_accent_button(btn_pause, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	else:
		btn_pause.remove_theme_stylebox_override("normal")
		btn_pause.remove_theme_stylebox_override("hover")
		btn_pause.remove_theme_stylebox_override("pressed")
		btn_pause.remove_theme_color_override("font_color")
	if SoundManager != null:
		btn_bgm.text = "音樂:關" if SoundManager.bgm_muted else "音樂:開"
		btn_sfx.text = "音效:關" if SoundManager.muted else "音效:開"

	# Refresh active recipe board highlight if still active
	if not _active_highlight_recipe_id.is_empty():
		var ids := controller.get_recipe_matching_tower_ids(_active_highlight_recipe_id)
		if board_view != null:
			board_view.set_highlighted_recipe_towers(ids)
		btn_clear_hl.visible = not ids.is_empty()
		if ids.is_empty():
			_active_highlight_recipe_id = ""

	_refresh_inspector_card()

	# 3-step onboarding tutorial banner on Wave 1 for first-time players
	var show_tut := (
		controller.meta_profile != null
		and not controller.meta_profile.tutorial_completed
		and controller.wave_number == 1
		and (controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK or controller.phase == Enums.RunPhase.COMBAT)
	)
	tutorial_banner.visible = show_tut
	if show_tut:
		match controller.phase:
			Enums.RunPhase.BUILD:
				lbl_tutorial_text.text = "【新手引導 1/3】點擊空格預覽步數，再點一次落子（放滿 4 隻）"
			Enums.RunPhase.PICK:
				lbl_tutorial_text.text = "【新手引導 2/3】選留 1 隻式神（2 同可直合升階），其餘 3 隻化為石燈繞迷宮！"
			Enums.RunPhase.COMBAT:
				lbl_tutorial_text.text = "【新手引導 3/3】戰鬥中可點擊式神切換索敵、升召喚陣或臨場結印大妖怪！"

	# Air-wave forecast banner during BUILD / PICK
	var upcoming := controller.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK):
		lbl_air_warning.position = Vector2(14.0 + _safe_left, (102.0 if show_tut else 52.0) + _safe_top)
		lbl_air_warning_text.text = "【空軍預警】第 %d 波「%s」將無視石燈直線飛越鳥居！" % [upcoming.wave_number, upcoming.enemy_name]
		lbl_air_warning.visible = true
	else:
		lbl_air_warning.visible = false

	# Summon array upgrade (enabled in BUILD, PICK, and COMBAT!)
	var up_cost := GameDatabase.get_summon_upgrade_cost(controller.summon_level)
	if up_cost < 0:
		btn_upgrade_summon.text = "召喚陣 Lv.%d (滿)" % controller.summon_level
		btn_upgrade_summon.disabled = true
	else:
		btn_upgrade_summon.text = "升召喚陣 Lv.%d→%d (%d)" % [controller.summon_level, controller.summon_level + 1, up_cost]
		btn_upgrade_summon.disabled = controller.spirit < up_cost or controller.phase == Enums.RunPhase.VICTORY or controller.phase == Enums.RunPhase.DEFEAT

	# Lantern removal (strictly locked in COMBAT)
	var is_combat := controller.phase == Enums.RunPhase.COMBAT
	btn_remove_lantern.disabled = is_combat or controller.spirit < GameDatabase.LANTERN_REMOVE_COST
	if is_combat:
		btn_remove_lantern.text = "迷宮已鎖定"
	else:
		btn_remove_lantern.text = "取消拆燈" if (board_view != null and board_view.remove_lantern_mode) else "拆石燈(15)"

	# Phase hint & candidate / merge / reroll buttons
	for c in box_candidates.get_children():
		c.queue_free()
	for c in box_merges.get_children():
		c.queue_free()

	var cands := controller.get_candidates()
	btn_reroll.visible = (controller.phase == Enums.RunPhase.PICK)
	btn_reroll.text = "改命重抽（剩餘 %d 次）" % controller.rerolls_remaining
	btn_reroll.disabled = controller.rerolls_remaining <= 0
	btn_endless.visible = (controller.phase == Enums.RunPhase.VICTORY)

	match controller.phase:
		Enums.RunPhase.BUILD:
			lbl_phase_hint.text = "佈陣中（%d/4）：點擊空格預覽迷宮步數，再點確認落子；點擊已有式神可檢視射程與索敵。" % cands.size()
		Enums.RunPhase.PICK:
			lbl_phase_hint.text = "請選擇保留 1 隻式神（其餘 3 隻化為封印石燈）："
			for cand in cands:
				var sd: ShikigamiData = GameDatabase.shikigami_by_id[cand.shikigami_id]
				var b := Button.new()
				b.text = "保留 %s（%s）@ %s" % [sd.display_name, Enums.tier_name(cand.tier), str(cand.cell)]
				b.custom_minimum_size = Vector2(0, 40)
				b.pressed.connect(func(): controller.keep_candidate(cand.instance_id))
				box_candidates.add_child(b)

			var merges := SynthesisEngine.get_same_round_merge_options(cands)
			for m in merges:
				var sd: ShikigamiData = GameDatabase.shikigami_by_id[m["shikigami_id"]]
				var b := Button.new()
				var step_txt := "4同跳2階" if int(m["upgrade_steps"]) == 2 else "2同升1階"
				b.text = "【%s】合為 %s（%s）" % [step_txt, sd.display_name, Enums.tier_name(int(m["to_tier"]))]
				b.custom_minimum_size = Vector2(0, 42)
				SumiTheme.style_accent_button(b, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
				var target_id: int = int(m["matching_ids"][0])
				var steps: int = int(m["upgrade_steps"])
				b.pressed.connect(func(): controller.same_round_merge(target_id, steps))
				box_merges.add_child(b)
		Enums.RunPhase.COMBAT:
			lbl_phase_hint.text = "百鬼夜行中：迷宮已鎖定，仍可點擊式神調整索敵、臨場結印或升級召喚陣！"
		Enums.RunPhase.VICTORY:
			lbl_phase_hint.text = "結界圓滿！已通關 20 波，可進入無盡模式或返回主選單。"
		Enums.RunPhase.DEFEAT:
			lbl_phase_hint.text = "結界破碎！已獲得勾玉，可先到「神龕」強化後再開新局。"

	# Recipe highlights (craftable + missing_one, clickable to highlight board materials)
	for c in box_recipes.get_children():
		c.queue_free()
	var eval := controller.evaluate_current_recipes()
	for entry in eval["craftable"]:
		var r: RecipeData = entry["recipe"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		box_recipes.add_child(row)

		var b := Button.new()
		b.text = "★ 立即結印：%s" % r.display_name
		b.custom_minimum_size = Vector2(0, 42)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SumiTheme.style_accent_button(b, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		b.pressed.connect(func(): controller.synthesize_recipe(r.id))
		row.add_child(b)

		var b_hl := Button.new()
		b_hl.text = "定位"
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_hl.pressed.connect(func(): _on_highlight_recipe_requested(r.id, ids))
		row.add_child(b_hl)

	for entry in eval["missing_one"]:
		var r: RecipeData = entry["recipe"]
		var miss: Dictionary = entry["missing_ingredient"]
		var m_sd: ShikigamiData = GameDatabase.shikigami_by_id[miss["shikigami_id"]]
		var b_m := Button.new()
		b_m.text = "○ %s（差：%s・%s）" % [r.display_name, m_sd.display_name, Enums.tier_name(int(miss["tier"]))]
		b_m.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_m.pressed.connect(func(): _on_highlight_recipe_requested(r.id, ids))
		box_recipes.add_child(b_m)

	if eval["craftable"].is_empty() and eval["missing_one"].is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "（尚無可結印或差一隻的配方，可開「圖鑑」查看全配方）"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		box_recipes.add_child(empty_lbl)
