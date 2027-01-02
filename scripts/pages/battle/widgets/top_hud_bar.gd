class_name TopHudBar
extends Control

signal codex_pressed
signal menu_pressed
signal speed_pressed
signal pause_pressed
signal phase_chip_pressed
signal reset_zoom_pressed
signal auto_countdown_pressed

var btn_pause: Button
var btn_auto_wave: Button
var btn_speed: Button
var btn_codex: Button
var btn_settings: Button
var btn_reset_zoom: Button

var _top_row: HBoxContainer
var _phase_chip: PanelContainer
var _lbl_phase_chip: Label
var _lbl_wave: Label
var _lbl_hp: Label
var _lbl_spirit: Label
var _lbl_magatama: Label
var _lbl_path_steps: Label
var _lbl_enemies_left: Label
var _lbl_seed: Label

var _wave_trait_chip: PanelContainer
var _lbl_wave_trait: Label

var _icon_pause: SumiIcon
var _icon_auto_wave: SumiIcon
var _icon_reset_zoom: SumiIcon
var _icon_codex: SumiIcon
var _icon_settings: SumiIcon

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = 14.0
	offset_top = 10.0
	offset_right = -14.0
	offset_bottom = 58.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

func _build_ui() -> void:
	_top_row = HBoxContainer.new()
	_top_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_row.add_theme_constant_override("separation", 8)
	add_child(_top_row)

	var status_pill := PanelContainer.new()
	status_pill.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INK_BORDER, 2, 12, 6))
	_top_row.add_child(status_pill)

	var st_row := HBoxContainer.new()
	st_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_row.add_theme_constant_override("separation", 10)
	status_pill.add_child(st_row)

	_phase_chip = PanelContainer.new()
	_phase_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_phase_chip.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION.darkened(0.2), 1, 10, 6))
	_phase_chip.gui_input.connect(_on_phase_chip_gui_input)
	st_row.add_child(_phase_chip)

	_lbl_phase_chip = Label.new()
	_lbl_phase_chip.add_theme_font_size_override("font_size", 14)
	_lbl_phase_chip.add_theme_color_override("font_color", Color("#FAF6EE"))
	_lbl_phase_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_chip.add_child(_lbl_phase_chip)

	_lbl_wave = Label.new()
	_lbl_wave.add_theme_font_size_override("font_size", 15)
	_lbl_wave.add_theme_color_override("font_color", SumiTheme.COL_INK_DARK)
	st_row.add_child(_lbl_wave)

	_lbl_hp = Label.new()
	_lbl_hp.add_theme_font_size_override("font_size", 15)
	_lbl_hp.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	st_row.add_child(_lbl_hp)

	_lbl_spirit = Label.new()
	_lbl_spirit.add_theme_font_size_override("font_size", 15)
	_lbl_spirit.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	st_row.add_child(_lbl_spirit)

	_lbl_magatama = Label.new()
	_lbl_magatama.add_theme_font_size_override("font_size", 14)
	_lbl_magatama.add_theme_color_override("font_color", SumiTheme.COL_GOLD.darkened(0.18))
	st_row.add_child(_lbl_magatama)

	_lbl_path_steps = Label.new()
	_lbl_path_steps.add_theme_font_size_override("font_size", 13)
	_lbl_path_steps.add_theme_color_override("font_color", SumiTheme.COL_JADE)
	_lbl_path_steps.visible = false
	st_row.add_child(_lbl_path_steps)

	_lbl_enemies_left = Label.new()
	_lbl_enemies_left.add_theme_font_size_override("font_size", 13)
	_lbl_enemies_left.add_theme_color_override("font_color", SumiTheme.COL_VERMILION)
	_lbl_enemies_left.visible = false
	st_row.add_child(_lbl_enemies_left)

	_lbl_seed = Label.new()
	_lbl_seed.add_theme_font_size_override("font_size", 12)
	_lbl_seed.add_theme_color_override("font_color", SumiTheme.COL_INK_MUTED)
	_lbl_seed.visible = false
	st_row.add_child(_lbl_seed)

	_wave_trait_chip = PanelContainer.new()
	_wave_trait_chip.visible = false
	_wave_trait_chip.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, SumiTheme.COL_INDIGO, 2, 10, 6))
	_top_row.add_child(_wave_trait_chip)

	_lbl_wave_trait = Label.new()
	_lbl_wave_trait.add_theme_font_size_override("font_size", 13)
	_lbl_wave_trait.add_theme_color_override("font_color", SumiTheme.COL_INDIGO)
	_wave_trait_chip.add_child(_lbl_wave_trait)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_row.add_child(sp)

	btn_pause = Button.new()
	btn_pause.custom_minimum_size = Vector2(44, 44)
	SumiTheme.style_pill_button(btn_pause)
	_icon_pause = SumiIcon.attach_icon_to_button(btn_pause, "pause", SumiTheme.COL_INK_DARK, Vector2(18, 18))
	btn_pause.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("pause_pressed")
	)
	_top_row.add_child(btn_pause)

	btn_auto_wave = Button.new()
	btn_auto_wave.custom_minimum_size = Vector2(44, 44)
	SumiTheme.style_pill_button(btn_auto_wave)
	_icon_auto_wave = SumiIcon.attach_icon_to_button(btn_auto_wave, "countdown", SumiTheme.COL_INK_DARK, Vector2(18, 18))
	btn_auto_wave.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("auto_countdown_pressed")
	)
	_top_row.add_child(btn_auto_wave)

	btn_speed = Button.new()
	btn_speed.text = "1x"
	btn_speed.custom_minimum_size = Vector2(52, 44)
	SumiTheme.style_pill_button(btn_speed)
	btn_speed.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("speed_pressed")
	)
	_top_row.add_child(btn_speed)

	btn_reset_zoom = Button.new()
	btn_reset_zoom.custom_minimum_size = Vector2(44, 44)
	btn_reset_zoom.visible = false
	SumiTheme.style_pill_button(btn_reset_zoom)
	_icon_reset_zoom = SumiIcon.attach_icon_to_button(btn_reset_zoom, "recenter", SumiTheme.COL_INK_DARK, Vector2(18, 18))
	btn_reset_zoom.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("reset_zoom_pressed")
	)
	_top_row.add_child(btn_reset_zoom)

	btn_codex = Button.new()
	btn_codex.custom_minimum_size = Vector2(44, 44)
	SumiTheme.style_pill_button(btn_codex)
	_icon_codex = SumiIcon.attach_icon_to_button(btn_codex, "codex", SumiTheme.COL_INK_DARK, Vector2(18, 18))
	btn_codex.pressed.connect(func():
		MobileUX.haptic_tap()
		emit_signal("codex_pressed")
	)
	_top_row.add_child(btn_codex)

	btn_settings = Button.new()
	btn_settings.custom_minimum_size = Vector2(44, 44)
	SumiTheme.style_pill_button(btn_settings)
	_icon_settings = SumiIcon.attach_icon_to_button(btn_settings, "menu", SumiTheme.COL_INK_DARK, Vector2(18, 18))
	btn_settings.pressed.connect(func(): emit_signal("menu_pressed"))
	_top_row.add_child(btn_settings)

