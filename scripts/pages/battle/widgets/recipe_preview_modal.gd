class_name RecipePreviewModal
extends ModalBase

signal locate_requested(recipe_id: String, tower_ids: Array[int])

var _recipe_id: String = ""
var _scope: BattleScope

var _portrait: TextureRect
var _kanji_fallback: Label
var _lbl_title: Label
var _lbl_target_mode: Label
var _lbl_stats: Label
var _lbl_desc: Label
var _ing_row: HBoxContainer
var _btn_craft: Button
var _btn_locate: Button
var _btn_close: Button

func _get_card_width_ratio() -> float:
	return 0.62

func _get_card_height_ratio() -> float:
	return 0.58

func _get_card_max_size() -> Vector2:
	return Vector2(540.0, 360.0)

func _get_card_min_size() -> Vector2:
	return Vector2(300.0, 240.0)

func _build_card_content(root: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 12)
	root.add_child(hdr)

	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(68, 68)
	p_frame.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), SumiTheme.COL_VERMILION, 2, 14, 4))
	hdr.add_child(p_frame)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.visible = false
	p_frame.add_child(_portrait)

	_kanji_fallback = Label.new()
	_kanji_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kanji_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_kanji_fallback.add_theme_font_size_override("font_size", 26)
	p_frame.add_child(_kanji_fallback)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	hdr.add_child(title_v)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	SumiTheme.apply_display_font(_lbl_title, 22)
	title_v.add_child(_lbl_title)

	_lbl_target_mode = Label.new()
	_lbl_target_mode.add_theme_font_size_override("font_size", 13)
	_lbl_target_mode.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	title_v.add_child(_lbl_target_mode)

	_btn_close = Button.new()
	_btn_close.custom_minimum_size = Vector2(80, 40)
	_btn_close.pressed.connect(close_overlay)
	hdr.add_child(_btn_close)

	root.add_child(HSeparator.new())

	_lbl_stats = Label.new()
	_lbl_stats.add_theme_font_size_override("font_size", 14)
	_lbl_stats.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	_lbl_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_lbl_stats)

	_lbl_desc = Label.new()
	_lbl_desc.add_theme_font_size_override("font_size", 14)
	_lbl_desc.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_lbl_desc)

	_ing_row = HBoxContainer.new()
	_ing_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ing_row.add_theme_constant_override("separation", 8)
	root.add_child(_ing_row)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	root.add_child(btn_row)

	_btn_craft = Button.new()
	_btn_craft.custom_minimum_size = Vector2(150, 44)
	_btn_craft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_craft.visible = false
	SumiTheme.style_accent_button(_btn_craft, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	_btn_craft.pressed.connect(func():
		MobileUX.haptic_heavy()
		if _scope != null and not _recipe_id.is_empty():
			_scope.economy.synthesize_recipe(_recipe_id)
		close_overlay()
	)
	btn_row.add_child(_btn_craft)

	_btn_locate = Button.new()
	_btn_locate.custom_minimum_size = Vector2(120, 44)
	_btn_locate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_locate.pressed.connect(func():
		MobileUX.haptic_tap()
		var ids: Array[int] = _scope.economy.get_recipe_matching_tower_ids(_recipe_id) if _scope != null else []
		emit_signal("locate_requested", _recipe_id, ids)
		close_overlay()
	)
	btn_row.add_child(_btn_locate)

func open_recipe(recipe_id: String, scope: BattleScope) -> void:
	_recipe_id = recipe_id
	_scope = scope
	refresh()
	_show_modal_card()

func refresh() -> void:
	if _recipe_id.is_empty():
		return
	App.initialize_if_needed()
	var recipe: RecipeData = App.data_repo.recipes_by_id.get(_recipe_id)
	if recipe == null:
		return
	var sd: ShikigamiData = App.data_repo.get_shikigami(recipe.result_tower_id)
	if sd == null:
		return

	_btn_close.text = App.l10n.t("common.close")
	_btn_locate.text = App.l10n.t("recipe.locate")

	var tex := App.asset_repo.get_shikigami_portrait(sd.id) if App.asset_repo != null else null
	if tex != null:
		_portrait.texture = tex
		_portrait.visible = true
		_kanji_fallback.visible = false
	else:
		_portrait.visible = false
		_kanji_fallback.visible = true
		_kanji_fallback.text = sd.kanji_seal
		_kanji_fallback.add_theme_color_override("font_color", sd.ink_color)

	_lbl_title.text = "【%s】%s" % [sd.kanji_seal, sd.display_name]
	SumiTheme.apply_display_font(_lbl_title, 22)
	_lbl_target_mode.text = Enums.target_mode_name(sd.target_mode)
	var dps: float = sd.base_damage * sd.attack_speed
	_lbl_stats.text = App.l10n.t("inspector.stats", {
		"dmg": "%.0f" % sd.base_damage,
		"spd": "%.2f" % sd.attack_speed,
		"dps": "%.0f" % dps,
		"rng": "%.1f" % sd.attack_range,
	})
	_lbl_desc.text = sd.description

	for c in _ing_row.get_children():
		_ing_row.remove_child(c)
		c.queue_free()

	var matched_ids: Array[int] = _scope.economy.get_recipe_matching_tower_ids(recipe.id) if _scope != null else []
	var used_ids: Array[int] = []
	for ing in recipe.ingredients:
		var sid: String = ing["shikigami_id"]
		var req_tier: int = int(ing["tier"])
		var ing_sd: ShikigamiData = App.data_repo.get_shikigami(sid)
		var owned := false
		if _scope != null:
			for tid in matched_ids:
				if used_ids.has(tid):
					continue
				var tw := _scope.state.get_tower_by_id(tid)
				if tw != null and tw.shikigami_id == sid and tw.tier >= req_tier:
					owned = true
					used_ids.append(tid)
					break

		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", SumiTheme.make_box(
			Color("#FAF6EE") if owned else Color("#ECE5D8"),
			Enums.tier_color(req_tier),
			2, 10, 6
		))
		_ing_row.add_child(pill)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		pill.add_child(row)

		var p_tex := App.asset_repo.get_shikigami_portrait(sid) if App.asset_repo != null else null
		if p_tex != null:
			var tr := TextureRect.new()
			tr.texture = p_tex
			tr.custom_minimum_size = Vector2(30, 30)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if not owned:
				tr.modulate = Color(0.60, 0.58, 0.55, 0.60)
			row.add_child(tr)

		var lbl := Label.new()
		var mark := "✓ " if owned else ""
		lbl.text = "%s%s\n%s+" % [mark, ing_sd.display_name if ing_sd != null else sid, Enums.tier_name(req_tier)]
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", SumiTheme.COL_JADE if owned else SumiTheme.COL_INK_DARK)
		row.add_child(lbl)

	var is_craftable := false
	var bonus_lv: int = 0
	if _scope != null:
		var eval := _scope.economy.evaluate_current_recipes()
		for entry in eval["craftable"]:
			if entry["recipe"].id == recipe.id:
				is_craftable = true
				bonus_lv = int(entry.get("total_infuse_bonus", 0))
				break
	_btn_craft.visible = is_craftable
	if is_craftable:
		_btn_craft.text = (
			App.l10n.t("recipe.craft_bonus", {"name": recipe.display_name, "bonus": bonus_lv})
			if bonus_lv > 0
			else App.l10n.t("recipe.craft", {"name": recipe.display_name})
		)
	_btn_locate.visible = not matched_ids.is_empty()
