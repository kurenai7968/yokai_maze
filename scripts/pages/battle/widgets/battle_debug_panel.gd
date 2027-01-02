class_name BattleDebugPanel
extends PanelContainer

signal log_requested(msg: String)
signal meta_profile_changed
signal refresh_requested

var debug_opt_shikigami: OptionButton
var debug_opt_tier: OptionButton

var _scope: BattleScope
var _lbl_title: Label
var _btn_spirit: Button
var _btn_magatama: Button
var _btn_force: Button
var _btn_block: Button
var _wave_buttons: Array[Button] = []

func _ready() -> void:
	position = Vector2(16, 68)
	custom_minimum_size = Vector2(300, 0)
	visible = false
	_build_ui()
	App.initialize_if_needed()
	if App.l10n != null and not App.l10n.locale_changed.is_connected(_on_locale_changed):
		App.l10n.locale_changed.connect(_on_locale_changed)

func _on_locale_changed(_locale_code: String = "") -> void:
	refresh(_scope)

func toggle_visible() -> void:
	visible = not visible
	if visible:
		refresh(_scope)

func apply_safe_area_insets(left_i: float, top_i: float, _right_i: float, _bottom_i: float) -> void:
	position = Vector2(16.0 + left_i, 68.0 + top_i)

func refresh(scope: BattleScope) -> void:
	_scope = scope
	_refresh_labels()
	_rebuild_shikigami_options()

func _refresh_labels() -> void:
	App.initialize_if_needed()
	if _lbl_title != null:
		_lbl_title.text = App.l10n.t("debug.title")
	if _btn_spirit != null:
		_btn_spirit.text = App.l10n.t("debug.add_spirit")
	if _btn_magatama != null:
		_btn_magatama.text = App.l10n.t("debug.add_magatama")
	if _btn_force != null:
		_btn_force.text = App.l10n.t("debug.force_draw")
	if _btn_block != null:
		_btn_block.text = App.l10n.t("debug.block_test")
	for i in range(_wave_buttons.size()):
		var waves: Array[int] = [7, 10, 20]
		if i < waves.size():
			_wave_buttons[i].text = App.l10n.t("debug.jump_wave", {"wave": waves[i]})

func _rebuild_shikigami_options() -> void:
	if debug_opt_shikigami == null or debug_opt_tier == null:
		return
	App.initialize_if_needed()
	if App.data_repo == null:
		return
	var sid_sel: int = debug_opt_shikigami.selected
	var tier_sel: int = debug_opt_tier.selected
	debug_opt_shikigami.clear()
	debug_opt_tier.clear()
	for sid in App.data_repo.base_shikigami_ids:
		var sd: ShikigamiData = App.data_repo.get_shikigami(sid)
		debug_opt_shikigami.add_item(sd.display_name if sd != null else sid)
	for t in [Enums.Tier.PAPER, Enums.Tier.VERMILION, Enums.Tier.GOLD, Enums.Tier.DIVINE]:
		debug_opt_tier.add_item(Enums.tier_name(t))
	if sid_sel >= 0 and sid_sel < debug_opt_shikigami.item_count:
		debug_opt_shikigami.selected = sid_sel
	if tier_sel >= 0 and tier_sel < debug_opt_tier.item_count:
		debug_opt_tier.selected = tier_sel

func _build_ui() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	_lbl_title = Label.new()
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_title)
	var b_close := Button.new()
	b_close.text = "×"
	b_close.pressed.connect(func(): visible = false)
	hdr.add_child(b_close)

	var r1 := HBoxContainer.new()
	v.add_child(r1)
	_btn_spirit = Button.new()
	_btn_spirit.pressed.connect(func():
		if _scope != null:
			_scope.state.spirit += 500
			_scope.events.emit_signal("state_changed")
	)
	r1.add_child(_btn_spirit)

	_btn_magatama = Button.new()
	_btn_magatama.pressed.connect(func():
		if _scope != null and _scope.state.meta_profile != null:
			_scope.state.meta_profile.magatama += 500
			emit_signal("meta_profile_changed")
			emit_signal("refresh_requested")
	)
	r1.add_child(_btn_magatama)

	var r2 := HBoxContainer.new()
	v.add_child(r2)
	_wave_buttons.clear()
	for w_jump in [7, 10, 20]:
		var bw := Button.new()
		var jump_wave: int = w_jump
		bw.pressed.connect(func():
			if _scope != null:
				_scope.combat.debug_jump_to_wave(jump_wave)
		)
		r2.add_child(bw)
		_wave_buttons.append(bw)

	var r3 := HBoxContainer.new()
	v.add_child(r3)
	debug_opt_shikigami = OptionButton.new()
	r3.add_child(debug_opt_shikigami)

	debug_opt_tier = OptionButton.new()
	r3.add_child(debug_opt_tier)

	_btn_force = Button.new()
	_btn_force.pressed.connect(func():
		if _scope != null and App.data_repo != null:
			App.initialize_if_needed()
			var sid := App.data_repo.base_shikigami_ids[debug_opt_shikigami.selected]
			var tier := debug_opt_tier.selected
			_scope.draw.enqueue_forced_draw(sid, tier)
			var sd: ShikigamiData = App.data_repo.get_shikigami(sid)
			var dname := sd.display_name if sd != null else sid
			emit_signal("log_requested", App.l10n.t("debug.force_draw_log", {
				"name": dname,
				"tier": Enums.tier_name(tier),
			}))
	)
	v.add_child(_btn_force)

	_btn_block = Button.new()
	_btn_block.pressed.connect(func():
		if _scope != null:
			var sp := _scope.state.map_data.spawn_cell
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_scope.build_pick.force_block_cell_for_debug(sp + offset)
			_scope.build_pick.ensure_path_or_break_blockers()
	)
	v.add_child(_btn_block)
	refresh(_scope)
