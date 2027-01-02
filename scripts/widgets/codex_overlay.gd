class_name CodexOverlay
extends ModalBase

signal meta_profile_changed
signal highlight_recipe_requested(recipe_id: String, tower_ids: Array[int])

var _profile: MetaProfile
var _scope: BattleScope

var _tabs: TabContainer
var _scroll_recipes: ScrollContainer
var _scroll_base: ScrollContainer
var _base_list: VBoxContainer
var _recipe_list: VBoxContainer
var _lbl_magatama: Label
var _lbl_title: Label
var _btn_close: Button

func _ready() -> void:
	super._ready()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	_refresh_chrome()
	if visible:
		refresh()

func open(profile: MetaProfile, scope: BattleScope = null) -> void:
	App.initialize_if_needed()
	_profile = profile if profile != null else App.save_repo.current_profile
	_scope = scope
	if _tabs != null:
		if _tabs.current_tab < 0 or _tabs.current_tab >= _tabs.get_tab_count():
			_tabs.current_tab = 0
	refresh()
	_reset_scrolls()
	_show_modal_card()

func _reset_scrolls() -> void:
	if _scroll_recipes != null:
		_scroll_recipes.scroll_vertical = 0
	if _scroll_base != null:
		_scroll_base.scroll_vertical = 0

func _build_card_content(root: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(_lbl_title)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 16)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.15))
	header.add_child(_lbl_magatama)

	_btn_close = Button.new()
	_btn_close.custom_minimum_size = Vector2(96, 44)
	_btn_close.pressed.connect(close_overlay)
	header.add_child(_btn_close)

	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.current_tab = 0
	root.add_child(_tabs)

	_scroll_recipes = ScrollContainer.new()
	_scroll_recipes.name = "recipes"
	_configure_scroll(_scroll_recipes)
	_tabs.add_child(_scroll_recipes)

	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 8)
	_scroll_recipes.add_child(_recipe_list)

	_scroll_base = ScrollContainer.new()
	_scroll_base.name = "base"
	_configure_scroll(_scroll_base)
	_tabs.add_child(_scroll_base)
	_refresh_chrome()

	_base_list = VBoxContainer.new()
	_base_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_list.add_theme_constant_override("separation", 8)
	_scroll_base.add_child(_base_list)

func refresh() -> void:
	App.initialize_if_needed()
	if _profile == null:
		_profile = App.save_repo.current_profile
	if _profile == null:
		return
	_refresh_chrome()
	_lbl_magatama.text = App.l10n.t("codex.magatama", {"amount": _profile.magatama})
	_rebuild_recipes_tab()
	_rebuild_base_tab()

func _refresh_chrome() -> void:
	App.initialize_if_needed()
	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("codex.title")
	if _btn_close != null:
		_btn_close.text = App.l10n.t("common.close")
	if _tabs != null and _tabs.get_tab_count() >= 2:
		_tabs.set_tab_title(0, App.l10n.t("codex.tab_recipes"))
		_tabs.set_tab_title(1, App.l10n.t("codex.tab_base"))
	if _scroll_recipes != null:
		_scroll_recipes.name = App.l10n.t("codex.tab_recipes")
	if _scroll_base != null:
		_scroll_base.name = App.l10n.t("codex.tab_base")