func _on_phase_chip_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		MobileUX.haptic_tap()
		emit_signal("phase_chip_pressed")

func apply_safe_area_insets(left_i: float, top_i: float, right_i: float, _bottom_i: float) -> void:
	offset_left = 14.0 + left_i
	offset_top = 10.0 + top_i
	offset_right = -14.0 - right_i
	offset_bottom = 58.0 + top_i

func update_combat_counter(scope: BattleScope) -> void:
	if scope == null or _lbl_enemies_left == null:
		return
	var is_combat := (scope.state.phase == Enums.RunPhase.COMBAT and scope.state.active_wave != null)
	_lbl_enemies_left.visible = is_combat
	if not is_combat:
		return
	var alive_count: int = 0
	for e in scope.state.enemies:
		if e.alive:
			alive_count += 1
	var rem: int = scope.state.pending_spawn_count + alive_count
	var total: int = scope.state.active_wave.count
	_lbl_enemies_left.text = App.l10n.t("hud.enemies_left", {"rem": rem, "total": total})

func _update_wave_trait_chip(scope: BattleScope) -> void:
	if _wave_trait_chip == null or _lbl_wave_trait == null:
		return
	var show_preview := (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK)
	var upcoming := scope.combat.get_upcoming_wave() if show_preview else null
	if upcoming == null:
		_wave_trait_chip.visible = false
		return
	var traits: PackedStringArray = []
	var accent := SumiTheme.COL_INK_BORDER
	var text_col := SumiTheme.COL_INK_DARK
	if upcoming.is_boss:
		traits.append(App.l10n.t("wave.trait_boss"))
		accent = SumiTheme.COL_VERMILION
		text_col = SumiTheme.COL_VERMILION
	if upcoming.is_flying:
		traits.append(App.l10n.t("wave.trait_flying"))
		if accent == SumiTheme.COL_INK_BORDER:
			accent = SumiTheme.COL_INDIGO
			text_col = SumiTheme.COL_INDIGO
	if upcoming.armor >= 0.2:
		traits.append(App.l10n.t("wave.trait_armored"))
	if upcoming.speed >= 2.8:
		traits.append(App.l10n.t("wave.trait_fast"))
		if accent == SumiTheme.COL_INK_BORDER:
			accent = SumiTheme.COL_GOLD
			text_col = SumiTheme.COL_GOLD.darkened(0.18)
	if upcoming.count >= 16:
		traits.append(App.l10n.t("wave.trait_swarm"))
	if traits.is_empty():
		traits.append(App.l10n.t("wave.trait_normal"))
	_lbl_wave_trait.text = "%s ×%d" % ["・".join(traits), upcoming.count]
	_lbl_wave_trait.add_theme_color_override("font_color", text_col)
	_wave_trait_chip.add_theme_stylebox_override("panel", SumiTheme.make_pill(SumiTheme.COL_GLASS_WASHI, accent, 2, 10, 6))
	_wave_trait_chip.visible = true

