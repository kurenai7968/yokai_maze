class_name MetaShrineOverlay
extends Control

signal closed
signal meta_profile_changed

var _profile: MetaProfile
var _margin: MarginContainer
var _card: PanelContainer
var _scroll: ScrollContainer
var _content: VBoxContainer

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

func open(profile: MetaProfile) -> void:
	GameDatabase.initialize_if_needed()
	_profile = profile if profile != null else SaveManager.current_profile
	_apply_card_size()
	visible = true
	refresh()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	MobileUX.pop_in(_card, 0.16)

func close_overlay() -> void:
	MobileUX.haptic_tap()
	MobileUX.restore_pop_visuals(_card)
	visible = false
	emit_signal("closed")

func _clear_vbox(box: VBoxContainer) -> void:
	if box == null:
		return
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _build_ui() -> void:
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

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root.add_child(hdr)

	var title := Label.new()
	title.text = "【陰陽神龕・局外養成】"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "關閉 ×"
	btn_close.custom_minimum_size = Vector2(96, 44)
	btn_close.pressed.connect(close_overlay)
	hdr.add_child(btn_close)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content)

func refresh() -> void:
	_clear_vbox(_content)
	GameDatabase.initialize_if_needed()
	if _profile == null:
		_profile = SaveManager.current_profile
	if _profile == null:
		return
	var prof := _profile

	var summary := Label.new()
	summary.text = "持有勾玉：%d ｜ 改命次數：%d ｜ 祈願御守槽：%d（倍率 +%d%%）" % [
		prof.magatama,
		prof.get_max_rerolls(),
		prof.talisman_slot_count,
		int(roundf(prof.get_talisman_bonus_multiplier() * 100.0)),
	]
	summary.add_theme_font_size_override("font_size", 15)
	summary.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	_content.add_child(summary)

	# Global upgrades row
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 8)
	_content.add_child(g_row)

	var b_rr := Button.new()
	var rr_cost := prof.get_reroll_upgrade_cost()
	b_rr.text = "改命次數+1 (%d玉)" % rr_cost if rr_cost >= 0 else "改命已滿"
	b_rr.disabled = rr_cost < 0 or prof.magatama < rr_cost
	b_rr.pressed.connect(func():
		if prof.upgrade_reroll_count():
			_notify_upgrade()
	)
	g_row.add_child(b_rr)

	var b_slot := Button.new()
	var sl_cost := prof.get_talisman_slot_upgrade_cost()
	b_slot.text = "御守槽+1 (%d玉)" % sl_cost if sl_cost >= 0 else "御守槽已滿"
	b_slot.disabled = sl_cost < 0 or prof.magatama < sl_cost
	b_slot.pressed.connect(func():
		if prof.upgrade_talisman_slots():
			_notify_upgrade()
	)
	g_row.add_child(b_slot)

	var b_pow := Button.new()
	var pw_cost := prof.get_talisman_power_upgrade_cost()
	b_pow.text = "御守倍率+20%% (%d玉)" % pw_cost if pw_cost >= 0 else "倍率已滿"
	b_pow.disabled = pw_cost < 0 or prof.magatama < pw_cost
	b_pow.pressed.connect(func():
		if prof.upgrade_talisman_power():
			_notify_upgrade()
	)
	g_row.add_child(b_pow)

	var b_reset := Button.new()
	b_reset.text = "免費重置權重天賦 (+%d玉)" % prof.weight_talent_spent
	b_reset.disabled = prof.weight_talent_spent <= 0
	b_reset.pressed.connect(func():
		prof.reset_weight_talents()
		_notify_upgrade()
	)
	g_row.add_child(b_reset)

	_content.add_child(HSeparator.new())

	var s_hdr := Label.new()
	s_hdr.text = "基礎式神（永久攻擊強化 / 永久權重天賦 / 出戰祈願御守）"
	s_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_content.add_child(s_hdr)

	for sid in GameDatabase.base_shikigami_ids:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[sid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_content.add_child(row)

		var lbl := Label.new()
		lbl.text = "【%s】%s  攻Lv.%d (+%d%%) ｜ 權重Lv.%d" % [
			sd.kanji_seal,
			sd.display_name,
			prof.get_tower_upgrade_level(sid),
			prof.get_tower_upgrade_level(sid) * 12,
			prof.get_weight_talent_level(sid),
		]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_atk := Button.new()
		var atk_cost := prof.get_tower_upgrade_cost(sid)
		b_atk.text = "強攻(%d)" % atk_cost if atk_cost >= 0 else "滿"
		b_atk.disabled = atk_cost < 0 or prof.magatama < atk_cost
		b_atk.pressed.connect(func():
			if prof.upgrade_tower(sid):
				_notify_upgrade()
		)
		row.add_child(b_atk)

		var b_wt := Button.new()
		var wt_cost := prof.get_weight_talent_cost(sid)
		b_wt.text = "抽率+(%d)" % wt_cost if wt_cost >= 0 else "滿"
		b_wt.disabled = wt_cost < 0 or prof.magatama < wt_cost
		b_wt.pressed.connect(func():
			if prof.upgrade_weight_talent(sid):
				_notify_upgrade()
		)
		row.add_child(b_wt)

		var b_tal := Button.new()
		var equipped := prof.equipped_talismans.has(sid)
		b_tal.text = "★ 已戴御守" if equipped else "裝備御守"
		if equipped:
			SumiTheme.style_accent_button(b_tal, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		b_tal.pressed.connect(func():
			var next_eq := prof.equipped_talismans.duplicate()
			if equipped:
				next_eq.erase(sid)
			else:
				if next_eq.size() >= prof.talisman_slot_count:
					next_eq.pop_front()
				next_eq.append(sid)
			prof.set_equipped_talismans(next_eq)
			_notify_upgrade()
		)
		row.add_child(b_tal)

	_content.add_child(HSeparator.new())

	var r_hdr := Label.new()
	r_hdr.text = "神明結印解鎖（3 隻終極配方）"
	r_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_content.add_child(r_hdr)

	for r in GameDatabase.recipes_ordered:
		if r.unlocked_by_default:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_content.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s：%s" % [r.display_name, r.format_ingredients_text(GameDatabase.shikigami_by_id)]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_ul := Button.new()
		if prof.is_recipe_unlocked(r.id):
			b_ul.text = "已解鎖"
			b_ul.disabled = true
		else:
			b_ul.text = "解鎖(%d玉)" % r.unlock_cost_magatama
			b_ul.disabled = prof.magatama < r.unlock_cost_magatama
			if not b_ul.disabled:
				SumiTheme.style_accent_button(b_ul, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
			b_ul.pressed.connect(func():
				if prof.unlock_recipe(r):
					_notify_upgrade()
			)
		row.add_child(b_ul)

func _notify_upgrade() -> void:
	if SoundManager != null:
		SoundManager.play("upgrade")
	emit_signal("meta_profile_changed")
	refresh()
