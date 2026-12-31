class_name CodexOverlay
extends Control

signal closed
signal meta_profile_changed
signal highlight_recipe_requested(recipe_id: String, tower_ids: Array[int])

var _profile: MetaProfile
var _controller: RunController

var _margin: MarginContainer
var _card: PanelContainer
var _tabs: TabContainer
var _scroll_recipes: ScrollContainer
var _scroll_base: ScrollContainer
var _base_list: VBoxContainer
var _recipe_list: VBoxContainer
var _lbl_magatama: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

func _apply_safe_area() -> void:
	SafeAreaHelper.apply_to_margin_container(_margin, get_viewport(), 28, 18, 28, 18)
	_apply_card_size()

func _apply_card_size() -> void:
	if _card == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var insets := SafeAreaHelper.get_viewport_insets(get_viewport())
	var avail_w: float = maxf(280.0, vp.x - float(insets["left"]) - float(insets["right"]) - 56.0)
	var avail_h: float = maxf(240.0, vp.y - float(insets["top"]) - float(insets["bottom"]) - 36.0)
	var w: float = minf(minf(vp.x * 0.86, 920.0), avail_w)
	var h: float = minf(minf(vp.y * 0.84, 580.0), avail_h)
	_card.custom_minimum_size = Vector2(w, h)

func open(profile: MetaProfile, controller: RunController = null) -> void:
	GameDatabase.initialize_if_needed()
	_profile = profile if profile != null else SaveManager.current_profile
	_controller = controller
	_apply_card_size()
	visible = true
	if _tabs != null:
		if _tabs.current_tab < 0 or _tabs.current_tab >= _tabs.get_tab_count():
			_tabs.current_tab = 0
	refresh()
	_reset_scrolls()
	MobileUX.pop_in(_card, 0.16)

func close_overlay() -> void:
	MobileUX.haptic_tap()
	MobileUX.restore_pop_visuals(_card)
	visible = false
	emit_signal("closed")

func _reset_scrolls() -> void:
	if _scroll_recipes != null:
		_scroll_recipes.scroll_vertical = 0
	if _scroll_base != null:
		_scroll_base.scroll_vertical = 0

func _clear_vbox(box: VBoxContainer) -> void:
	if box == null:
		return
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _configure_scroll(sc: ScrollContainer) -> void:
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _build_ui() -> void:
	# Dim backdrop
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.color = Color(0.14, 0.12, 0.10, 0.55)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			dim.accept_event()
			close_overlay()
	)
	add_child(dim)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(center)

	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card.add_theme_stylebox_override("panel", SumiTheme.make_scroll_panel_style(22.0, 0.98))
	center.add_child(_card)
	_apply_card_size()

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	_card.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "【式神與百鬼結印圖鑑】"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 16)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.15))
	header.add_child(_lbl_magatama)

	var btn_close := Button.new()
	btn_close.text = "關閉 ×"
	btn_close.custom_minimum_size = Vector2(96, 44)
	btn_close.pressed.connect(close_overlay)
	header.add_child(btn_close)

	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.current_tab = 0
	root.add_child(_tabs)

	_scroll_recipes = ScrollContainer.new()
	_scroll_recipes.name = "大妖怪結印 (8)"
	_configure_scroll(_scroll_recipes)
	_tabs.add_child(_scroll_recipes)

	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 8)
	_scroll_recipes.add_child(_recipe_list)

	_scroll_base = ScrollContainer.new()
	_scroll_base.name = "基礎式神 (6)"
	_configure_scroll(_scroll_base)
	_tabs.add_child(_scroll_base)

	_base_list = VBoxContainer.new()
	_base_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_list.add_theme_constant_override("separation", 8)
	_scroll_base.add_child(_base_list)

func refresh() -> void:
	GameDatabase.initialize_if_needed()
	if _profile == null:
		_profile = SaveManager.current_profile
	if _profile == null:
		return
	_lbl_magatama.text = "持有勾玉：%d  " % _profile.magatama
	_rebuild_recipes_tab()
	_rebuild_base_tab()