func refresh(scope: BattleScope, zoom_level: float) -> void:
	if scope == null or scope.state.map_data == null:
		return
	App.initialize_if_needed()
	var mag := scope.state.meta_profile.magatama if scope.state.meta_profile != null else 0
	var max_wave: int = App.balance.standard_max_wave if App.balance != null else 20
	if scope.state.endless_mode:
		_lbl_wave.text = App.l10n.t("hud.wave_endless", {"wave": scope.state.wave_number})
	else:
		_lbl_wave.text = App.l10n.t("hud.wave_standard", {"wave": scope.state.wave_number, "max": max_wave})
	_lbl_hp.text = "♥ %d" % scope.state.shrine_hp
	_lbl_spirit.text = "◆ %d" % scope.state.spirit
	_lbl_magatama.text = "◇ %d" % mag

	var is_prep := (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK)
	if _lbl_path_steps != null:
		_lbl_path_steps.visible = is_prep
		if is_prep and scope.pathfinder != null:
			var full_path := scope.pathfinder.compute_full_path()
			_lbl_path_steps.text = App.l10n.t("hud.path_steps", {"steps": maxi(0, full_path.size() - 1)})

	update_combat_counter(scope)
	_update_wave_trait_chip(scope)

	if _lbl_seed != null:
		if scope.state.map_data.is_random and scope.state.map_data.map_seed > 0:
			_lbl_seed.visible = true
			_lbl_seed.text = "%s ×%.2f" % [scope.state.map_data.seed_code(), scope.state.map_data.magatama_multiplier]
		else:
			_lbl_seed.visible = false

	update_phase_chip(scope)

	btn_speed.text = "%dx" % int(scope.state.battle_speed)
	var is_combat := (scope.state.phase == Enums.RunPhase.COMBAT)
	btn_pause.visible = is_combat
	btn_pause.tooltip_text = App.l10n.t("hud.resume") if scope.state.is_paused else App.l10n.t("hud.pause")
	if _icon_pause != null:
		_icon_pause.icon_kind = "play" if scope.state.is_paused else "pause"
		_icon_pause.icon_color = Color("#FAF6EE") if (scope.state.is_paused and is_combat) else SumiTheme.COL_INK_DARK
	if scope.state.is_paused and is_combat:
		SumiTheme.style_pill_button(btn_pause, SumiTheme.COL_VERMILION, SumiTheme.COL_VERMILION.darkened(0.2), Color("#FAF6EE"))
	else:
		SumiTheme.style_pill_button(btn_pause)

	if btn_auto_wave != null:
		btn_auto_wave.tooltip_text = App.l10n.t("hud.countdown_on") if scope.state.auto_countdown_enabled else App.l10n.t("hud.countdown_off")
		if _icon_auto_wave != null:
			_icon_auto_wave.icon_color = Color("#FAF6EE") if scope.state.auto_countdown_enabled else SumiTheme.COL_INK_DARK
		if scope.state.auto_countdown_enabled:
			SumiTheme.style_pill_button(btn_auto_wave, SumiTheme.COL_INDIGO, SumiTheme.COL_INDIGO.darkened(0.2), Color("#FAF6EE"))
		else:
			SumiTheme.style_pill_button(btn_auto_wave)

	if btn_reset_zoom != null:
		btn_reset_zoom.tooltip_text = App.l10n.t("hud.reset_zoom")
		btn_reset_zoom.visible = zoom_level > 1.05
	if btn_codex != null:
		btn_codex.tooltip_text = App.l10n.t("hud.codex")
	if btn_settings != null:
		btn_settings.tooltip_text = App.l10n.t("hud.menu")

