class_name RecipePanel
extends Control

signal highlight_requested(recipe_id: String, tower_ids: Array[int])
signal clear_highlight_requested
signal preview_requested(recipe_id: String)

var btn_clear_hl: Button
var btn_collapse: Button
var btn_expand: Button
var box_recipes: VBoxContainer
var is_collapsed: bool = false
var preferred_primary_tower_id: int = -1

var _panel_card: PanelContainer
var _collapsed_badge: PanelContainer
var _recipe_scroll: ScrollContainer
var _scope: BattleScope
var _rec_title: Label
var _craftable_count: int = 0

func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -(UiConfig.RECIPE_PANEL_WIDTH + 10.0)
	offset_right = -10.0
	offset_top = 64.0
	offset_bottom = -100.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

func _build_ui() -> void:
	_panel_card = PanelContainer.new()
	_panel_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_card.add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_VERMILION, 2, 14, 8, 8))
	add_child(_panel_card)

	var rec_v := VBoxContainer.new()
	rec_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_theme_constant_override("separation", 6)
	_panel_card.add_child(rec_v)

	var rec_hdr := HBoxContainer.new()
	rec_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	rec_hdr.add_theme_constant_override("separation", 4)
	rec_v.add_child(rec_hdr)

	_rec_title = Label.new()
	_rec_title.add_theme_font_size_override("font_size", 13)
	_rec_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_rec_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_title.clip_text = true
	rec_hdr.add_child(_rec_title)

	btn_clear_hl = Button.new()
	btn_clear_hl.custom_minimum_size = Vector2(56, 30)
	btn_clear_hl.add_theme_font_size_override("font_size", 11)
	btn_clear_hl.clip_text = true
	btn_clear_hl.visible = false
	btn_clear_hl.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("clear_highlight_requested")
	)
	rec_hdr.add_child(btn_clear_hl)

	btn_collapse = Button.new()
	btn_collapse.custom_minimum_size = Vector2(30, 30)
	SumiTheme.style_pill_button(btn_collapse)
	SumiIcon.attach_icon_to_button(btn_collapse, "chevron_right", SumiTheme.COL_INK_DARK, Vector2(14, 14))
	btn_collapse.pressed.connect(func():
		MobileUX.haptic_tap()
		set_collapsed(true)
	)
	rec_hdr.add_child(btn_collapse)

	_recipe_scroll = ScrollContainer.new()
	_recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_recipe_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_child(_recipe_scroll)

	box_recipes = VBoxContainer.new()
	box_recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_recipes.add_theme_constant_override("separation", 6)
	_recipe_scroll.add_child(box_recipes)

	# Collapsed right-edge toggle tab (keeps board margins untouched)
	btn_expand = Button.new()
	btn_expand.anchor_left = 1.0
	btn_expand.anchor_right = 1.0
	btn_expand.anchor_top = 0.0
	btn_expand.anchor_bottom = 0.0
	btn_expand.offset_left = -36.0
	btn_expand.offset_right = 0.0
	btn_expand.offset_top = 6.0
	btn_expand.offset_bottom = 58.0
	btn_expand.custom_minimum_size = Vector2(36, 52)
	btn_expand.visible = false
	SumiTheme.style_pill_button(btn_expand, SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_VERMILION, SumiTheme.COL_INK_DARK)
	SumiIcon.attach_icon_to_button(btn_expand, "chevron_left", SumiTheme.COL_VERMILION, Vector2(16, 16))
	btn_expand.pressed.connect(func():
		MobileUX.haptic_tap()
		set_collapsed(false)
	)
	add_child(btn_expand)

	_collapsed_badge = SumiIcon.create_red_dot_badge(true)
	btn_expand.add_child(_collapsed_badge)

	_refresh_chrome_texts()

