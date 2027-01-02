class_name ResultOverlay
extends ModalBase

signal request_continue_endless
signal request_open_shrine
signal request_restart
signal request_return_menu

var _lbl_banner: Label
var _lbl_summary: Label
var _mvp_list: VBoxContainer
var _btn_endless: Button

func _is_backdrop_closeable() -> bool:
	return false

func _get_dim_color() -> Color:
	return Color(0.12, 0.10, 0.08, 0.62)

func _get_safe_area_padding() -> Vector4i:
	return Vector4i(44, 24, 44, 24)

func _get_card_panel_style() -> StyleBox:
	return SumiTheme.make_scroll_panel_style(24.0, 0.98)

func _get_pop_duration() -> float:
	return 0.20

func show_result(scope: BattleScope, victory: bool, magatama_earned: int) -> void:
	if scope == null:
		return
	MobileUX.haptic_heavy()

	if victory:
		_lbl_banner.text = "【結界圓滿・大捷】"
		_lbl_banner.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.12))
	else:
		_lbl_banner.text = "【結界破碎・再接再厲】"
		_lbl_banner.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)

	var map_name: String = scope.state.map_data.display_name if scope.state.map_data != null else ""
	var total_mag: int = scope.state.meta_profile.magatama if scope.state.meta_profile != null else 0
	var cleared_waves: int = scope.state.wave_number if victory else maxi(0, scope.state.wave_number - 1)
	var mult: float = scope.state.map_data.magatama_multiplier if scope.state.map_data != null else 1.0
	var mult_badge: String = "（×%.2f）" % mult if mult > 1.0 else ""
	_lbl_summary.text = "結界：%s ｜ 通過波次：第 %d 波 ｜ 獲得勾玉：+%d%s（總持有 %d）" % [
		map_name,
		cleared_waves,
		magatama_earned,
		mult_badge,
		total_mag,
	]

	_btn_endless.visible = victory and (scope.state.phase == Enums.RunPhase.VICTORY)
	_rebuild_mvp_list(scope)
	_show_modal_card()

func hide_overlay() -> void:
	MobileUX.restore_pop_visuals(_card)
	visible = false

func _build_card_content(root: VBoxContainer) -> void:
	_lbl_banner = Label.new()
	_lbl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner.add_theme_font_size_override("font_size", 26)
	root.add_child(_lbl_banner)

	_lbl_summary = Label.new()
	_lbl_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_summary.add_theme_font_size_override("font_size", 15)
	_lbl_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_lbl_summary)

	root.add_child(HSeparator.new())

	var mvp_hdr := Label.new()
	mvp_hdr.text = "本局 MVP 式神傷害排行"
	mvp_hdr.add_theme_font_size_override("font_size", 16)
	mvp_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	root.add_child(mvp_hdr)

	_mvp_list = VBoxContainer.new()
	_mvp_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mvp_list.add_theme_constant_override("separation", 6)
	root.add_child(_mvp_list)

	root.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	root.add_child(btn_row)

	_btn_endless = Button.new()
	_btn_endless.text = "進入無盡模式"
	_btn_endless.custom_minimum_size = Vector2(0, 50)
	_btn_endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_endless, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
	_btn_endless.pressed.connect(func():
		hide_overlay()
		emit_signal("request_continue_endless")
	)
	btn_row.add_child(_btn_endless)

	var btn_shrine := Button.new()
	btn_shrine.text = "神龕強化"
	btn_shrine.custom_minimum_size = Vector2(0, 50)
	btn_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	btn_shrine.pressed.connect(func(): emit_signal("request_open_shrine"))
	btn_row.add_child(btn_shrine)

	var btn_retry := Button.new()
	btn_retry.text = "再戰一局"
	btn_retry.custom_minimum_size = Vector2(0, 50)
	btn_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(btn_retry, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_retry.pressed.connect(func():
		hide_overlay()
		emit_signal("request_restart")
	)
	btn_row.add_child(btn_retry)

	var btn_menu := Button.new()
	btn_menu.text = "返回主選單"
	btn_menu.custom_minimum_size = Vector2(0, 50)
	btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_menu.pressed.connect(func():
		hide_overlay()
		emit_signal("request_return_menu")
	)
	btn_row.add_child(btn_menu)

func _rebuild_mvp_list(scope: BattleScope) -> void:
	for c in _mvp_list.get_children():
		c.queue_free()

	var mvps := scope.state.get_mvp_towers(4)
	if mvps.is_empty():
		var empty := Label.new()
		empty.text = "（本局尚無式神傷害紀錄）"
		empty.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		_mvp_list.add_child(empty)
		return

	var total_all: float = 0.0
	for t in scope.state.get_permanent_towers():
		total_all += t.total_damage_dealt
	var top_dmg: float = maxf(1.0, mvps[0].total_damage_dealt)

	for idx in range(mvps.size()):
		var t: TowerInstance = mvps[idx]
		var sd: ShikigamiData = App.data_repo.shikigami_by_id.get(t.shikigami_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_mvp_list.add_child(row)

		# Portrait badge
		var p_box := PanelContainer.new()
		p_box.custom_minimum_size = Vector2(44, 44)
		p_box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), Enums.tier_color(t.tier), 2, 22, 2))
		row.add_child(p_box)

		var portrait := App.asset_repo.get_shikigami_portrait(t.shikigami_id) if App != null and App.asset_repo != null else null
		if portrait != null:
			var tr := TextureRect.new()
			tr.texture = portrait
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_box.add_child(tr)
		else:
			var kl := Label.new()
			kl.text = sd.kanji_seal if sd != null else "?"
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p_box.add_child(kl)

		# Info + damage bar
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		row.add_child(info)

		var pct: float = (t.total_damage_dealt / maxf(1.0, total_all)) * 100.0
		var lbl := Label.new()
		var rank_prefix := "★ MVP " if idx == 0 else "#%d " % (idx + 1)
		lbl.text = "%s%s（%s） — 總傷 %.0f（%.0f%%）｜ 擊破 %d" % [
			rank_prefix,
			sd.display_name if sd != null else t.shikigami_id,
			Enums.tier_name(t.tier),
			t.total_damage_dealt,
			pct,
			t.kills,
		]
		if idx == 0:
			lbl.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
		info.add_child(lbl)

		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.max_value = top_dmg
		bar.value = t.total_damage_dealt
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = SumiTheme.COL_VERMILION if idx == 0 else SumiTheme.COL_GOLD
		fill_sb.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill_sb)
		info.add_child(bar)
