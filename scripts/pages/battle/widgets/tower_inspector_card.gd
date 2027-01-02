class_name TowerInspectorCard
extends PanelContainer

signal closed
signal action_performed

var board_view: BoardView

var insp_portrait_rect: TextureRect
var insp_kanji_fallback: Label
var lbl_insp_title: Label
var lbl_insp_stats: Label
var lbl_insp_desc: Label
var lbl_insp_perf: Label
var btn_insp_priority: Button
var btn_insp_infuse: Button
var btn_insp_craft: Button
var btn_insp_keep: Button
var btn_insp_cancel: Button

var _insp_craft_recipe_id: String = ""
var _insp_tower_id: int = -1
var _scope: BattleScope

func _ready() -> void:
	custom_minimum_size = Vector2(640, 0)
	add_theme_stylebox_override("panel", SumiTheme.make_card(Color(0.99, 0.97, 0.93, 0.97), SumiTheme.COL_VERMILION, 2, 16, 10, 10))
	visible = false
	_build_ui()

func _build_ui() -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	add_child(h)

	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(58, 58)
	portrait_box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), SumiTheme.COL_INK_BORDER, 2, 29, 3))
	h.add_child(portrait_box)

	insp_portrait_rect = TextureRect.new()
	insp_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_portrait_rect.visible = false
	portrait_box.add_child(insp_portrait_rect)

	insp_kanji_fallback = Label.new()
	insp_kanji_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	insp_kanji_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	insp_kanji_fallback.add_theme_font_size_override("font_size", 22)
	portrait_box.add_child(insp_kanji_fallback)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 2)
	h.add_child(info_v)

	lbl_insp_title = Label.new()
	lbl_insp_title.add_theme_font_size_override("font_size", 16)
	lbl_insp_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	info_v.add_child(lbl_insp_title)

	lbl_insp_stats = Label.new()
	lbl_insp_stats.add_theme_font_size_override("font_size", 14)
	info_v.add_child(lbl_insp_stats)

	lbl_insp_desc = Label.new()
	lbl_insp_desc.add_theme_font_size_override("font_size", 13)
	lbl_insp_desc.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	info_v.add_child(lbl_insp_desc)

	lbl_insp_perf = Label.new()
	lbl_insp_perf.add_theme_font_size_override("font_size", 13)
	lbl_insp_perf.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	info_v.add_child(lbl_insp_perf)

	var btn_col := HBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 8)
	h.add_child(btn_col)

	btn_insp_priority = Button.new()
	btn_insp_priority.custom_minimum_size = Vector2(104, 46)
	btn_insp_priority.pressed.connect(func():
		MobileUX.haptic_tap()
		if _scope != null and _insp_tower_id != -1:
			_scope.economy.cycle_tower_target_priority(_insp_tower_id)
			emit_signal("action_performed")
	)
	btn_col.add_child(btn_insp_priority)

	btn_insp_infuse = Button.new()
	btn_insp_infuse.custom_minimum_size = Vector2(112, 46)
	btn_insp_infuse.pressed.connect(func():
		MobileUX.haptic_confirm()
		if _scope != null and _insp_tower_id != -1:
			_scope.economy.infuse_tower(_insp_tower_id)
			emit_signal("action_performed")
	)
	btn_col.add_child(btn_insp_infuse)

	btn_insp_craft = Button.new()
	btn_insp_craft.custom_minimum_size = Vector2(124, 46)
	btn_insp_craft.visible = false
	SumiTheme.style_accent_button(btn_insp_craft, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_craft.pressed.connect(func():
		MobileUX.haptic_heavy()
		if _scope != null and not _insp_craft_recipe_id.is_empty():
			_scope.economy.synthesize_recipe(_insp_craft_recipe_id, _insp_tower_id)
			emit_signal("action_performed")
	)
	btn_col.add_child(btn_insp_craft)

	btn_insp_keep = Button.new()
	btn_insp_keep.text = App.l10n.t("inspector.keep_btn") if App != null and App.l10n != null else "保留式神"
	btn_insp_keep.custom_minimum_size = Vector2(108, 46)
	btn_insp_keep.visible = false
	SumiTheme.style_accent_button(btn_insp_keep, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_keep.pressed.connect(func():
		MobileUX.haptic_confirm()
		if _scope != null and _insp_tower_id != -1 and _scope.state.phase == Enums.RunPhase.PICK:
			var tid: int = _insp_tower_id
			if board_view != null:
				board_view.select_tower(-1)
			_scope.build_pick.keep_candidate(tid)
			emit_signal("action_performed")
			emit_signal("closed")
	)
	btn_col.add_child(btn_insp_keep)

	btn_insp_cancel = Button.new()
	btn_insp_cancel.text = App.l10n.t("inspector.cancel_replace") if App != null and App.l10n != null else "取消重放"
	btn_insp_cancel.custom_minimum_size = Vector2(108, 46)
	btn_insp_cancel.visible = false
	SumiTheme.style_accent_button(btn_insp_cancel, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	btn_insp_cancel.pressed.connect(func():
		MobileUX.haptic_tap()
		if _scope != null and _insp_tower_id != -1:
			var tid: int = _insp_tower_id
			if board_view != null:
				board_view.select_tower(-1)
			_scope.build_pick.cancel_candidate(tid)
			emit_signal("action_performed")
			emit_signal("closed")
	)
	btn_col.add_child(btn_insp_cancel)

	var b_x := Button.new()
	b_x.text = "×"
	b_x.custom_minimum_size = Vector2(46, 46)
	b_x.pressed.connect(func():
		MobileUX.haptic_tap()
		if board_view != null:
			board_view.select_tower(-1)
		emit_signal("closed")
	)
	btn_col.add_child(b_x)

func refresh(scope: BattleScope, selected_tower_id: int) -> void:
	_scope = scope
	_insp_tower_id = selected_tower_id
	if _scope == null or _insp_tower_id == -1:
		visible = false
		return
	var t := _scope.state.get_tower_by_id(_insp_tower_id)
	if t == null:
		_insp_tower_id = -1
		visible = false
		return
	App.initialize_if_needed()
	var sd: ShikigamiData = App.data_repo.get_shikigami(t.shikigami_id)
	if sd == null:
		visible = false
		return

	visible = true
	var portrait := App.asset_repo.get_shikigami_portrait(t.shikigami_id) if App.asset_repo != null else null
	if portrait != null:
		insp_portrait_rect.texture = portrait
		insp_portrait_rect.visible = true
		insp_kanji_fallback.visible = false
	else:
		insp_portrait_rect.visible = false
		insp_kanji_fallback.visible = true
		insp_kanji_fallback.text = sd.kanji_seal
		insp_kanji_fallback.add_theme_color_override("font_color", sd.ink_color)

	var dmg: float = _scope.economy.get_tower_effective_damage(t)
	var dps: float = _scope.economy.get_tower_effective_dps(t)
	var inf_tag: String = App.l10n.t("inspector.infuse_tag", {"lv": t.infuse_level}) if t.infuse_level > 0 else ""
	var cand_tag: String = App.l10n.t("inspector.candidate_tag") if t.is_candidate else ""
	lbl_insp_title.text = "【%s】%s（%s%s%s）" % [sd.kanji_seal, sd.display_name, Enums.tier_name(t.tier), inf_tag, cand_tag]
	lbl_insp_stats.text = App.l10n.t("inspector.stats", {
		"dmg": "%.0f" % dmg,
		"spd": "%.2f" % sd.attack_speed,
		"dps": "%.0f" % dps,
		"rng": "%.1f" % sd.attack_range,
	})
	lbl_insp_desc.text = "%s（%s）" % [sd.description, Enums.target_mode_name(sd.target_mode)]
	var is_pick_cand := t.is_candidate and _scope.state.phase == Enums.RunPhase.PICK
	if is_pick_cand:
		lbl_insp_perf.text = App.l10n.t("inspector.candidate_pick_hint")
	elif t.is_candidate:
		lbl_insp_perf.text = App.l10n.t("inspector.candidate_hint")
	else:
		lbl_insp_perf.text = App.l10n.t("inspector.perf", {
			"dmg": "%.0f" % t.total_damage_dealt,
			"kills": t.kills,
		})
	btn_insp_priority.visible = not t.is_candidate
	btn_insp_priority.text = App.l10n.t("inspector.priority", {"priority": Enums.target_priority_name(t.target_priority)})
	if btn_insp_keep != null:
		btn_insp_keep.text = App.l10n.t("inspector.keep_btn")
		btn_insp_keep.visible = is_pick_cand
	if btn_insp_cancel != null:
		btn_insp_cancel.text = App.l10n.t("inspector.cancel_replace")
		btn_insp_cancel.visible = t.is_candidate and _scope.build_pick.can_cancel_candidate(t.instance_id)

	if btn_insp_infuse != null:
		var inf_cost: int = App.balance.get_tower_infuse_cost(t.infuse_level)
		var inf_step_pct: int = int(roundf(App.balance.infuse_damage_bonus_per_level * 100.0))
		var can_inf: bool = _scope.economy.can_infuse_tower(t.instance_id)
		btn_insp_infuse.visible = not t.is_candidate
		btn_insp_infuse.text = App.l10n.t("inspector.infuse_btn_pct", {
			"lv": t.infuse_level + 1,
			"pct": inf_step_pct,
			"cost": inf_cost,
		})
		btn_insp_infuse.disabled = not can_inf
		if can_inf:
			SumiTheme.style_accent_button(btn_insp_infuse, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
		else:
			btn_insp_infuse.remove_theme_stylebox_override("normal")
			btn_insp_infuse.remove_theme_stylebox_override("hover")
			btn_insp_infuse.remove_theme_stylebox_override("pressed")
			btn_insp_infuse.remove_theme_color_override("font_color")

	_insp_craft_recipe_id = ""
	var eval := _scope.economy.evaluate_current_recipes()
	for entry in eval["craftable"]:
		if entry["matched_ids"].has(t.instance_id):
			_insp_craft_recipe_id = entry["recipe"].id
			var bonus_lv: int = int(entry.get("total_infuse_bonus", 0))
			var b_suffix: String = " (+%d)" % bonus_lv if bonus_lv > 0 else ""
			btn_insp_craft.text = App.l10n.t("inspector.craft_btn", {
				"name": entry["recipe"].display_name,
				"bonus": b_suffix,
			})
			break
	btn_insp_craft.visible = not _insp_craft_recipe_id.is_empty()