func _refresh_chrome_texts() -> void:
	if App != null:
		App.initialize_if_needed()
		if App.l10n != null:
			if _rec_title != null:
				_rec_title.text = App.l10n.t("recipe.panel_title")
			if btn_clear_hl != null:
				btn_clear_hl.text = App.l10n.t("recipe.clear_highlight")
			if btn_collapse != null:
				btn_collapse.tooltip_text = App.l10n.t("recipe.collapse_tooltip")
			if btn_expand != null:
				btn_expand.tooltip_text = App.l10n.t("recipe.expand_tooltip")

func set_collapsed(collapsed: bool) -> void:
	is_collapsed = collapsed
	if _panel_card != null:
		_panel_card.visible = not is_collapsed
	if btn_expand != null:
		btn_expand.visible = is_collapsed
	SumiIcon.set_red_dot_count(_collapsed_badge, _craftable_count)

func apply_safe_area_insets(_left_i: float, top_i: float, right_i: float, bottom_i: float) -> void:
	offset_left = -(UiConfig.RECIPE_PANEL_WIDTH + 10.0 + right_i)
	offset_right = -10.0 - right_i
	offset_top = 64.0 + top_i
	offset_bottom = -100.0 - bottom_i

func set_clear_highlight_visible(is_visible: bool) -> void:
	if btn_clear_hl != null:
		btn_clear_hl.visible = is_visible

func refresh(scope: BattleScope) -> void:
	_scope = scope
	_refresh_chrome_texts()
	_rebuild_recipe_panel()

func _clear_recipe_list() -> void:
	if box_recipes == null:
		return
	for c in box_recipes.get_children():
		box_recipes.remove_child(c)
		c.queue_free()

func _compute_ingredient_matches(recipe: RecipeData, matched_ids: Array[int]) -> Array[bool]:
	# Mirrors SynthesisService matching order (strictest tier first)
	var indexed: Array[Dictionary] = []
	for i in range(recipe.ingredients.size()):
		indexed.append({"idx": i, "ing": recipe.ingredients[i]})
	indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["ing"]["tier"]) > int(b["ing"]["tier"])
	)
	var flags: Array[bool] = []
	flags.resize(recipe.ingredients.size())
	for i in range(flags.size()):
		flags[i] = false
	if _scope == null:
		return flags

	var used_ids: Array[int] = []
	for item in indexed:
		var ing: Dictionary = item["ing"]
		var sid: String = ing["shikigami_id"]
		var req_tier: int = int(ing["tier"])
		var best_tid: int = -1
		var best_t: TowerInstance = null
		for tid in matched_ids:
			if used_ids.has(tid):
				continue
			var tw := _scope.state.get_tower_by_id(tid)
			if tw == null or tw.shikigami_id != sid or tw.tier < req_tier:
				continue
			if best_t == null or tw.tier < best_t.tier or (tw.tier == best_t.tier and tw.infuse_level < best_t.infuse_level):
				best_t = tw
				best_tid = tid
		if best_tid != -1:
			used_ids.append(best_tid)
			flags[int(item["idx"])] = true
	return flags

func _make_portrait_chip(shikigami_id: String, border_col: Color, chip_size: int, owned: bool, show_check: bool, tier_tag: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(chip_size, chip_size)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_col := Color("#FAF6EE") if owned else Color("#E5DDD0")
	chip.add_theme_stylebox_override("panel", SumiTheme.make_box(bg_col, border_col, 2, 8, 2))

	var portrait := App.asset_repo.get_shikigami_portrait(shikigami_id) if App != null and App.asset_repo != null else null
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not owned:
			tr.modulate = Color(0.58, 0.56, 0.54, 0.52)
		chip.add_child(tr)
	else:
		var sd: ShikigamiData = App.data_repo.get_shikigami(shikigami_id) if App != null and App.data_repo != null else null
		var kl := Label.new()
		kl.text = sd.kanji_seal if sd != null else "?"
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 14)
		kl.add_theme_color_override("font_color", sd.ink_color if sd != null else SumiTheme.COL_INK_DARK)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not owned:
			kl.modulate = Color(0.58, 0.56, 0.54, 0.52)
		chip.add_child(kl)

	if show_check or not tier_tag.is_empty():
		var badge_layer := Control.new()
		badge_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		badge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(badge_layer)

		var corner := PanelContainer.new()
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corner.anchor_left = 1.0
		corner.anchor_right = 1.0
		corner.anchor_top = 1.0
		corner.anchor_bottom = 1.0
		corner.offset_left = -14.0
		corner.offset_right = 2.0
		corner.offset_top = -14.0
		corner.offset_bottom = 2.0
		var badge_bg := SumiTheme.COL_JADE if show_check else border_col
		corner.add_theme_stylebox_override("panel", SumiTheme.make_box(badge_bg, Color("#FAF6EE"), 1, 6, 0))
		badge_layer.add_child(corner)

		var bl := Label.new()
		bl.text = "✓" if show_check else tier_tag
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", 9)
		bl.add_theme_color_override("font_color", Color("#FAF6EE"))
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corner.add_child(bl)

	return chip

