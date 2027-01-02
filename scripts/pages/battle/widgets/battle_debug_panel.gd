class_name BattleDebugPanel
extends PanelContainer

signal log_requested(msg: String)
signal meta_profile_changed
signal refresh_requested

var debug_opt_shikigami: OptionButton
var debug_opt_tier: OptionButton

var _scope: BattleScope

func _ready() -> void:
	position = Vector2(16, 68)
	custom_minimum_size = Vector2(300, 0)
	visible = false
	_build_ui()

func toggle_visible() -> void:
	visible = not visible
	if visible:
		refresh(_scope)

func apply_safe_area_insets(left_i: float, top_i: float, _right_i: float, _bottom_i: float) -> void:
	position = Vector2(16.0 + left_i, 68.0 + top_i)

func refresh(scope: BattleScope) -> void:
	_scope = scope
	_rebuild_shikigami_options()

func _rebuild_shikigami_options() -> void:
	if debug_opt_shikigami == null:
		return
	App.initialize_if_needed()
	if debug_opt_shikigami.item_count > 0:
		return
	if App.data_repo == null:
		return
	for sid in App.data_repo.base_shikigami_ids:
		var sd: ShikigamiData = App.data_repo.get_shikigami(sid)
		debug_opt_shikigami.add_item(sd.display_name if sd != null else sid)

func _build_ui() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := Label.new()
	title.text = "Debug 測試面板 (F1)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var b_close := Button.new()
	b_close.text = "×"
	b_close.pressed.connect(func(): visible = false)
	hdr.add_child(b_close)

	var r1 := HBoxContainer.new()
	v.add_child(r1)
	var b_sp := Button.new()
	b_sp.text = "+500 靈力"
	b_sp.pressed.connect(func():
		if _scope != null:
			_scope.state.spirit += 500
			_scope.events.emit_signal("state_changed")
	)
	r1.add_child(b_sp)

	var b_mg := Button.new()
	b_mg.text = "+500 勾玉"
	b_mg.pressed.connect(func():
		if _scope != null and _scope.state.meta_profile != null:
			_scope.state.meta_profile.magatama += 500
			emit_signal("meta_profile_changed")
			emit_signal("refresh_requested")
	)
	r1.add_child(b_mg)

	var r2 := HBoxContainer.new()
	v.add_child(r2)
	for w_jump in [7, 10, 20]:
		var bw := Button.new()
		bw.text = "跳W%d" % w_jump
		var jump_wave: int = w_jump
		bw.pressed.connect(func():
			if _scope != null:
				_scope.combat.debug_jump_to_wave(jump_wave)
		)
		r2.add_child(bw)

	var r3 := HBoxContainer.new()
	v.add_child(r3)
	debug_opt_shikigami = OptionButton.new()
	r3.add_child(debug_opt_shikigami)

	debug_opt_tier = OptionButton.new()
	for t in [Enums.Tier.PAPER, Enums.Tier.VERMILION, Enums.Tier.GOLD, Enums.Tier.DIVINE]:
		debug_opt_tier.add_item(Enums.tier_name(t))
	r3.add_child(debug_opt_tier)

	var b_force := Button.new()
	b_force.text = "指定下次抽卡"
	b_force.pressed.connect(func():
		if _scope != null and App.data_repo != null:
			App.initialize_if_needed()
			var sid := App.data_repo.base_shikigami_ids[debug_opt_shikigami.selected]
			var tier := debug_opt_tier.selected
			_scope.draw.enqueue_forced_draw(sid, tier)
			var sd: ShikigamiData = App.data_repo.get_shikigami(sid)
			var dname := sd.display_name if sd != null else sid
			emit_signal("log_requested", "[Debug] 已預約下次抽卡：%s(%s)" % [dname, Enums.tier_name(tier)])
	)
	v.add_child(b_force)

	var b_block_test := Button.new()
	b_block_test.text = "測試異常堵路兜底"
	b_block_test.pressed.connect(func():
		if _scope != null:
			var sp := _scope.state.map_data.spawn_cell
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_scope.build_pick.force_block_cell_for_debug(sp + offset)
			_scope.build_pick.ensure_path_or_break_blockers()
	)
	v.add_child(b_block_test)
