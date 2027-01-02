class_name BoardView
extends Control

signal pending_cell_changed(cell: Vector2i, preview_info: Dictionary)
signal candidate_clicked(instance_id: int)
signal tower_selected(instance_id: int)
signal view_changed(zoom_level: float)

var scope: BattleScope
var remove_lantern_mode: bool = false
var pending_cell: Vector2i = Vector2i(-1, -1)
var pending_preview: Dictionary = {}
var selected_tower_id: int = -1
var highlighted_recipe_tower_ids: Array[int] = []
var tutorial_hint_cell: Vector2i = Vector2i(-1, -1)

var camera: BoardCamera = BoardCamera.new()
var vfx: BoardVfx = BoardVfx.new()
var renderer: BoardRenderer = BoardRenderer.new()

var zoom_level: float:
	get:
		return camera.zoom_level
	set(value):
		camera.zoom_level = value

var pan_offset: Vector2:
	get:
		return camera.pan_offset
	set(value):
		camera.pan_offset = value

var _anim_time: float = 0.0

func _ready() -> void:
	clip_contents = true

func bind_scope(p_scope: BattleScope) -> void:
	scope = p_scope
	scope.events.state_changed.connect(_on_state_changed)
	scope.events.combat_vfx.connect(_on_combat_vfx)
	scope.events.cell_vfx.connect(_on_cell_vfx)
	scope.events.tower_attacked.connect(_on_tower_attacked)
	scope.events.boss_incoming.connect(_on_boss_incoming)
	clear_pending()
	select_tower(-1)
	reset_view()
	queue_redraw()

func set_zoom(new_zoom: float) -> void:
	_bind_camera_context()
	camera.set_zoom(new_zoom)
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func zoom_in() -> void:
	set_zoom(zoom_level + 0.25)

func zoom_out() -> void:
	set_zoom(zoom_level - 0.25)

func reset_view() -> void:
	camera.reset_view()
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func set_hud_margins(left_m: float, top_m: float, right_m: float, bottom_m: float) -> void:
	camera.set_hud_margins(left_m, top_m, right_m, bottom_m)
	_bind_camera_context()
	camera.clamp_pan(size, _map_data())
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func get_cell_global_rect(cell: Vector2i) -> Rect2:
	camera.compute_layout(size, _map_data(), vfx.get_shake_offset())
	return camera.get_cell_global_rect(global_position, size, _map_data(), cell)

func clear_pending() -> void:
	pending_cell = Vector2i(-1, -1)
	pending_preview = {}
	emit_signal("pending_cell_changed", pending_cell, pending_preview)
	queue_redraw()

func select_tower(instance_id: int) -> void:
	if selected_tower_id == instance_id:
		queue_redraw()
		return
	selected_tower_id = instance_id
	emit_signal("tower_selected", selected_tower_id)
	queue_redraw()

func set_highlighted_recipe_towers(ids: Array[int]) -> void:
	highlighted_recipe_tower_ids = ids.duplicate()
	queue_redraw()

func clear_recipe_highlights() -> void:
	if not highlighted_recipe_tower_ids.is_empty():
		highlighted_recipe_tower_ids.clear()
		queue_redraw()

func set_tutorial_hint_cell(cell: Vector2i) -> void:
	if tutorial_hint_cell != cell:
		tutorial_hint_cell = cell
		queue_redraw()

func confirm_pending_placement() -> bool:
	if scope == null or pending_cell.x < 0:
		return false
	if not bool(pending_preview.get("valid", false)):
		MobileUX.haptic_error()
		return false
	var placed := scope.build_pick.place_candidate(pending_cell)
	if placed != null:
		MobileUX.haptic_confirm()
	clear_pending()
	return placed != null

func _on_state_changed() -> void:
	if scope != null and scope.state.phase != Enums.RunPhase.BUILD:
		if pending_cell.x >= 0:
			clear_pending()
	if scope != null and scope.state.phase == Enums.RunPhase.COMBAT:
		remove_lantern_mode = false
	if scope != null and selected_tower_id != -1:
		if scope.state.get_tower_by_id(selected_tower_id) == null:
			select_tower(-1)
	queue_redraw()

func _on_combat_vfx(effect_kind: String, from_pos: Vector2, to_pos: Vector2, color: Color, damage: float) -> void:
	vfx.on_combat_vfx(effect_kind, from_pos, to_pos, color, damage)

func _on_cell_vfx(effect_kind: String, cell: Vector2i, color: Color, label: String) -> void:
	vfx.on_cell_vfx(effect_kind, cell, color, label)
	queue_redraw()

func _on_tower_attacked(tower_id: int) -> void:
	vfx.on_tower_attacked(tower_id)

func _on_boss_incoming(wave_number: int, boss_name: String) -> void:
	vfx.on_boss_incoming(wave_number, boss_name)
	queue_redraw()