func _build_equation_row(recipe: RecipeData, owned_flags: Array[bool], is_craftable: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ing_count := recipe.ingredients.size()
	var ing_size := 36 if ing_count <= 2 else 30
	row.add_theme_constant_override("separation", 3 if ing_count <= 2 else 2)

	for i in range(ing_count):
		var ing: Dictionary = recipe.ingredients[i]
		var sid: String = ing["shikigami_id"]
		var req_tier: int = int(ing["tier"])
		var has_it: bool = i < owned_flags.size() and owned_flags[i]
		var t_tag: String = Enums.tier_name(req_tier).left(1)
		var chip := _make_portrait_chip(sid, Enums.tier_color(req_tier), ing_size, has_it, has_it, "" if has_it else t_tag)
		row.add_child(chip)

	var arrow := Label.new()
	arrow.text = "→"
	arrow.add_theme_font_size_override("font_size", 12)
	arrow.add_theme_color_override("font_color", SumiTheme.COL_VERMILION if is_craftable else SumiTheme.COL_INK_MUTED)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(arrow)

	var res_border := SumiTheme.COL_VERMILION if is_craftable else SumiTheme.COL_GOLD
	var res_chip := _make_portrait_chip(recipe.result_tower_id, res_border, 40, true, false, "")
	row.add_child(res_chip)
	return row

func _add_craftable_card(entry: Dictionary) -> void:
	var r: RecipeData = entry["recipe"]
	var ids: Array[int] = []
	for tid in entry["matched_ids"]:
		ids.append(int(tid))
	var bonus_lv: int = int(entry.get("total_infuse_bonus", 0))
	var owned_flags := _compute_ingredient_matches(r, ids)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", SumiTheme.make_card(Color("#FDF3E0"), SumiTheme.COL_VERMILION, 2, 10, 6, 4))
	box_recipes.add_child(card)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	v.add_child(_build_equation_row(r, owned_flags, true))

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	v.add_child(act_row)

	var b_craft := Button.new()
	b_craft.text = (
		App.l10n.t("recipe.craft_bonus", {"name": r.display_name, "bonus": bonus_lv})
		if bonus_lv > 0
		else App.l10n.t("recipe.craft", {"name": r.display_name})
	)
	b_craft.custom_minimum_size = Vector2(0, 32)
	b_craft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_craft.add_theme_font_size_override("font_size", 11)
	b_craft.clip_text = true
	SumiTheme.style_accent_button(b_craft, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER, Color("#FAF6EE"), 8)
	b_craft.pressed.connect(func():
		MobileUX.haptic_heavy()
		_scope.economy.synthesize_recipe(r.id, preferred_primary_tower_id)
	)
	act_row.add_child(b_craft)

	var b_hl := Button.new()
	b_hl.custom_minimum_size = Vector2(30, 32)
	b_hl.tooltip_text = App.l10n.t("recipe.locate")
	SumiIcon.attach_icon_to_button(b_hl, "pin", SumiTheme.COL_INK_DARK, Vector2(14, 14))
	b_hl.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("highlight_requested", r.id, ids)
	)
	act_row.add_child(b_hl)

	var b_info := Button.new()
	b_info.name = "BtnRecipeInfo"
	b_info.custom_minimum_size = Vector2(30, 32)
	b_info.tooltip_text = App.l10n.t("recipe.preview_tooltip")
	SumiIcon.attach_icon_to_button(b_info, "info", SumiTheme.COL_INDIGO, Vector2(14, 14))
	b_info.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("preview_requested", r.id)
	)
	act_row.add_child(b_info)