func _rebuild_recipes_tab() -> void:
	_clear_vbox(_recipe_list)

	for recipe in GameDatabase.recipes_ordered:
		var res_data: ShikigamiData = GameDatabase.shikigami_by_id.get(recipe.result_tower_id)
		var unlocked: bool = _profile.is_recipe_unlocked(recipe.id)

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			SumiTheme.make_box(
				Color("#FAF5EC") if unlocked else Color("#EDE6DA"),
				res_data.ink_color if (unlocked and res_data != null) else Color("#9C9386"),
				2 if unlocked else 1,
				6,
				10
			)
		)
		_recipe_list.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_panel.add_child(hbox)

		# Seal badge (or portrait if custom art exists)
		var badge := _make_seal_badge(res_data, Enums.Tier.DIVINE, unlocked)
		hbox.add_child(badge)

		# Details
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var name_lbl := Label.new()
		var status_tag := "【已解鎖】" if unlocked else "【未解鎖・需 %d 勾玉】" % recipe.unlock_cost_magatama
		name_lbl.text = "%s  %s" % [recipe.display_name, status_tag]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", res_data.ink_color.darkened(0.1) if (unlocked and res_data != null) else SumiTheme.COL_INK_MUTED)
		info.add_child(name_lbl)

		if res_data != null:
			var stat_lbl := Label.new()
			var meta_lv := GameDatabase.get_effective_meta_level(res_data.id, _profile)
			stat_lbl.text = "%s ｜ 攻:%.0f  速:%.2f/s  DPS:%.0f  射程:%.1f  (%s)" % [
				res_data.description,
				res_data.get_damage_for_tier(Enums.Tier.DIVINE, meta_lv),
				res_data.attack_speed,
				res_data.get_dps_for_tier(Enums.Tier.DIVINE, meta_lv),
				res_data.attack_range,
				Enums.target_mode_name(res_data.target_mode),
			]
			stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(stat_lbl)

		# Ingredients line with live board possession check when in battle
		var ing_parts: PackedStringArray = []
		var matched_ids: Array[int] = []
		if _controller != null:
			matched_ids = _controller.get_recipe_matching_tower_ids(recipe.id)
		var used_check: Array[int] = []
		for ing in recipe.ingredients:
			var sid: String = ing["shikigami_id"]
			var tier: int = int(ing["tier"])
			var sd: ShikigamiData = GameDatabase.shikigami_by_id.get(sid)
			var sname := sd.display_name if sd != null else sid
			var has_it := false
			if _controller != null:
				for tid in matched_ids:
					if used_check.has(tid):
						continue
					var tw := _controller.get_tower_by_id(tid)
					if tw != null and tw.shikigami_id == sid and tw.tier >= tier:
						has_it = true
						used_check.append(tid)
						break
			var mark := "✓" if has_it else ""
			ing_parts.append("%s%s(%s+)" % [mark, sname, Enums.tier_name(tier)])

		var ing_lbl := Label.new()
		ing_lbl.text = "結印配方（最低品階以上即可，高階附注靈）：" + " + ".join(ing_parts)
		ing_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
		info.add_child(ing_lbl)

		# Right action column
		var act_col := VBoxContainer.new()
		act_col.alignment = BoxContainer.ALIGNMENT_CENTER
		act_col.add_theme_constant_override("separation", 6)
		hbox.add_child(act_col)

		if not unlocked:
			var btn_unlock := Button.new()
			btn_unlock.text = "解鎖(%d玉)" % recipe.unlock_cost_magatama
			btn_unlock.disabled = _profile.magatama < recipe.unlock_cost_magatama
			if not btn_unlock.disabled:
				SumiTheme.style_accent_button(btn_unlock, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
			btn_unlock.pressed.connect(func():
				if _profile.unlock_recipe(recipe):
					if SoundManager != null:
						SoundManager.play("upgrade")
					emit_signal("meta_profile_changed")
					refresh()
			)
			act_col.add_child(btn_unlock)
		elif _controller != null:
			var btn_hl := Button.new()
			if matched_ids.is_empty():
				btn_hl.text = "場上無材料"
				btn_hl.disabled = true
			else:
				btn_hl.text = "高亮材料(%d/%d)" % [matched_ids.size(), recipe.ingredients.size()]
				if matched_ids.size() >= recipe.ingredients.size():
					SumiTheme.style_accent_button(btn_hl, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
				btn_hl.pressed.connect(func():
					emit_signal("highlight_recipe_requested", recipe.id, matched_ids)
					close_overlay()
				)
			act_col.add_child(btn_hl)

func _rebuild_base_tab() -> void:
	_clear_vbox(_base_list)

	var tmp_draw := DrawEngine.new()
	var weights := tmp_draw.get_effective_weights(GameDatabase.base_shikigami_ids, _profile)
	var total_w: float = 0.0
	for sid in weights.keys():
		total_w += float(weights[sid])

	for sid in GameDatabase.base_shikigami_ids:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[sid]
		var meta_lv := _profile.get_tower_upgrade_level(sid)
		var wt_pct: float = (float(weights.get(sid, 100.0)) / maxf(1.0, total_w)) * 100.0
		var equipped := _profile.equipped_talismans.has(sid)

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF5EC"), sd.ink_color, 2, 6, 10))
		_base_list.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_panel.add_child(hbox)

		hbox.add_child(_make_seal_badge(sd, Enums.Tier.VERMILION, true))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var hdr := Label.new()
		var tal_tag := "【已裝備祈願御守】" if equipped else ""
		hdr.text = "%s（%s） ｜ 強化 Lv.%d ｜ 抽中占比 %.1f%% %s" % [
			sd.display_name,
			Enums.target_mode_name(sd.target_mode),
			meta_lv,
			wt_pct,
			tal_tag,
		]
		hdr.add_theme_font_size_override("font_size", 15)
		hdr.add_theme_color_override("font_color", sd.ink_color.darkened(0.1))
		info.add_child(hdr)

		var desc := Label.new()
		desc.text = "%s ｜ 攻速 %.2f/s ｜ 射程 %.1f" % [sd.description, sd.attack_speed, sd.attack_range]
		info.add_child(desc)

		var tiers_lbl := Label.new()
		tiers_lbl.text = "各階攻擊力：紙符 %.0f → 朱印 %.0f → 金印 %.0f → 神格 %.0f" % [
			sd.get_damage_for_tier(Enums.Tier.PAPER, meta_lv),
			sd.get_damage_for_tier(Enums.Tier.VERMILION, meta_lv),
			sd.get_damage_for_tier(Enums.Tier.GOLD, meta_lv),
			sd.get_damage_for_tier(Enums.Tier.DIVINE, meta_lv),
		]
		tiers_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		info.add_child(tiers_lbl)

func _make_seal_badge(sd: ShikigamiData, tier: int, unlocked: bool) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(54, 54)
	var border_col := Enums.tier_color(tier) if unlocked else Color("#9C9386")
	box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), border_col, 2, 27, 2))

	var portrait := ArtRegistry.get_shikigami_portrait(sd.id) if (sd != null and ArtRegistry != null) else null
	if portrait != null and unlocked:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(tr)
	else:
		var lbl := Label.new()
		lbl.text = sd.kanji_seal if sd != null else "?"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", sd.ink_color if (unlocked and sd != null) else Color("#9C9386"))
		box.add_child(lbl)
	return box