func _process(delta: float) -> void:
	if scope == null:
		return
	var needs_redraw: bool = false
	_anim_time += delta

	if scope.state.phase == Enums.RunPhase.COMBAT:
		scope.combat.step_combat(delta)
		needs_redraw = true
	elif scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK:
		scope.build_pick.step_build_countdown(delta)

	if not highlighted_recipe_tower_ids.is_empty() or tutorial_hint_cell.x >= 0:
		needs_redraw = true
	if vfx.step(delta):
		needs_redraw = true
	if needs_redraw:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if scope == null or scope.state.map_data == null:
		return
	_bind_camera_context()

	if event is InputEventMagnifyGesture:
		set_zoom(zoom_level * event.factor)
		accept_event()
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			camera.begin_touch(event.index, event.position)
		else:
			camera.end_touch(event.index)
		return

	if event is InputEventScreenDrag:
		var zoom_factor := camera.update_touch_drag(event.index, event.position)
		if camera.active_touch_count() == 2:
			if zoom_factor > 0.0:
				set_zoom(zoom_level * zoom_factor)
			accept_event()
			return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_in()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_out()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				camera.begin_pointer(event.position)
			elif camera.end_pointer():
				camera.compute_layout(size, scope.state.map_data, vfx.get_shake_offset())
				var cell := camera.screen_to_cell(event.position, scope.state.map_data)
				if not scope.state.map_data.is_in_bounds(cell):
					select_tower(-1)
					clear_pending()
					return
				_handle_cell_tap(cell)
	elif event is InputEventMouseMotion:
		if camera.update_pointer_drag(event.position, size, scope.state.map_data):
			emit_signal("view_changed", zoom_level)
			queue_redraw()

func _handle_cell_tap(cell: Vector2i) -> void:
	if remove_lantern_mode:
		if scope.economy.remove_stone_lantern(cell):
			remove_lantern_mode = false
		return

	var existing_tower := scope.state.get_tower_at(cell)
	if existing_tower != null and (not existing_tower.is_candidate or scope.state.phase == Enums.RunPhase.BUILD):
		clear_pending()
		select_tower(existing_tower.instance_id)
		MobileUX.haptic_tap()
		_play_sfx("tap")
		return

	if scope.state.phase == Enums.RunPhase.BUILD:
		select_tower(-1)
		# Two-step placement: 1st tap previews path & step delta; 2nd tap on same valid cell confirms
		if cell == pending_cell and bool(pending_preview.get("valid", false)):
			confirm_pending_placement()
		else:
			pending_cell = cell
			pending_preview = scope.build_pick.preview_place_candidate(cell)
			var ok := bool(pending_preview.get("valid", false))
			if ok:
				MobileUX.haptic_tap()
			else:
				MobileUX.haptic_error()
			_play_sfx("tap" if ok else "invalid")
			emit_signal("pending_cell_changed", pending_cell, pending_preview)
			queue_redraw()
	elif scope.state.phase == Enums.RunPhase.PICK:
		if existing_tower != null and existing_tower.is_candidate:
			# Two-step anti-misclick in PICK: 1st tap previews range & inspector; 2nd tap confirms keeping
			if selected_tower_id == existing_tower.instance_id:
				select_tower(-1)
				emit_signal("candidate_clicked", existing_tower.instance_id)
			else:
				select_tower(existing_tower.instance_id)
				MobileUX.haptic_tap()
				_play_sfx("tap")
		else:
			select_tower(-1)
	else:
		select_tower(-1)

func _draw() -> void:
	if scope == null or scope.state.map_data == null:
		return
	camera.compute_layout(size, scope.state.map_data, vfx.get_shake_offset())
	var view_state := {
		"pending_cell": pending_cell,
		"pending_preview": pending_preview,
		"selected_tower_id": selected_tower_id,
		"highlighted_recipe_tower_ids": highlighted_recipe_tower_ids,
		"remove_lantern_mode": remove_lantern_mode,
		"tutorial_hint_cell": tutorial_hint_cell,
	}
	renderer.draw_board(self, scope, camera, vfx, view_state, _get_ui_font(), _anim_time)

func _get_ui_font() -> Font:
	if App != null:
		App.initialize_if_needed()
		if App.asset_repo != null:
			var cf := App.asset_repo.get_custom_font()
			if cf != null:
				return cf
	return ThemeDB.fallback_font

func _map_data() -> MapData:
	if scope == null or scope.state == null:
		return null
	return scope.state.map_data

func _bind_camera_context() -> void:
	camera.bind_layout_context(size, _map_data())

func _play_sfx(sound_id: String) -> void:
	if App != null:
		App.initialize_if_needed()
		if App.audio != null:
			App.audio.play(sound_id)