func _rebuild_recipes_tab() -> void:
	_clear_vbox(_recipe_list)

	for recipe in App.data_repo.recipes_ordered:
		var res_data: ShikigamiData = App.data_repo.shikigami_by_id.get(recipe.result_tower_id)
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
		var status_tag := App.l10n.t("codex.unlocked") if unlocked else App.l10n.t("codex.locked", {"cost": recipe.unlock_cost_magatama})
		name_lbl.text = "%s  %s" % [recipe.display_name, status_tag]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", res_data.ink_color.darkened(0.1) if (unlocked and res_data != null) else SumiTheme.COL_INK_MUTED)
		info.add_child(name_lbl)

		if res_data != null:
			var stat_lbl := Label.new()
			var meta_lv := App.data_repo.get_effective_meta_level(res_data.id, _profile)
			stat_lbl.text = App.l10n.t("codex.special_stats", {
				"desc": res_data.description,
				"dmg": "%.0f" % res_data.get_damage_for_tier(Enums.Tier.DIVINE, meta_lv),
				"spd": "%.2f" % res_data.attack_speed,
				"dps": "%.0f" % res_data.get_dps_for_tier(Enums.Tier.DIVINE, meta_lv),
				"rng": "%.1f" % res_data.attack_range,
				"mode": Enums.target_mode_name(res_data.target_mode),
			})
			stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(stat_lbl)

		# Ingredients line with live board possession check when in battle
		var ing_parts: PackedStringArray = []
		var matched_ids: Array[int] = []
		if _scope != null:
			matched_ids = _scope.economy.get_recipe_matching_tower_ids(recipe.id)
		var used_check: Array[int] = []
		for ing in recipe.ingredients:
			var sid: String = ing["shikigami_id"]
			var tier: int = int(ing["tier"])
			var sd: ShikigamiData = App.data_repo.shikigami_by_id.get(sid)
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
			var mark := "✓" if has_it else ""
			ing_parts.append("%s%s(%s+)" % [mark, sname, Enums.tier_name(tier)])

		var ing_lbl := Label.new()
		ing_lbl.text = App.l10n.t("codex.recipe_prefix") + " + ".join(ing_parts)
		ing_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
		info.add_child(ing_lbl)

		# Right action column
		var act_col := VBoxContainer.new()
		act_col.alignment = BoxContainer.ALIGNMENT_CENTER
		act_col.add_theme_constant_override("separation", 6)
		hbox.add_child(act_col)

		if not unlocked:
			var btn_unlock := Button.new()
			btn_unlock.text = App.l10n.t("codex.unlock_btn", {"cost": recipe.unlock_cost_magatama})
			btn_unlock.disabled = _profile.magatama < recipe.unlock_cost_magatama
			if not btn_unlock.disabled:
				SumiTheme.style_accent_button(btn_unlock, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
			btn_unlock.pressed.connect(func():
				if _profile.unlock_recipe(recipe):
					App.audio.play("upgrade")
					emit_signal("meta_profile_changed")
					refresh()
			)
			act_col.add_child(btn_unlock)
		elif _scope != null:
			var btn_hl := Button.new()
			if matched_ids.is_empty():
				btn_hl.text = App.l10n.t("codex.no_materials")
				btn_hl.disabled = true
			else:
				btn_hl.text = App.l10n.t("codex.highlight_materials", {
					"have": matched_ids.size(),
					"need": recipe.ingredients.size(),
				})
				if matched_ids.size() >= recipe.ingredients.size():
					SumiTheme.style_accent_button(btn_hl, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
				btn_hl.pressed.connect(func():
					emit_signal("highlight_recipe_requested", recipe.id, matched_ids)
					close_overlay()
				)
			act_col.add_child(btn_hl)

func _rebuild_base_tab() -> void:
	_clear_vbox(_base_list)

	var tmp_draw := DrawService.new()
	var weights := tmp_draw.get_effective_weights(App.data_repo.base_shikigami_ids, _profile)
	var total_w: float = 0.0
	for sid in weights.keys():
		total_w += float(weights[sid])

	for sid in App.data_repo.base_shikigami_ids:
		var sd: ShikigamiData = App.data_repo.shikigami_by_id[sid]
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
		var tal_tag := App.l10n.t("codex.talisman_equipped") if equipped else ""
		hdr.text = App.l10n.t("codex.base_header", {
			"name": sd.display_name,
			"mode": Enums.target_mode_name(sd.target_mode),
			"lv": meta_lv,
			"pct": "%.1f" % wt_pct,
			"tag": tal_tag,
		})
		hdr.add_theme_font_size_override("font_size", 15)
		hdr.add_theme_color_override("font_color", sd.ink_color.darkened(0.1))
		info.add_child(hdr)

		var desc := Label.new()
		desc.text = App.l10n.t("codex.base_desc", {
			"desc": sd.description,
			"spd": "%.2f" % sd.attack_speed,
			"rng": "%.1f" % sd.attack_range,
		})
		info.add_child(desc)

		var tiers_lbl := Label.new()
		tiers_lbl.text = App.l10n.t("codex.base_tiers", {
			"t1": Enums.tier_name(Enums.Tier.PAPER),
			"d1": "%.0f" % sd.get_damage_for_tier(Enums.Tier.PAPER, meta_lv),
			"t2": Enums.tier_name(Enums.Tier.VERMILION),
			"d2": "%.0f" % sd.get_damage_for_tier(Enums.Tier.VERMILION, meta_lv),
			"t3": Enums.tier_name(Enums.Tier.GOLD),
			"d3": "%.0f" % sd.get_damage_for_tier(Enums.Tier.GOLD, meta_lv),
			"t4": Enums.tier_name(Enums.Tier.DIVINE),
			"d4": "%.0f" % sd.get_damage_for_tier(Enums.Tier.DIVINE, meta_lv),
		})
		tiers_lbl.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
		info.add_child(tiers_lbl)

func _make_seal_badge(sd: ShikigamiData, tier: int, unlocked: bool) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(54, 54)
	var border_col := Enums.tier_color(tier) if unlocked else Color("#9C9386")
	box.add_theme_stylebox_override("panel", SumiTheme.make_box(Color("#FAF6EE"), border_col, 2, 27, 2))

	var portrait := App.asset_repo.get_shikigami_portrait(sd.id) if (sd != null and App != null and App.asset_repo != null) else null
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