func update_phase_chip(scope: BattleScope) -> void:
	if scope == null or _lbl_phase_chip == null or _phase_chip == null:
		return
	var cands := scope.state.get_candidates()
	var chip_col := SumiTheme.COL_VERMILION
	var sec: int = maxi(0, ceili(scope.state.build_countdown))
	match scope.state.phase:
		Enums.RunPhase.BUILD:
			_lbl_phase_chip.text = (
				App.l10n.t("hud.phase_build_cd", {"count": cands.size(), "sec": sec})
				if scope.state.auto_countdown_enabled
				else App.l10n.t("hud.phase_build", {"count": cands.size()})
			)
			chip_col = SumiTheme.COL_VERMILION if (scope.state.auto_countdown_enabled and sec <= 5) else SumiTheme.COL_INDIGO
		Enums.RunPhase.PICK:
			_lbl_phase_chip.text = (
				App.l10n.t("hud.phase_pick_cd", {"sec": sec})
				if scope.state.auto_countdown_enabled
				else App.l10n.t("hud.phase_pick")
			)
			chip_col = SumiTheme.COL_VERMILION if (scope.state.auto_countdown_enabled and sec <= 5) else SumiTheme.COL_GOLD
		Enums.RunPhase.COMBAT:
			_lbl_phase_chip.text = App.l10n.t("hud.phase_paused") if scope.state.is_paused else App.l10n.t("hud.phase_combat")
			chip_col = SumiTheme.COL_VERMILION
		Enums.RunPhase.VICTORY:
			_lbl_phase_chip.text = App.l10n.t("hud.phase_victory")
			chip_col = SumiTheme.COL_GOLD
		Enums.RunPhase.DEFEAT:
			_lbl_phase_chip.text = App.l10n.t("hud.phase_defeat")
			chip_col = SumiTheme.COL_INK_MUTED
	_phase_chip.add_theme_stylebox_override("panel", SumiTheme.make_box(chip_col, chip_col.darkened(0.2), 1, 10, 6))
