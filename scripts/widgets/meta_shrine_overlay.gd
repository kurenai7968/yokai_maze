class_name MetaShrineOverlay
extends ModalBase

signal meta_profile_changed

var _profile: MetaProfile
var _scroll: ScrollContainer
var _content: VBoxContainer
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

func _refresh_chrome() -> void:
	App.initialize_if_needed()
	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("shrine.title")
	if _btn_close != null:
		_btn_close.text = App.l10n.t("common.close")

func open(profile: MetaProfile) -> void:
	App.initialize_if_needed()
	_profile = profile if profile != null else App.save_repo.current_profile
	refresh()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	_show_modal_card()

func _build_card_content(root: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root.add_child(hdr)

	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.add_child(_lbl_title)

	_btn_close = Button.new()
	_btn_close.custom_minimum_size = Vector2(96, 44)
	_btn_close.pressed.connect(close_overlay)
	hdr.add_child(_btn_close)
	_refresh_chrome()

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
	App.initialize_if_needed()
	if _profile == null:
		_profile = App.save_repo.current_profile
	if _profile == null:
		return
	var prof := _profile

	_refresh_chrome()
	var summary := Label.new()
	summary.text = App.l10n.t("shrine.summary", {
		"magatama": prof.magatama,
		"rerolls": prof.get_max_rerolls(),
		"slots": prof.talisman_slot_count,
		"pct": int(roundf(prof.get_talisman_bonus_multiplier() * 100.0)),
	})
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", 15)
	summary.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	_content.add_child(summary)

	# Global upgrades row
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 8)
	_content.add_child(g_row)

	var b_rr := Button.new()
	var rr_cost := prof.get_reroll_upgrade_cost()
	b_rr.text = App.l10n.t("shrine.reroll_btn", {"cost": rr_cost}) if rr_cost >= 0 else App.l10n.t("shrine.reroll_max")
	b_rr.disabled = rr_cost < 0 or prof.magatama < rr_cost
	b_rr.pressed.connect(func():
		if prof.upgrade_reroll_count():
			_notify_upgrade()
	)
	g_row.add_child(b_rr)

	var b_slot := Button.new()
	var sl_cost := prof.get_talisman_slot_upgrade_cost()
	b_slot.text = App.l10n.t("shrine.slot_btn", {"cost": sl_cost}) if sl_cost >= 0 else App.l10n.t("shrine.slot_max")
	b_slot.disabled = sl_cost < 0 or prof.magatama < sl_cost
	b_slot.pressed.connect(func():
		if prof.upgrade_talisman_slots():
			_notify_upgrade()
	)
	g_row.add_child(b_slot)

	var b_pow := Button.new()
	var pw_cost := prof.get_talisman_power_upgrade_cost()
	b_pow.text = App.l10n.t("shrine.power_btn", {"cost": pw_cost}) if pw_cost >= 0 else App.l10n.t("shrine.power_max")
	b_pow.disabled = pw_cost < 0 or prof.magatama < pw_cost
	b_pow.pressed.connect(func():
		if prof.upgrade_talisman_power():
			_notify_upgrade()
	)
	g_row.add_child(b_pow)

	var b_reset := Button.new()
	b_reset.text = App.l10n.t("shrine.reset_weights", {"refund": prof.weight_talent_spent})
	b_reset.disabled = prof.weight_talent_spent <= 0
	b_reset.pressed.connect(func():
		prof.reset_weight_talents()
		_notify_upgrade()
	)
	g_row.add_child(b_reset)

	_content.add_child(HSeparator.new())

	var s_hdr := Label.new()
	s_hdr.text = App.l10n.t("shrine.base_header")
	s_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_content.add_child(s_hdr)

	for sid in App.data_repo.base_shikigami_ids:
		var sd: ShikigamiData = App.data_repo.shikigami_by_id[sid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_content.add_child(row)

		var lbl := Label.new()
		lbl.text = App.l10n.t("shrine.base_row", {
			"kanji": sd.kanji_seal,
			"name": sd.display_name,
			"atk_lv": prof.get_tower_upgrade_level(sid),
			"atk_pct": prof.get_tower_upgrade_level(sid) * 12,
			"wt_lv": prof.get_weight_talent_level(sid),
		})
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_atk := Button.new()
		var atk_cost := prof.get_tower_upgrade_cost(sid)
		b_atk.text = App.l10n.t("shrine.atk_btn", {"cost": atk_cost}) if atk_cost >= 0 else App.l10n.t("common.max")
		b_atk.disabled = atk_cost < 0 or prof.magatama < atk_cost
		b_atk.pressed.connect(func():
			if prof.upgrade_tower(sid):
				_notify_upgrade()
		)
		row.add_child(b_atk)

		var b_wt := Button.new()
		var wt_cost := prof.get_weight_talent_cost(sid)
		b_wt.text = App.l10n.t("shrine.wt_btn", {"cost": wt_cost}) if wt_cost >= 0 else App.l10n.t("common.max")
		b_wt.disabled = wt_cost < 0 or prof.magatama < wt_cost
		b_wt.pressed.connect(func():
			if prof.upgrade_weight_talent(sid):
				_notify_upgrade()
		)
		row.add_child(b_wt)

		var b_tal := Button.new()
		var equipped := prof.equipped_talismans.has(sid)
		b_tal.text = App.l10n.t("shrine.talisman_on") if equipped else App.l10n.t("shrine.talisman_off")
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
	r_hdr.text = App.l10n.t("shrine.recipes_header")
	r_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_content.add_child(r_hdr)

	for r in App.data_repo.recipes_ordered:
		if r.unlocked_by_default:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_content.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s：%s" % [r.display_name, r.format_ingredients_text(App.data_repo.shikigami_by_id)]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_ul := Button.new()
		if prof.is_recipe_unlocked(r.id):
			b_ul.text = App.l10n.t("shrine.unlocked")
			b_ul.disabled = true
		else:
			b_ul.text = App.l10n.t("codex.unlock_btn", {"cost": r.unlock_cost_magatama})
			b_ul.disabled = prof.magatama < r.unlock_cost_magatama
			if not b_ul.disabled:
				SumiTheme.style_accent_button(b_ul, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.1))
			b_ul.pressed.connect(func():
				if prof.unlock_recipe(r):
					_notify_upgrade()
			)
		row.add_child(b_ul)

func _notify_upgrade() -> void:
	App.audio.play("upgrade")
	emit_signal("meta_profile_changed")
	refresh()
