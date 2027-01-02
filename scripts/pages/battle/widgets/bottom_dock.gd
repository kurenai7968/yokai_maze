class_name BottomDock
extends Control

signal ui_refresh_requested
signal continue_endless_requested

var btn_upgrade_summon: Button
var btn_undo_candidate: Button
var btn_skip_wave: Button
var btn_remove_lantern: Button
var btn_endless: Button
var _btn_undo_pick: Button
var _btn_reroll: Button

var _pick_dock: PanelContainer
var _pick_merge_row: HBoxContainer
var _pick_cards_row: HBoxContainer
var _action_dock: PanelContainer
var _host: VBoxContainer

var _scope: BattleScope
var _board_view: BoardView

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

func _get_minimum_size() -> Vector2:
	if _host == null:
		return Vector2.ZERO
	return _host.get_combined_minimum_size()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _host != null:
		_host.size = size
		_host.position = Vector2.ZERO

func _build_ui() -> void:
	_host = VBoxContainer.new()
	_host.alignment = BoxContainer.ALIGNMENT_END
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_theme_constant_override("separation", 8)
	add_child(_host)

	var pick_center := CenterContainer.new()
	pick_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(pick_center)

	_pick_dock = PanelContainer.new()
	_pick_dock.add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_GOLD, 2, 18, 10, 10))
	_pick_dock.visible = false
	pick_center.add_child(_pick_dock)

	var pick_v := VBoxContainer.new()
	pick_v.alignment = BoxContainer.ALIGNMENT_CENTER
	pick_v.add_theme_constant_override("separation", 6)
	_pick_dock.add_child(pick_v)

	_pick_merge_row = HBoxContainer.new()
	_pick_merge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pick_merge_row.add_theme_constant_override("separation", 8)
	_pick_merge_row.visible = false
	pick_v.add_child(_pick_merge_row)

	var pick_outer := HBoxContainer.new()
	pick_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	pick_outer.add_theme_constant_override("separation", 8)
	pick_v.add_child(pick_outer)

	_pick_cards_row = HBoxContainer.new()
	_pick_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pick_cards_row.add_theme_constant_override("separation", 6)
	pick_outer.add_child(_pick_cards_row)

	_btn_undo_pick = Button.new()
	_btn_undo_pick.text = App.l10n.t("dock.undo_pick") if App != null and App.l10n != null else "取消\n重放"
	_btn_undo_pick.custom_minimum_size = Vector2(68, 68)
	_btn_undo_pick.pressed.connect(func():
		MobileUX.haptic_tap()
		if _board_view != null:
			_board_view.clear_pending()
			_board_view.select_tower(-1)
		if _scope != null:
			_scope.build_pick.cancel_last_candidate()
	)
	pick_outer.add_child(_btn_undo_pick)

	_btn_reroll = Button.new()
	_btn_reroll.text = App.l10n.t("dock.reroll_default") if App != null and App.l10n != null else "改命\n重抽"
	_btn_reroll.custom_minimum_size = Vector2(84, 68)
	SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 12)
	_btn_reroll.pressed.connect(func():
		MobileUX.haptic_confirm()
		if _scope != null:
			_scope.build_pick.reroll_candidates()
	)
	pick_outer.add_child(_btn_reroll)

	var act_center := CenterContainer.new()
	act_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(act_center)

	_action_dock = PanelContainer.new()
	_action_dock.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INK_BORDER, 2, 12, 6))
	act_center.add_child(_action_dock)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	_action_dock.add_child(act_row)

	btn_upgrade_summon = Button.new()
	btn_upgrade_summon.custom_minimum_size = Vector2(160, 46)
	btn_upgrade_summon.pressed.connect(func():
		MobileUX.haptic_confirm()
		if _scope != null:
			_scope.economy.upgrade_summon_array()
	)
	act_row.add_child(btn_upgrade_summon)

	btn_undo_candidate = Button.new()
	btn_undo_candidate.text = App.l10n.t("dock.undo_candidate") if App != null and App.l10n != null else "取消落子"
	btn_undo_candidate.custom_minimum_size = Vector2(104, 46)
	btn_undo_candidate.visible = false
	btn_undo_candidate.pressed.connect(func():
		MobileUX.haptic_tap()
		if _board_view != null:
			_board_view.clear_pending()
			_board_view.select_tower(-1)
		if _scope != null:
			_scope.build_pick.cancel_last_candidate()
	)
	act_row.add_child(btn_undo_candidate)

	btn_skip_wave = Button.new()
	btn_skip_wave.text = App.l10n.t("dock.skip_wave_now") if App != null and App.l10n != null else "直接開戰"
	btn_skip_wave.custom_minimum_size = Vector2(126, 46)
	SumiTheme.style_accent_button(btn_skip_wave, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 12)
	btn_skip_wave.pressed.connect(func():
		MobileUX.haptic_confirm()
		if _board_view != null:
			_board_view.clear_pending()
		if _scope != null:
			_scope.build_pick.start_wave_early(false)
	)
	act_row.add_child(btn_skip_wave)

	btn_remove_lantern = Button.new()
	btn_remove_lantern.text = App.l10n.t("dock.remove_lantern", {"cost": 15}) if App != null and App.l10n != null else "拆石燈(15)"
	btn_remove_lantern.custom_minimum_size = Vector2(118, 46)
	btn_remove_lantern.pressed.connect(func():
		MobileUX.haptic_tap()
		if _board_view != null and _scope != null and _scope.state.phase != Enums.RunPhase.COMBAT:
			_board_view.remove_lantern_mode = not _board_view.remove_lantern_mode
			_board_view.queue_redraw()
			emit_signal("ui_refresh_requested")
	)
	act_row.add_child(btn_remove_lantern)

	btn_endless = Button.new()
	btn_endless.text = App.l10n.t("dock.endless_btn") if App != null and App.l10n != null else "無盡模式 (W21+)"
	btn_endless.custom_minimum_size = Vector2(160, 46)
	btn_endless.visible = false
	SumiTheme.style_accent_button(btn_endless, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
	btn_endless.pressed.connect(func():
		MobileUX.haptic_confirm()
		emit_signal("continue_endless_requested")
	)
	act_row.add_child(btn_endless)

func apply_safe_area_insets(_left_i: float, _top_i: float, _right_i: float, _bottom_i: float) -> void:
	pass

func refresh(scope: BattleScope, board_view: BoardView, inspector_visible: bool) -> void:
	_scope = scope
	_board_view = board_view
	if _scope == null:
		return
	App.initialize_if_needed()
	var cands := _scope.state.get_candidates()
	var is_combat := (_scope.state.phase == Enums.RunPhase.COMBAT)

	var up_cost := App.balance.get_summon_upgrade_cost(_scope.state.summon_level)
	var cur_aura_pct: int = int(roundf((App.balance.get_barrier_damage_multiplier(_scope.state.summon_level) - 1.0) * 100.0))
	btn_upgrade_summon.text = App.l10n.t("dock.upgrade_summon", {
		"lv": _scope.state.summon_level,
		"pct": cur_aura_pct,
		"cost": up_cost,
	})
	if btn_undo_candidate != null:
		btn_undo_candidate.text = App.l10n.t("dock.undo_candidate")
	if _btn_undo_pick != null:
		_btn_undo_pick.text = App.l10n.t("dock.undo_pick")
	if btn_endless != null:
		btn_endless.text = App.l10n.t("dock.endless_btn")
	btn_upgrade_summon.disabled = _scope.state.spirit < up_cost or _scope.state.phase == Enums.RunPhase.VICTORY or _scope.state.phase == Enums.RunPhase.DEFEAT

	if btn_undo_candidate != null:
		btn_undo_candidate.visible = (_scope.state.phase == Enums.RunPhase.BUILD and not cands.is_empty())

	if btn_skip_wave != null:
		btn_skip_wave.visible = (_scope.state.phase == Enums.RunPhase.BUILD)
		var comp: int = _scope.build_pick.get_skip_build_compensation()
		btn_skip_wave.text = App.l10n.t("dock.skip_wave_gain", {"gain": comp}) if comp > 0 else App.l10n.t("dock.skip_wave_now")

	btn_remove_lantern.visible = not is_combat and _scope.state.phase != Enums.RunPhase.VICTORY and _scope.state.phase != Enums.RunPhase.DEFEAT
	btn_remove_lantern.disabled = _scope.state.spirit < App.balance.lantern_remove_cost
	if _board_view != null and _board_view.remove_lantern_mode:
		btn_remove_lantern.text = App.l10n.t("dock.cancel_remove_lantern")
		SumiTheme.style_accent_button(btn_remove_lantern, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	else:
		btn_remove_lantern.text = App.l10n.t("dock.remove_lantern", {"cost": App.balance.lantern_remove_cost})
		btn_remove_lantern.remove_theme_stylebox_override("normal")
		btn_remove_lantern.remove_theme_stylebox_override("hover")
		btn_remove_lantern.remove_theme_stylebox_override("pressed")
		btn_remove_lantern.remove_theme_color_override("font_color")

	btn_endless.visible = (_scope.state.phase == Enums.RunPhase.VICTORY)

	_rebuild_pick_cards(cands)
	sync_visibility(_scope, inspector_visible)
	update_minimum_size()

func sync_visibility(scope: BattleScope, inspector_visible: bool) -> void:
	if scope == null:
		return
	var is_pick := (scope.state.phase == Enums.RunPhase.PICK)
	if _pick_dock != null:
		_pick_dock.visible = is_pick and not inspector_visible
	if _action_dock != null:
		_action_dock.visible = not is_pick and not inspector_visible
	update_minimum_size()

func _rebuild_pick_cards(cands: Array[TowerInstance]) -> void:
	for c in _pick_cards_row.get_children():
		_pick_cards_row.remove_child(c)
		c.queue_free()
	if _pick_merge_row != null:
		for c in _pick_merge_row.get_children():
			_pick_merge_row.remove_child(c)
			c.queue_free()
		_pick_merge_row.visible = false
	if _scope == null or _scope.state.phase != Enums.RunPhase.PICK:
		return

	if _scope.state.rerolls_remaining > 0:
		_btn_reroll.text = App.l10n.t("dock.reroll_free", {"count": _scope.state.rerolls_remaining})
		_btn_reroll.disabled = false
		SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1), Color("#FAF6EE"), 12)
	else:
		var sp_cost: int = _scope.build_pick.get_next_reroll_spirit_cost()
		var can_sp_reroll: bool = _scope.build_pick.can_reroll_candidates()
		_btn_reroll.text = App.l10n.t("dock.reroll_spirit", {"cost": sp_cost})
		_btn_reroll.disabled = not can_sp_reroll
		if can_sp_reroll:
			SumiTheme.style_accent_button(_btn_reroll, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08), Color("#FAF6EE"), 12)
		else:
			_btn_reroll.remove_theme_stylebox_override("normal")
			_btn_reroll.remove_theme_stylebox_override("hover")
			_btn_reroll.remove_theme_stylebox_override("pressed")
			_btn_reroll.remove_theme_color_override("font_color")

	var merges := SynthesisService.get_same_round_merge_options(cands)
	if _pick_merge_row != null:
		_pick_merge_row.visible = not merges.is_empty()
	for m in merges:
		var sd: ShikigamiData = App.data_repo.shikigami_by_id[m["shikigami_id"]]
		var to_tier: int = int(m["to_tier"])
		var target_id: int = int(m["matching_ids"][0])
		var steps: int = int(m["upgrade_steps"])
		var badge_txt := App.l10n.t("dock.merge_4") if steps == 2 else App.l10n.t("dock.merge_2")
		var card_btn := _make_shikigami_card_button(
			sd,
			to_tier,
			"★ %s" % badge_txt,
			SumiTheme.COL_GOLD,
			func():
				MobileUX.haptic_heavy()
				_scope.build_pick.same_round_merge(target_id, steps)
		)
		if _pick_merge_row != null:
			_pick_merge_row.add_child(card_btn)
		else:
			_pick_cards_row.add_child(card_btn)

	var unlocked: Array[String] = (
		_scope.state.meta_profile.unlocked_recipes
		if _scope.state.meta_profile != null
		else App.data_repo.get_default_unlocked_recipe_ids()
	)
	var perm_towers := _scope.state.get_permanent_towers()
	var base_eval := SynthesisService.evaluate_recipes(perm_towers, App.data_repo.recipes_ordered, unlocked)
	var base_craftable_bonus: Dictionary = {}
	for b_entry in base_eval["craftable"]:
		base_craftable_bonus[b_entry["recipe"].id] = int(b_entry.get("total_infuse_bonus", 0))

	for cand in cands:
		var sd: ShikigamiData = App.data_repo.shikigami_by_id[cand.shikigami_id]
		var cid: int = cand.instance_id
		var synergy_tag: String = ""
		var synergy_col: Color = Color.TRANSPARENT
		var border_col: Color = Enums.tier_color(cand.tier)
		var cand_eval := SynthesisService.evaluate_recipes(perm_towers, App.data_repo.recipes_ordered, unlocked, cand)
		var completes_recipe := false
		for c_entry in cand_eval["craftable"]:
			if c_entry["matched_ids"].has(cid):
				var rid: String = c_entry["recipe"].id
				var c_bonus: int = int(c_entry.get("total_infuse_bonus", 0))
				if not base_craftable_bonus.has(rid) or c_bonus > int(base_craftable_bonus[rid]):
					completes_recipe = true
					break
		if completes_recipe:
			synergy_tag = "★ " + App.l10n.t("dock.recipe_ready")
			synergy_col = SumiTheme.COL_VERMILION
			border_col = SumiTheme.COL_VERMILION
		else:
			for m_entry in cand_eval["missing_one"]:
				if m_entry["matched_ids"].has(cid):
					synergy_tag = App.l10n.t("dock.recipe_match")
					synergy_col = SumiTheme.COL_GOLD
					border_col = SumiTheme.COL_GOLD
					break

		var card_btn := _make_shikigami_card_button(
			sd,
			cand.tier,
			Enums.tier_name(cand.tier),
			border_col,
			func():
				MobileUX.haptic_confirm()
				_scope.build_pick.keep_candidate(cid),
			synergy_tag,
			synergy_col
		)
		if not synergy_tag.is_empty():
			card_btn.set_meta("recipe_synergy", synergy_tag)
		_pick_cards_row.add_child(card_btn)

