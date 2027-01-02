class_name ResultOverlay
extends ModalBase

signal request_continue_endless
signal request_open_shrine
signal request_restart
signal request_return_menu

var _lbl_banner: Label
var _lbl_summary: Label
var _mvp_hdr: Label
var _mvp_list: VBoxContainer
var _btn_endless: Button
var _btn_shrine: Button
var _btn_retry: Button
var _btn_menu: Button
var _last_scope: BattleScope
var _last_victory: bool = false
var _last_earned: int = 0

func _ready() -> void:
	super._ready()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)
	_refresh_chrome()

func _on_locale_changed(_locale_code: String = "") -> void:
	_refresh_chrome()
	if visible and _last_scope != null:
		show_result(_last_scope, _last_victory, _last_earned)

func _refresh_chrome() -> void:
	App.initialize_if_needed()
	if _lbl_banner != null:
		SumiTheme.apply_display_font(_lbl_banner, 26)
	if _mvp_hdr != null:
		_mvp_hdr.text = App.l10n.t("result.mvp_header")
	if _btn_endless != null:
		_btn_endless.text = App.l10n.t("result.btn_endless")
	if _btn_shrine != null:
		_btn_shrine.text = App.l10n.t("result.btn_shrine")
	if _btn_retry != null:
		_btn_retry.text = App.l10n.t("result.btn_retry")
	if _btn_menu != null:
		_btn_menu.text = App.l10n.t("result.btn_menu")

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
	var is_reshow := (_last_scope == scope and visible)
	_last_scope = scope
	_last_victory = victory
	_last_earned = magatama_earned
	if not is_reshow:
		MobileUX.haptic_heavy()
	App.initialize_if_needed()
	_refresh_chrome()

	if victory:
		_lbl_banner.text = App.l10n.t("result.victory_banner")
		_lbl_banner.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.12))
	else:
		_lbl_banner.text = App.l10n.t("result.defeat_banner")
		_lbl_banner.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)

	var map_name: String = scope.state.map_data.display_name if scope.state.map_data != null else ""
	var total_mag: int = scope.state.meta_profile.magatama if scope.state.meta_profile != null else 0
	var cleared_waves: int = scope.state.wave_number if victory else maxi(0, scope.state.wave_number - 1)
	var mult: float = scope.state.map_data.magatama_multiplier if scope.state.map_data != null else 1.0
	var mult_badge: String = "（×%.2f）" % mult if mult > 1.0 else ""
	_lbl_summary.text = App.l10n.t("result.summary", {
		"map": map_name,
		"waves": cleared_waves,
		"earned": magatama_earned,
		"mult": mult_badge,
		"total": total_mag,
	})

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
	_lbl_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SumiTheme.apply_display_font(_lbl_banner, 26)
	root.add_child(_lbl_banner)

	_lbl_summary = Label.new()
	_lbl_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_summary.add_theme_font_size_override("font_size", 15)
	_lbl_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_lbl_summary)

	root.add_child(HSeparator.new())

	_mvp_hdr = Label.new()
	_mvp_hdr.add_theme_font_size_override("font_size", 16)
	_mvp_hdr.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_mvp_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_mvp_hdr)

	_mvp_list = VBoxContainer.new()
	_mvp_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mvp_list.add_theme_constant_override("separation", 6)
	root.add_child(_mvp_list)

	root.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	root.add_child(btn_row)

	_btn_endless = Button.new()
	_btn_endless.text = App.l10n.t("result.btn_endless") if App != null and App.l10n != null else "進入無盡模式"
	_btn_endless.custom_minimum_size = Vector2(0, 50)
	_btn_endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_endless, SumiTheme.COL_GOLD, SumiTheme.COL_GOLD.lightened(0.08))
	_btn_endless.pressed.connect(func():
		hide_overlay()
		emit_signal("request_continue_endless")
	)
	btn_row.add_child(_btn_endless)

	_btn_shrine = Button.new()
	_btn_shrine.custom_minimum_size = Vector2(0, 50)
	_btn_shrine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_shrine, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.lightened(0.1))
	_btn_shrine.pressed.connect(func(): emit_signal("request_open_shrine"))
	btn_row.add_child(_btn_shrine)

	_btn_retry = Button.new()
	_btn_retry.custom_minimum_size = Vector2(0, 50)
	_btn_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SumiTheme.style_accent_button(_btn_retry, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION_HOVER)
	_btn_retry.pressed.connect(func():
		hide_overlay()
		emit_signal("request_restart")
	)
	btn_row.add_child(_btn_retry)

	_btn_menu = Button.new()
	_btn_menu.custom_minimum_size = Vector2(0, 50)
	_btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_menu.pressed.connect(func():
		hide_overlay()
		emit_signal("request_return_menu")
	)
	btn_row.add_child(_btn_menu)
	_refresh_chrome()

func _rebuild_mvp_list(scope: BattleScope) -> void:
	for c in _mvp_list.get_children():
		c.queue_free()

	var mvps := scope.state.get_mvp_towers(4)
	if mvps.is_empty():
		var empty := Label.new()
		empty.text = App.l10n.t("result.mvp_empty")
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
		var infuse_tag := App.l10n.t("inspector.infuse_tag", {"lv": t.infuse_level}) if t.infuse_level > 0 else ""
		lbl.text = App.l10n.t("result.mvp_row", {
			"name": "%s%s" % [rank_prefix, sd.display_name if sd != null else t.shikigami_id],
			"infuse": infuse_tag,
			"tier": Enums.tier_name(t.tier),
			"dmg": "%.0f" % t.total_damage_dealt,
			"pct": "%.0f" % pct,
			"kills": t.kills,
		})
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