func _add_progress_card(recipe: RecipeData, matched_ids: Array[int], is_missing_one: bool) -> void:
	var owned_flags := _compute_ingredient_matches(recipe, matched_ids)
	var border_col := SumiTheme.COL_GOLD if is_missing_one else SumiTheme.COL_INK_BORDER
	var bg_col := Color("#FCF7EC") if is_missing_one else Color("#FAF6EE")

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 68)
	btn.add_theme_stylebox_override("normal", SumiTheme.make_card(bg_col, border_col, 2 if is_missing_one else 1, 10, 5, 2))
	btn.add_theme_stylebox_override("hover", SumiTheme.make_card(Color("#F4EAD6"), SumiTheme.COL_VERMILION, 2, 10, 5, 3))
	btn.add_theme_stylebox_override("pressed", SumiTheme.make_card(Color("#EAE0CC"), SumiTheme.COL_VERMILION, 2, 10, 5, 1))
	btn.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("highlight_requested", recipe.id, matched_ids)
	)
	box_recipes.add_child(btn)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 5.0
	v.offset_right = -5.0
	v.offset_top = 4.0
	v.offset_bottom = -4.0
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	btn.add_child(v)

	v.add_child(_build_equation_row(recipe, owned_flags, false))

	var name_lbl := Label.new()
	name_lbl.text = recipe.display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK if is_missing_one else SumiTheme.COL_INK_MUTED)
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_lbl)

	var b_info := Button.new()
	b_info.name = "BtnRecipeInfo"
	b_info.anchor_left = 1.0
	b_info.anchor_right = 1.0
	b_info.anchor_top = 1.0
	b_info.anchor_bottom = 1.0
	b_info.offset_left = -24.0
	b_info.offset_right = -2.0
	b_info.offset_top = -22.0
	b_info.offset_bottom = -2.0
	b_info.custom_minimum_size = Vector2(22, 20)
	b_info.tooltip_text = App.l10n.t("recipe.preview_tooltip")
	SumiTheme.style_pill_button(b_info, Color(0.96, 0.93, 0.87, 0.92), SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO)
	SumiIcon.attach_icon_to_button(b_info, "info", SumiTheme.COL_INDIGO, Vector2(12, 12))
	b_info.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("preview_requested", recipe.id)
	)
	btn.add_child(b_info)

func _rebuild_recipe_panel() -> void:
	_clear_recipe_list()
	if _scope == null:
		_craftable_count = 0
		SumiIcon.set_red_dot_count(_collapsed_badge, 0)
		return
	App.initialize_if_needed()
	var eval := _scope.economy.evaluate_current_recipes()
	var shown_ids: Dictionary = {}

	_craftable_count = eval["craftable"].size()
	SumiIcon.set_red_dot_count(_collapsed_badge, _craftable_count)

	for entry in eval["craftable"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		_add_craftable_card(entry)

	for entry in eval["missing_one"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		_add_progress_card(r, ids, true)

	var unlocked: Array[String] = (
		_scope.state.meta_profile.unlocked_recipes
		if _scope.state.meta_profile != null
		else App.data_repo.get_default_unlocked_recipe_ids()
	)
	for recipe in App.data_repo.recipes_ordered:
		if shown_ids.has(recipe.id):
			continue
		if not unlocked.has(recipe.id):
			continue
		var rest_ids: Array[int] = _scope.economy.get_recipe_matching_tower_ids(recipe.id)
		_add_progress_card(recipe, rest_ids, false)

	if box_recipes.get_child_count() == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = App.l10n.t("recipe.empty")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		box_recipes.add_child(empty_lbl)