func _make_shikigami_card_button(sd: ShikigamiData, tier: int, sub_label: String, border_col: Color, on_press: Callable, badge_text: String = "", badge_col: Color = Color.TRANSPARENT) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(126, 68)
	btn.add_theme_stylebox_override("normal", SumiTheme.make_card(Color("#FDF9F0"), border_col, 2, 12, 6, 4))
	btn.add_theme_stylebox_override("hover", SumiTheme.make_card(Color("#F6ECD9"), SumiTheme.COL_VERMILION, 3, 12, 6, 5))
	btn.add_theme_stylebox_override("pressed", SumiTheme.make_card(Color("#EAD9BC"), SumiTheme.COL_VERMILION, 3, 12, 6, 1))
	btn.pressed.connect(on_press)

	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6.0
	h.offset_right = -6.0
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	btn.add_child(h)

	var portrait := App.asset_repo.get_shikigami_portrait(sd.id) if App.asset_repo != null else null
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.custom_minimum_size = Vector2(46, 46)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tr)
	else:
		var kl := Label.new()
		kl.text = sd.kanji_seal
		kl.add_theme_font_size_override("font_size", 22)
		kl.add_theme_color_override("font_color", sd.ink_color)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(kl)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 1)
	h.add_child(tv)

	var nl := Label.new()
	nl.text = sd.display_name
	nl.add_theme_font_size_override("font_size", 15)
	nl.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(nl)

	var sl := Label.new()
	sl.text = sub_label
	sl.add_theme_font_size_override("font_size", 12)
	sl.add_theme_color_override("font_color", Enums.tier_color(tier).darkened(0.1))
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(sl)

	if not badge_text.is_empty():
		var b_pill := PanelContainer.new()
		b_pill.name = "SynergyBadge"
		b_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pill.anchor_left = 1.0
		b_pill.anchor_right = 1.0
		b_pill.anchor_top = 0.0
		b_pill.anchor_bottom = 0.0
		b_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		b_pill.offset_right = -4.0
		b_pill.offset_top = -8.0
		var col_use := badge_col if badge_col.a > 0.0 else SumiTheme.COL_VERMILION
		b_pill.add_theme_stylebox_override("panel", SumiTheme.make_box(col_use, Color("#FAF6EE"), 1, 7, 3))
		btn.add_child(b_pill)

		var bl := Label.new()
		bl.text = badge_text
		bl.add_theme_font_size_override("font_size", 10)
		bl.add_theme_color_override("font_color", Color("#FAF6EE"))
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pill.add_child(bl)

	return btn
