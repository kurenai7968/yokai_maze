class_name RecipePanel
extends PanelContainer

signal highlight_requested(recipe_id: String, tower_ids: Array[int])
signal clear_highlight_requested

var btn_clear_hl: Button
var box_recipes: VBoxContainer

var _recipe_scroll: ScrollContainer
var _scope: BattleScope
var _rec_title: Label

func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -(UiConfig.RECIPE_PANEL_WIDTH + 10.0)
	offset_right = -10.0
	offset_top = 64.0
	offset_bottom = -100.0
	add_theme_stylebox_override("panel", SumiTheme.make_card(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_VERMILION, 2, 14, 10, 8))
	_build_ui()

func _build_ui() -> void:
	var rec_v := VBoxContainer.new()
	rec_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_theme_constant_override("separation", 8)
	add_child(rec_v)

	var rec_hdr := HBoxContainer.new()
	rec_hdr.add_theme_constant_override("separation", 6)
	rec_v.add_child(rec_hdr)

	_rec_title = Label.new()
	_rec_title.add_theme_font_size_override("font_size", 14)
	_rec_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_rec_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rec_title.clip_text = true
	rec_hdr.add_child(_rec_title)

	btn_clear_hl = Button.new()
	btn_clear_hl.custom_minimum_size = Vector2(72, 34)
	btn_clear_hl.add_theme_font_size_override("font_size", 12)
	btn_clear_hl.clip_text = true
	btn_clear_hl.visible = false
	btn_clear_hl.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("clear_highlight_requested")
	)
	rec_hdr.add_child(btn_clear_hl)

	_recipe_scroll = ScrollContainer.new()
	_recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_recipe_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rec_v.add_child(_recipe_scroll)

	box_recipes = VBoxContainer.new()
	box_recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_recipes.add_theme_constant_override("separation", 6)
	_recipe_scroll.add_child(box_recipes)
	if App != null:
		App.initialize_if_needed()
		if App.l10n != null:
			_rec_title.text = App.l10n.t("recipe.panel_title")
			btn_clear_hl.text = App.l10n.t("recipe.clear_highlight")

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
	App.initialize_if_needed()
	if _rec_title != null:
		_rec_title.text = App.l10n.t("recipe.panel_title")
	if btn_clear_hl != null:
		btn_clear_hl.text = App.l10n.t("recipe.clear_highlight")
	_rebuild_recipe_panel()

func _clear_recipe_list() -> void:
	if box_recipes == null:
		return
	for c in box_recipes.get_children():
		box_recipes.remove_child(c)
		c.queue_free()

func _recipe_ingredient_status(recipe: RecipeData) -> String:
	var matched_ids: Array[int] = []
	if _scope != null:
		matched_ids = _scope.economy.get_recipe_matching_tower_ids(recipe.id)
	var used_check: Array[int] = []
	var parts: PackedStringArray = []
	for ing in recipe.ingredients:
		var sid: String = ing["shikigami_id"]
		var tier: int = int(ing["tier"])
		var sd: ShikigamiData = App.data_repo.get_shikigami(sid)
		var sname := sd.display_name if sd != null else sid
		var has_it := false
		if _scope != null:
			for tid in matched_ids:
				if used_check.has(tid):
					continue
				var tw := _scope.state.get_tower_by_id(tid)
				if tw != null and tw.shikigami_id == sid and tw.tier >= tier:
					has_it = true
					used_check.append(tid)
					break
		var mark := "✓" if has_it else "○"
		parts.append("%s%s" % [mark, sname])
	return " ".join(parts)

func _rebuild_recipe_panel() -> void:
	_clear_recipe_list()
	if _scope == null:
		return
	App.initialize_if_needed()
	var eval := _scope.economy.evaluate_current_recipes()
	var shown_ids: Dictionary = {}

	for entry in eval["craftable"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		box_recipes.add_child(card)

		var bonus_lv: int = int(entry.get("total_infuse_bonus", 0))
		var b := Button.new()
		b.text = (
			App.l10n.t("recipe.craft_bonus", {"name": r.display_name, "bonus": bonus_lv})
			if bonus_lv > 0
			else App.l10n.t("recipe.craft", {"name": r.display_name})
		)
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SumiTheme.style_accent_button(b, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
		b.pressed.connect(func():
			MobileUX.haptic_heavy()
			_scope.economy.synthesize_recipe(r.id)
		)
		card.add_child(b)

		var b_hl := Button.new()
		b_hl.text = App.l10n.t("recipe.locate")
		b_hl.custom_minimum_size = Vector2(0, 34)
		b_hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_hl.add_theme_font_size_override("font_size", 13)
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_hl.pressed.connect(func():
			MobileUX.haptic_tap()
			emit_signal("highlight_requested", r.id, ids)
		)
		card.add_child(b_hl)

	for entry in eval["missing_one"]:
		var r: RecipeData = entry["recipe"]
		shown_ids[r.id] = true
		var miss: Dictionary = entry["missing_ingredient"]
		var m_sd: ShikigamiData = App.data_repo.get_shikigami(miss["shikigami_id"])
		var b_m := Button.new()
		b_m.text = App.l10n.t("recipe.missing_one", {
			"name": r.display_name,
			"unit": m_sd.display_name if m_sd != null else str(miss["shikigami_id"]),
			"tier": Enums.tier_name(int(miss["tier"])),
		})
		b_m.custom_minimum_size = Vector2(0, 52)
		b_m.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_m.add_theme_font_size_override("font_size", 12)
		b_m.clip_text = true
		b_m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ids: Array[int] = []
		for tid in entry["matched_ids"]:
			ids.append(int(tid))
		b_m.pressed.connect(func():
			MobileUX.haptic_tap()
			emit_signal("highlight_requested", r.id, ids)
		)
		box_recipes.add_child(b_m)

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
		var rest_recipe: RecipeData = recipe
		var b_rest := Button.new()
		b_rest.text = "%s\n%s" % [rest_recipe.display_name, _recipe_ingredient_status(rest_recipe)]
		b_rest.custom_minimum_size = Vector2(0, 52)
		b_rest.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_rest.add_theme_font_size_override("font_size", 11)
		b_rest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_rest.clip_text = true
		var rest_ids: Array[int] = _scope.economy.get_recipe_matching_tower_ids(rest_recipe.id)
		b_rest.pressed.connect(func():
			MobileUX.haptic_tap()
			emit_signal("highlight_requested", rest_recipe.id, rest_ids)
		)
		box_recipes.add_child(b_rest)

	if box_recipes.get_child_count() == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = App.l10n.t("recipe.empty")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		box_recipes.add_child(empty_lbl)
