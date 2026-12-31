class_name BoardView
extends Control

signal pending_cell_changed(cell: Vector2i, preview_info: Dictionary)
signal candidate_clicked(instance_id: int)
signal tower_selected(instance_id: int)
signal view_changed(zoom_level: float)

const MAX_DAMAGE_POPUPS: int = 36
const MAX_VFX_EFFECTS: int = 80
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 2.0
const DRAG_THRESHOLD_PX: float = 10.0

var controller: RunController
var remove_lantern_mode: bool = false
var pending_cell: Vector2i = Vector2i(-1, -1)
var pending_preview: Dictionary = {}
var selected_tower_id: int = -1
var highlighted_recipe_tower_ids: Array[int] = []

var zoom_level: float = 1.0
var pan_offset: Vector2 = Vector2.ZERO
var _is_pointer_down: bool = false
var _is_dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _active_touches: Dictionary = {}  # touch_index -> Vector2
var _last_pinch_dist: float = 0.0

# Typed combat VFX: {"kind": String, "from": Vector2, "to": Vector2, "color": Color, "ttl": float, "max_ttl": float}
var vfx_effects: Array[Dictionary] = []
# Cell bursts (place / keep / merge / synthesize / remove)
var cell_bursts: Array[Dictionary] = []
# Floating damage numbers: {"pos": Vector2, "text": String, "color": Color, "ttl": float, "max_ttl": float}
var damage_popups: Array[Dictionary] = []
# Combat Juice: tower attack squash-and-stretch pulses, screen shake, and grand seal/Boss banner
var _tower_attack_pulses: Dictionary = {}  # instance_id -> remaining seconds
var _shake_timer: float = 0.0
var _shake_max: float = 0.25
var _shake_intensity: float = 0.0
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = Color("#C43B2B")
var _banner_ttl: float = 0.0
var _banner_max_ttl: float = 2.0

var _cell_size: float = 44.0
var _board_origin: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _hud_margin_left: float = 16.0
var _hud_margin_top: float = 64.0
var _hud_margin_right: float = 16.0
var _hud_margin_bottom: float = 92.0

func _ready() -> void:
	clip_contents = true

func bind_controller(p_controller: RunController) -> void:
	controller = p_controller
	controller.state_changed.connect(_on_state_changed)
	controller.combat_vfx.connect(_on_combat_vfx)
	controller.cell_vfx.connect(_on_cell_vfx)
	controller.tower_attacked.connect(_on_tower_attacked)
	controller.boss_incoming.connect(_on_boss_incoming)
	clear_pending()
	select_tower(-1)
	reset_view()
	queue_redraw()

func set_zoom(new_zoom: float) -> void:
	zoom_level = clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	if zoom_level <= 1.001:
		zoom_level = 1.0
		pan_offset = Vector2.ZERO
	else:
		_clamp_pan()
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func zoom_in() -> void:
	set_zoom(zoom_level + 0.25)

func zoom_out() -> void:
	set_zoom(zoom_level - 0.25)

func reset_view() -> void:
	zoom_level = 1.0
	pan_offset = Vector2.ZERO
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func set_hud_margins(left_m: float, top_m: float, right_m: float, bottom_m: float) -> void:
	_hud_margin_left = left_m
	_hud_margin_top = top_m
	_hud_margin_right = right_m
	_hud_margin_bottom = bottom_m
	_clamp_pan()
	emit_signal("view_changed", zoom_level)
	queue_redraw()

func get_cell_global_rect(cell: Vector2i) -> Rect2:
	_compute_layout()
	var local_pos := _board_origin + Vector2(float(cell.x), float(cell.y)) * _cell_size
	return Rect2(global_position + local_pos, Vector2(_cell_size, _cell_size))

func _clamp_pan() -> void:
	if controller == null or controller.map_data == null:
		return
	var g := controller.map_data.grid_size
	var avail_w: float = maxf(64.0, size.x - _hud_margin_left - _hud_margin_right)
	var avail_h: float = maxf(64.0, size.y - _hud_margin_top - _hud_margin_bottom)
	var base_cs := floorf(minf(avail_w / float(g.x), avail_h / float(g.y)))
	var scaled_w := base_cs * zoom_level * float(g.x)
	var scaled_h := base_cs * zoom_level * float(g.y)
	var max_x := maxf(0.0, (scaled_w - avail_w) * 0.5 + 36.0)
	var max_y := maxf(0.0, (scaled_h - avail_h) * 0.5 + 36.0)
	pan_offset.x = clampf(pan_offset.x, -max_x, max_x)
	pan_offset.y = clampf(pan_offset.y, -max_y, max_y)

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

func confirm_pending_placement() -> bool:
	if controller == null or pending_cell.x < 0:
		return false
	if not bool(pending_preview.get("valid", false)):
		MobileUX.haptic_error()
		return false
	var placed := controller.place_candidate(pending_cell)
	if placed != null:
		MobileUX.haptic_confirm()
	clear_pending()
	return placed != null

func _on_state_changed() -> void:
	if controller != null and controller.phase != Enums.RunPhase.BUILD:
		if pending_cell.x >= 0:
			clear_pending()
	if controller != null and controller.phase == Enums.RunPhase.COMBAT:
		remove_lantern_mode = false
	if controller != null and selected_tower_id != -1:
		if controller.get_tower_by_id(selected_tower_id) == null:
			select_tower(-1)
	queue_redraw()

func _on_combat_vfx(effect_kind: String, from_pos: Vector2, to_pos: Vector2, color: Color, damage: float) -> void:
	if vfx_effects.size() >= MAX_VFX_EFFECTS:
		vfx_effects.pop_front()
	var duration: float = 0.22 if (effect_kind == "chain" or effect_kind == "anti_air_chain" or effect_kind == "frost_shred") else 0.18
	vfx_effects.append({
		"kind": effect_kind,
		"from": from_pos,
		"to": to_pos,
		"color": color,
		"ttl": duration,
		"max_ttl": duration,
	})
	if damage >= 1.0:
		if damage_popups.size() >= MAX_DAMAGE_POPUPS:
			damage_popups.pop_front()
		var pop_col := color.darkened(0.15)
		var label := str(int(roundf(damage)))
		if effect_kind == "shred" or effect_kind == "frost_shred":
			label += " 破"
		elif effect_kind == "burn" or effect_kind == "burn_slow":
			pop_col = Color("#C84B31")
		damage_popups.append({
			"pos": to_pos + Vector2(randf_range(-0.18, 0.18), -0.25),
			"text": label,
			"color": pop_col,
			"ttl": 0.52,
			"max_ttl": 0.52,
		})

func _on_cell_vfx(effect_kind: String, cell: Vector2i, color: Color, label: String) -> void:
	var dur: float = 0.78 if effect_kind == "synthesize" else (0.48 if effect_kind == "merge" else 0.34)
	cell_bursts.append({
		"kind": effect_kind,
		"cell": cell,
		"color": color,
		"label": label,
		"ttl": dur,
		"max_ttl": dur,
	})
	if effect_kind == "synthesize":
		MobileUX.haptic_heavy()
		_trigger_shake(5.5, 0.28)
		_show_center_banner("【結印・%s】" % label, "大妖怪降臨結界！", Color("#C43B2B"), 1.85)
	elif effect_kind == "merge":
		MobileUX.haptic_heavy()
		_trigger_shake(3.2, 0.20)
		_show_center_banner("【同回合直合・%s】" % label, "式神靈力昇華！", Color("#C6932B"), 1.35)

func _on_tower_attacked(tower_id: int) -> void:
	_tower_attack_pulses[tower_id] = 0.22

func _on_boss_incoming(wave_number: int, boss_name: String) -> void:
	MobileUX.haptic_heavy()
	_trigger_shake(4.5, 0.34)
	_show_center_banner("【%s・降臨】" % boss_name, "第 %d 波首領襲來！" % wave_number, Color("#8E1F15"), 2.35)

func _trigger_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)
	_shake_max = maxf(0.01, _shake_timer)

func _show_center_banner(main_txt: String, sub_txt: String, col: Color, duration: float) -> void:
	_banner_text = main_txt
	_banner_sub = sub_txt
	_banner_color = col
	_banner_ttl = duration
	_banner_max_ttl = duration
	queue_redraw()

func _process(delta: float) -> void:
	if controller == null:
		return
	var needs_redraw: bool = false
	_anim_time += delta

	if controller.phase == Enums.RunPhase.COMBAT:
		controller.step_combat(delta)
		needs_redraw = true
	elif controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK:
		controller.step_build_countdown(delta)

	if not highlighted_recipe_tower_ids.is_empty():
		needs_redraw = true

	if not vfx_effects.is_empty():
		var alive_fx: Array[Dictionary] = []
		for fx in vfx_effects:
			fx["ttl"] = float(fx["ttl"]) - delta
			if float(fx["ttl"]) > 0.0:
				alive_fx.append(fx)
		vfx_effects = alive_fx
		needs_redraw = true

	if not cell_bursts.is_empty():
		var alive_b: Array[Dictionary] = []
		for b in cell_bursts:
			b["ttl"] = float(b["ttl"]) - delta
			if float(b["ttl"]) > 0.0:
				alive_b.append(b)
		cell_bursts = alive_b
		needs_redraw = true

	if not damage_popups.is_empty():
		var alive_p: Array[Dictionary] = []
		for p in damage_popups:
			p["ttl"] = float(p["ttl"]) - delta
			p["pos"] = Vector2(p["pos"]) + Vector2(0.0, -0.75 * delta)
			if float(p["ttl"]) > 0.0:
				alive_p.append(p)
		damage_popups = alive_p
		needs_redraw = true

	if not _tower_attack_pulses.is_empty():
		var done_ids: Array = []
		for tid in _tower_attack_pulses.keys():
			var rem: float = float(_tower_attack_pulses[tid]) - delta
			if rem <= 0.0:
				done_ids.append(tid)
			else:
				_tower_attack_pulses[tid] = rem
		for tid in done_ids:
			_tower_attack_pulses.erase(tid)
		needs_redraw = true

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		needs_redraw = true

	if _banner_ttl > 0.0:
		_banner_ttl = maxf(0.0, _banner_ttl - delta)
		needs_redraw = true

	if needs_redraw:
		queue_redraw()

func _compute_layout() -> void:
	if controller == null or controller.map_data == null:
		return
	var g := controller.map_data.grid_size
	var avail_w: float = maxf(64.0, size.x - _hud_margin_left - _hud_margin_right)
	var avail_h: float = maxf(64.0, size.y - _hud_margin_top - _hud_margin_bottom)
	var base_cs := floorf(minf(avail_w / float(g.x), avail_h / float(g.y)))
	_cell_size = base_cs * zoom_level
	var total_w := _cell_size * float(g.x)
	var total_h := _cell_size * float(g.y)
	_clamp_pan()
	var shake_off := Vector2.ZERO
	if _shake_timer > 0.0:
		var strength: float = _shake_intensity * (_shake_timer / maxf(0.01, _shake_max))
		shake_off = Vector2(sin(_anim_time * 68.0), cos(_anim_time * 54.0)) * strength
	var center_x := _hud_margin_left + (avail_w - total_w) * 0.5
	var center_y := _hud_margin_top + (avail_h - total_h) * 0.5
	_board_origin = Vector2(center_x, center_y) + pan_offset + shake_off

func _grid_to_center(cell_pos: Vector2) -> Vector2:
	return _board_origin + (cell_pos + Vector2(0.5, 0.5)) * _cell_size

func _screen_to_cell(local_pos: Vector2) -> Vector2i:
	var rel := (local_pos - _board_origin) / _cell_size
	return Vector2i(int(floorf(rel.x)), int(floorf(rel.y)))

func _gui_input(event: InputEvent) -> void:
	if controller == null or controller.map_data == null:
		return

	# Trackpad / mobile pinch gesture
	if event is InputEventMagnifyGesture:
		set_zoom(zoom_level * event.factor)
		accept_event()
		return

	# Multi-touch pinch-to-zoom for mobile screens
	if event is InputEventScreenTouch:
		if event.pressed:
			_active_touches[event.index] = event.position
			if _active_touches.size() == 2:
				var pts := _active_touches.values()
				_last_pinch_dist = Vector2(pts[0]).distance_to(Vector2(pts[1]))
				_is_dragging = true
		else:
			_active_touches.erase(event.index)
			if _active_touches.size() < 2:
				_last_pinch_dist = 0.0
		return

	if event is InputEventScreenDrag:
		_active_touches[event.index] = event.position
		if _active_touches.size() == 2:
			var pts := _active_touches.values()
			var cur_dist := Vector2(pts[0]).distance_to(Vector2(pts[1]))
			if _last_pinch_dist > 10.0:
				set_zoom(zoom_level * (cur_dist / _last_pinch_dist))
			_last_pinch_dist = cur_dist
			accept_event()
			return

	# Mouse wheel zoom + left-button click/drag pan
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
				_is_pointer_down = true
				_is_dragging = false
				_press_pos = event.position
				_last_drag_pos = event.position
			else:
				var was_drag := _is_dragging
				_is_pointer_down = false
				_is_dragging = false
				if not was_drag and _active_touches.size() < 2:
					_compute_layout()
					var cell := _screen_to_cell(event.position)
					if not controller.map_data.is_in_bounds(cell):
						select_tower(-1)
						clear_pending()
						return
					_handle_cell_tap(cell)
	elif event is InputEventMouseMotion and _is_pointer_down and zoom_level > 1.001 and _active_touches.size() < 2:
		var delta_move: Vector2 = event.position - _last_drag_pos
		if not _is_dragging and event.position.distance_to(_press_pos) >= DRAG_THRESHOLD_PX:
			_is_dragging = true
		if _is_dragging:
			pan_offset += delta_move
			_clamp_pan()
			_last_drag_pos = event.position
			emit_signal("view_changed", zoom_level)
			queue_redraw()

func _handle_cell_tap(cell: Vector2i) -> void:
	# Lantern removal mode (blocked automatically during COMBAT)
	if remove_lantern_mode:
		if controller.remove_stone_lantern(cell):
			remove_lantern_mode = false
		return

	# Clicking any existing permanent tower (or unfinalized candidate during BUILD) selects it for inspection
	var existing_tower := controller.get_tower_at(cell)
	if existing_tower != null and (not existing_tower.is_candidate or controller.phase == Enums.RunPhase.BUILD):
		clear_pending()
		select_tower(existing_tower.instance_id)
		MobileUX.haptic_tap()
		if SoundManager != null:
			SoundManager.play("tap")
		return

	if controller.phase == Enums.RunPhase.BUILD:
		select_tower(-1)
		# Two-step placement: 1st tap previews path & step delta; 2nd tap on same valid cell confirms
		if cell == pending_cell and bool(pending_preview.get("valid", false)):
			confirm_pending_placement()
		else:
			pending_cell = cell
			pending_preview = controller.preview_place_candidate(cell)
			var ok := bool(pending_preview.get("valid", false))
			if ok:
				MobileUX.haptic_tap()
			else:
				MobileUX.haptic_error()
			if SoundManager != null:
				SoundManager.play("tap" if ok else "invalid")
			emit_signal("pending_cell_changed", pending_cell, pending_preview)
			queue_redraw()
	elif controller.phase == Enums.RunPhase.PICK:
		if existing_tower != null and existing_tower.is_candidate:
			emit_signal("candidate_clicked", existing_tower.instance_id)
		else:
			select_tower(-1)
	else:
		# COMBAT / VICTORY / DEFEAT: tapping non-tower deselects inspector
		select_tower(-1)

func _draw() -> void:
	if controller == null or controller.map_data == null:
		return
	_compute_layout()
	var g := controller.map_data.grid_size
	var font := _get_ui_font()

	# 1. Warm washi paper backdrop with procedural/custom paper texture
	var board_rect := Rect2(_board_origin, Vector2(g.x, g.y) * _cell_size)
	draw_rect(board_rect.grow(10.0), Color("#E3D7BF"), true)
	draw_rect(board_rect.grow(10.0), Color("#6B6053"), false, 1.5)
	var washi := ArtRegistry.get_washi_texture() if ArtRegistry != null else null
	if washi != null:
		draw_texture_rect(washi, board_rect, true)
	else:
		draw_rect(board_rect, Color("#F6F0E4"), true)
	draw_rect(board_rect, Color("#3E3831"), false, 2.6)

	# 2. Grid cells & ink lines
	for x in range(g.x):
		for y in range(g.y):
			var c := Vector2i(x, y)
			var rect := Rect2(_board_origin + Vector2(x, y) * _cell_size, Vector2(_cell_size, _cell_size))
			var ct := controller.pathfinder.get_cell_type(c)
			if ct == Enums.CellType.BLOCKED_FIXED:
				_draw_natural_obstacle(rect)
			elif ct == Enums.CellType.STONE_LANTERN:
				_draw_stone_lantern(rect)
			draw_rect(rect, Color(0.25, 0.22, 0.19, 0.15), false, 1.0)

	# 3. Current ground maze path (ink wash line)
	var cur_path := controller.pathfinder.compute_full_path()
	_draw_grid_polyline(cur_path, Color(0.22, 0.20, 0.18, 0.42), 2.6)

	# 4. Upcoming Air Wave preview line during BUILD / PICK
	var upcoming := controller.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK):
		var fly_path := controller.pathfinder.compute_flying_path()
		_draw_dashed_grid_polyline(fly_path, Color(0.18, 0.44, 0.65, 0.80), 3.0)

	# 5. Selected tower Attack Range Circle (drawn beneath towers so tokens pop cleanly)
	if selected_tower_id != -1:
		var sel := controller.get_tower_by_id(selected_tower_id)
		if sel != null:
			_draw_selected_tower_range(sel, font)

	# 6. Two-step placement preview path & badge
	if controller.phase == Enums.RunPhase.BUILD and pending_cell.x >= 0:
		var p_rect := Rect2(_board_origin + Vector2(pending_cell) * _cell_size, Vector2(_cell_size, _cell_size))
		if bool(pending_preview.get("valid", false)):
			var new_path: PackedVector2Array = pending_preview["new_path"]
			_draw_grid_polyline(new_path, Color("#C43B2B"), 3.2)
			draw_rect(p_rect.grow(-2.0), Color(0.77, 0.23, 0.17, 0.22), true)
			draw_rect(p_rect.grow(-2.0), Color("#C43B2B"), false, 2.8)
			var delta_steps: int = int(pending_preview.get("delta_steps", 0))
			var badge := "+%d" % delta_steps if delta_steps > 0 else ("%d" % delta_steps if delta_steps < 0 else "±0")
			draw_string(font, p_rect.position + Vector2(4, _cell_size * 0.62), badge, HORIZONTAL_ALIGNMENT_CENTER, _cell_size - 8.0, 14, Color("#8E1F15"))
		else:
			draw_rect(p_rect.grow(-2.0), Color(0.75, 0.15, 0.15, 0.30), true)
			draw_line(p_rect.position + Vector2(6, 6), p_rect.end - Vector2(6, 6), Color("#B02020"), 3.0)
			draw_line(Vector2(p_rect.end.x - 6, p_rect.position.y + 6), Vector2(p_rect.position.x + 6, p_rect.end.y - 6), Color("#B02020"), 3.0)

	# 7. Waypoints (Spawn, Torii Checkpoints, Shrine Goal)
	_draw_waypoint(controller.map_data.spawn_cell, "入", Color("#2A547D"), font, "")
	var cp_labels: Array[String] = ["一", "二", "三", "四", "五"]
	for i in range(controller.map_data.checkpoints.size()):
		var lbl: String = cp_labels[i] if i < cp_labels.size() else str(i + 1)
		_draw_waypoint(controller.map_data.checkpoints[i], lbl, Color("#C43B2B"), font, "torii")
	_draw_waypoint(controller.map_data.goal_cell, "社", Color("#B58900"), font, "shrine")

	# 8. Shikigami Towers & Candidates
	for t in controller.towers:
		_draw_tower(t, font)

	# 9. Cell bursts (place ripples / merge / Great Yokai synthesis seal)
	for b in cell_bursts:
		_draw_cell_burst(b, font)

	# 10. Enemies
	for e in controller.enemies:
		if not e.alive:
			continue
		_draw_enemy(e)

	# 11. Rich Sumi-e Combat VFX
	for fx in vfx_effects:
		_draw_combat_vfx(fx)

	# 12. Floating damage numbers
	for p in damage_popups:
		var pos := _grid_to_center(p["pos"])
		var alpha := clampf(float(p["ttl"]) / maxf(0.01, float(p["max_ttl"])), 0.0, 1.0)
		var col: Color = p["color"]
		col.a = alpha
		draw_string(font, pos + Vector2(-18.0, 0.0), str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 12, col)

	# 13. Grand Sumi-e Banner (Boss Incoming / Great Yokai Synthesis / Merge Stamp)
	if _banner_ttl > 0.0 and not _banner_text.is_empty():
		_draw_center_banner(font)

func _get_ui_font() -> Font:
	var cf := ArtRegistry.get_custom_font() if ArtRegistry != null else null
	return cf if cf != null else ThemeDB.fallback_font

func _draw_natural_obstacle(rect: Rect2) -> void:
	var boulder_tex := ArtRegistry.get_tile_sprite("boulder") if ArtRegistry != null else null
	if boulder_tex != null:
		draw_texture_rect(boulder_tex, rect.grow(-1.0), false)
		return
	var center := rect.get_center()
	var r := _cell_size * 0.42
	# Soft sumi-ink mountain boulder silhouette
	var pts := PackedVector2Array([
		center + Vector2(-r, r * 0.65),
		center + Vector2(-r * 0.72, -r * 0.42),
		center + Vector2(-r * 0.12, -r * 0.85),
		center + Vector2(r * 0.52, -r * 0.52),
		center + Vector2(r * 0.92, r * 0.48),
		center + Vector2(r * 0.35, r * 0.82),
	])
	draw_colored_polygon(pts, Color("#7A7469"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#4E4941"), 1.6, true)

func _draw_stone_lantern(rect: Rect2) -> void:
	var lantern_tex := ArtRegistry.get_tile_sprite("stone_lantern") if ArtRegistry != null else null
	if lantern_tex != null:
		draw_texture_rect(lantern_tex, rect.grow(-1.0), false)
	else:
		var center := rect.get_center()
		var w := _cell_size * 0.32
		draw_rect(rect.grow(-4.0), Color("#423F3B"), true)
		draw_rect(rect.grow(-7.5), Color("#635E56"), false, 1.4)
		draw_circle(center, w * 0.38, Color(0.95, 0.84, 0.58, 0.65))
	if remove_lantern_mode and controller.phase != Enums.RunPhase.COMBAT:
		draw_rect(rect.grow(-2.0), Color("#C43B2B"), false, 2.6)

func _draw_selected_tower_range(t: TowerInstance, font: Font) -> void:
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	if s_data == null:
		return
	var center := _grid_to_center(Vector2(t.cell))
	var radius_px: float = s_data.attack_range * _cell_size
	var ink_col: Color = s_data.ink_color
	draw_circle(center, radius_px, Color(ink_col.r, ink_col.g, ink_col.b, 0.10))
	# Dashed perimeter arc
	var segments: int = 36
	for i in range(segments):
		if i % 2 == 1:
			continue
		var a0: float = float(i) / float(segments) * TAU
		var a1: float = float(i + 1) / float(segments) * TAU
		draw_arc(center, radius_px, a0, a1, 4, Color(ink_col.r, ink_col.g, ink_col.b, 0.72), 2.0)
	draw_string(
		font,
		center + Vector2(-28.0, -radius_px - 6.0),
		"射程 %.1f" % s_data.attack_range,
		HORIZONTAL_ALIGNMENT_CENTER,
		56.0,
		11,
		ink_col.darkened(0.2)
	)

func _draw_grid_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var screen_pts := PackedVector2Array()
	for p in pts:
		screen_pts.append(_grid_to_center(p))
	draw_polyline(screen_pts, color, width, true)

func _draw_dashed_grid_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	for i in range(pts.size() - 1):
		var a := _grid_to_center(pts[i])
		var b := _grid_to_center(pts[i + 1])
		var dist := a.distance_to(b)
		var dir := (b - a).normalized()
		var dash_len: float = 10.0
		var gap_len: float = 7.0
		var d: float = 0.0
		while d < dist:
			var p1 := a + dir * d
			var p2 := a + dir * minf(dist, d + dash_len)
			draw_line(p1, p2, color, width)
			d += dash_len + gap_len

func _draw_waypoint(cell: Vector2i, label: String, color: Color, font: Font, tile_id: String = "") -> void:
	var center := _grid_to_center(Vector2(cell))
	var tile_tex := ArtRegistry.get_tile_sprite(tile_id) if (not tile_id.is_empty() and ArtRegistry != null) else null
	if tile_tex != null:
		var sp_sz := _cell_size * 1.02
		draw_texture_rect(tile_tex, Rect2(center - Vector2(sp_sz * 0.5, sp_sz * 0.5), Vector2(sp_sz, sp_sz)), false)
		# Crisp small order badge in bottom-right corner so checkpoint sequence stays clear
		var badge_pos := center + Vector2(_cell_size * 0.30, _cell_size * 0.28)
		draw_circle(badge_pos, 9.0, Color("#FAF6EE"))
		draw_arc(badge_pos, 9.0, 0.0, TAU, 16, color, 1.6)
		draw_string(font, badge_pos + Vector2(-7.0, 4.0), label, HORIZONTAL_ALIGNMENT_CENTER, 14.0, 11, color)
		return
	var r := _cell_size * 0.36
	draw_circle(center, r, Color(color.r, color.g, color.b, 0.16))
	draw_arc(center, r, 0.0, TAU, 24, color, 2.2)
	draw_string(font, center + Vector2(-9.0, 5.0), label, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 14, color)

func _draw_center_banner(font: Font) -> void:
	var progress: float = 1.0 - (_banner_ttl / maxf(0.01, _banner_max_ttl))
	var alpha: float = 1.0
	if progress < 0.12:
		alpha = progress / 0.12
	elif progress > 0.78:
		alpha = (1.0 - progress) / 0.22
	alpha = clampf(alpha, 0.0, 1.0)
	var pop_scale: float = 1.0 + (1.0 - minf(1.0, progress / 0.14)) * 0.16
	var w: float = minf(size.x - 48.0, 420.0) * pop_scale
	var h: float = 68.0 * pop_scale
	var rect := Rect2((size.x - w) * 0.5, 58.0, w, h)

	draw_rect(rect, Color(0.969, 0.945, 0.898, 0.94 * alpha), true)
	draw_rect(rect, Color(0.22, 0.19, 0.16, 0.92 * alpha), false, 3.0)
	var inner_col := _banner_color
	inner_col.a = 0.92 * alpha
	draw_rect(rect.grow(-5.0), inner_col, false, 1.8)
	draw_string(font, Vector2(rect.position.x, rect.position.y + 30.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 22, inner_col)
	if not _banner_sub.is_empty():
		draw_string(font, Vector2(rect.position.x, rect.position.y + 54.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, Color(0.26, 0.23, 0.20, 0.90 * alpha))

func _draw_tower(t: TowerInstance, font: Font) -> void:
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	var center := _grid_to_center(Vector2(t.cell))
	var ink_col: Color = s_data.ink_color if s_data != null else Color("#3A3A3A")
	var tier_col: Color = Enums.tier_color(t.tier)
	var is_special: bool = s_data != null and s_data.is_special
	var r: float = _cell_size * (0.41 if is_special else 0.35)

	# Recipe highlight pulse (from Codex or Sidebar selection)
	if highlighted_recipe_tower_ids.has(t.instance_id):
		var pulse := 0.5 + 0.5 * sin(_anim_time * 6.5)
		draw_circle(center, r + 6.0 + pulse * 3.0, Color(0.86, 0.65, 0.12, 0.25 + pulse * 0.2))
		draw_arc(center, r + 5.0 + pulse * 2.5, 0.0, TAU, 24, Color("#D4A017"), 2.8)

	# Selected tower highlight
	if t.instance_id == selected_tower_id:
		draw_arc(center, r + 4.5, 0.0, TAU, 28, Color("#C43B2B"), 2.6)

	# Unfinalized candidates placed this round render semi-transparent to distinguish from permanent towers
	var cand_alpha: float = 0.62 if t.is_candidate else 1.0
	var disk_alpha: float = 0.68 if t.is_candidate else 1.0
	var ring_alpha: float = 0.78 if t.is_candidate else 1.0

	# Soft sumi-e ink halo + parchment disk
	draw_circle(center, r + 2.0, Color(ink_col.r, ink_col.g, ink_col.b, 0.22 * cand_alpha))
	draw_circle(center, r, Color(0.980, 0.965, 0.933, disk_alpha))

	# Custom PNG sprite if available via ArtRegistry, else upgraded procedural Sumi-e emblem
	# Apply elastic squash-and-stretch attack recoil bounce when firing!
	var scale_x: float = 1.0
	var scale_y: float = 1.0
	if _tower_attack_pulses.has(t.instance_id):
		var p_norm: float = clampf(float(_tower_attack_pulses[t.instance_id]) / 0.22, 0.0, 1.0)
		var wave := sin(p_norm * PI)
		scale_x = 1.0 + wave * 0.18
		scale_y = 1.0 - wave * 0.08 + (wave * wave) * 0.22

	var sprite := ArtRegistry.get_shikigami_sprite(t.shikigami_id) if ArtRegistry != null else null
	if sprite != null:
		var sp_w := r * 1.90 * scale_x
		var sp_h := r * 1.90 * scale_y
		draw_texture_rect(sprite, Rect2(center - Vector2(sp_w * 0.5, sp_h * 0.5), Vector2(sp_w, sp_h)), false, Color(1.0, 1.0, 1.0, cand_alpha))
	else:
		var draw_ink := Color(ink_col.r, ink_col.g, ink_col.b, cand_alpha)
		_draw_shikigami_motif(t.shikigami_id, center, r * scale_x, draw_ink)
		var kanji: String = s_data.kanji_seal if s_data != null else "?"
		draw_string(font, center + Vector2(-9.0, 6.0), kanji, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 16, draw_ink)

	# Tier border & inner divine ring
	var draw_tier := Color(tier_col.r, tier_col.g, tier_col.b, ring_alpha)
	draw_arc(center, r, 0.0, TAU, 24, draw_tier, 3.0 if t.tier >= Enums.Tier.VERMILION else 2.0)
	if t.tier >= Enums.Tier.GOLD:
		draw_arc(center, r - 4.0, 0.0, TAU, 24, draw_tier, 1.5)
	if is_special:
		# Four cardinal gold diamond accents for Great Yokai / Deities
		for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
			var pt := center + Vector2(cos(angle), sin(angle)) * (r + 1.5)
			draw_circle(pt, 2.5, Color(0.776, 0.576, 0.169, cand_alpha))

	# Infuse level badge (+N) in gold pill at top-right of tower
	if t.infuse_level > 0:
		var badge_pos := center + Vector2(r * 0.72, -r * 0.72)
		var badge_r: float = maxf(9.0, _cell_size * 0.18)
		draw_circle(badge_pos, badge_r, Color("#C6932B"))
		draw_arc(badge_pos, badge_r, 0.0, TAU, 16, Color("#FAF6EE"), 1.5)
		draw_string(
			font,
			badge_pos + Vector2(-badge_r, 4.0),
			"+%d" % t.infuse_level,
			HORIZONTAL_ALIGNMENT_CENTER,
			badge_r * 2.0,
			11,
			Color("#FAF6EE")
		)

	if t.is_candidate:
		var rect := Rect2(_board_origin + Vector2(t.cell) * _cell_size, Vector2(_cell_size, _cell_size))
		draw_rect(rect.grow(-2.0), Color("#D4A017"), false, 2.4)

func _draw_shikigami_motif(sid: String, center: Vector2, r: float, col: Color) -> void:
	var soft := Color(col.r, col.g, col.b, 0.18)
	match sid:
		"kitsune", "kyubi":
			# Subtle twin fox-ear ink brush strokes at top
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.55, -r * 0.35),
				center + Vector2(-r * 0.42, -r * 0.92),
				center + Vector2(-r * 0.10, -r * 0.58),
			]), soft)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.55, -r * 0.35),
				center + Vector2(r * 0.42, -r * 0.92),
				center + Vector2(r * 0.10, -r * 0.58),
			]), soft)
		"yukionna", "yuki_hime":
			# 6-spoke frost crystal watermark
			for k in range(3):
				var a := float(k) * PI / 3.0
				var v := Vector2(cos(a), sin(a)) * (r * 0.72)
				draw_line(center - v, center + v, soft, 1.5)
		"raiju", "raijin":
			# Ring of tomoe thunder dots
			for k in range(6):
				var a := float(k) * TAU / 6.0
				draw_circle(center + Vector2(cos(a), sin(a)) * (r * 0.68), 2.2, soft)
		"karasu", "daitengu":
			# Feather wing arcs
			draw_arc(center, r * 0.72, -PI * 0.85, -PI * 0.15, 10, soft, 2.5)
			draw_arc(center, r * 0.72, PI * 0.15, PI * 0.85, 10, soft, 2.5)
		"amaterasu_avatar":
			# Radiant sun rays
			for k in range(8):
				var a := float(k) * TAU / 8.0
				draw_line(center + Vector2(cos(a), sin(a)) * (r * 0.55), center + Vector2(cos(a), sin(a)) * (r * 0.92), soft, 2.0)

func _draw_enemy(e: EnemyInstance) -> void:
	var pos := _grid_to_center(e.position)
	var r: float = _cell_size * (0.42 if e.is_boss else (0.30 if e.is_flying else 0.30))
	var sprite := ArtRegistry.get_enemy_sprite_for(e.enemy_type_id, e.is_boss, e.is_flying) if ArtRegistry != null else null

	if sprite != null:
		var sp_sz := r * 2.35
		draw_texture_rect(sprite, Rect2(pos - Vector2(sp_sz * 0.5, sp_sz * 0.5), Vector2(sp_sz, sp_sz)), false)
	else:
		var body_color: Color = Color("#2C2A2E") if not e.is_flying else Color("#2A547D")
		if e.is_boss:
			body_color = Color("#4A1E2E")
		if e.is_flying:
			# Origami paper-crane diamond wings
			var wing := PackedVector2Array([
				pos + Vector2(0.0, -r),
				pos + Vector2(r * 1.25, 0.0),
				pos + Vector2(0.0, r * 0.8),
				pos + Vector2(-r * 1.25, 0.0),
			])
			draw_colored_polygon(wing, body_color)
			draw_polyline(wing + PackedVector2Array([wing[0]]), Color("#DCE8F2"), 1.2, true)
		else:
			draw_circle(pos, r, body_color)
			if e.is_boss:
				draw_arc(pos, r + 2.0, 0.0, TAU, 20, Color("#C43B2B"), 2.2)

	# Status auras
	if e.slow_timer > 0.0:
		draw_arc(pos, r + 2.5, 0.0, TAU, 16, Color("#4AA3DF"), 2.0)
	if e.burn_timer > 0.0:
		draw_arc(pos, r + 4.5, 0.0, TAU, 16, Color("#E66100"), 1.8)
	if e.shred_timer > 0.0:
		draw_arc(pos, r + 6.5, 0.0, PI, 10, Color("#4F772D"), 1.8)

	# HP bar
	var bar_w := _cell_size * (0.90 if e.is_boss else 0.72)
	var bar_pos := pos + Vector2(-bar_w * 0.5, -r - 8.0)
	var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 4.0)), Color("#2A2A2A"), true)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, 4.0)), Color("#C43B2B"), true)

func _draw_combat_vfx(fx: Dictionary) -> void:
	var p1 := _grid_to_center(fx["from"])
	var p2 := _grid_to_center(fx["to"])
	var t := clampf(float(fx["ttl"]) / maxf(0.01, float(fx["max_ttl"])), 0.0, 1.0)
	var col: Color = fx["color"]
	col.a = t * 0.9
	var kind: String = str(fx["kind"])

	match kind:
		"chain", "anti_air_chain":
			# Jagged gold-ink lightning bolt
			var pts := PackedVector2Array([p1])
			var segs: int = 5
			var dir := p2 - p1
			var perp := Vector2(-dir.y, dir.x).normalized()
			for i in range(1, segs):
				var frac := float(i) / float(segs)
				var offset := sin(float(i) * 4.3 + t * 20.0) * 7.0
				pts.append(p1 + dir * frac + perp * offset)
			pts.append(p2)
			draw_polyline(pts, col, 2.8, true)
			draw_circle(p2, 5.0 * t, col)
		"burn", "burn_slow":
			# Foxfire trail + expanding ember ring
			draw_line(p1, p2, col, 2.4)
			var orb_pos := p1.lerp(p2, 1.0 - t * 0.4)
			draw_circle(orb_pos, 4.5 * t, Color(0.95, 0.42, 0.16, t))
			draw_arc(p2, (1.0 - t) * 18.0 + 4.0, 0.0, TAU, 16, Color(0.92, 0.35, 0.15, t), 2.0)
		"slow", "rapid_slow", "frost_shred":
			# Frost-ink expanding ripple & snow cross
			draw_line(p1, p2, col, 2.0)
			var rad := (1.0 - t) * 20.0 + 5.0
			draw_arc(p2, rad, 0.0, TAU, 18, Color(0.32, 0.62, 0.85, t * 0.9), 2.2)
			for k in range(3):
				var a := float(k) * PI / 3.0
				var v := Vector2(cos(a), sin(a)) * (8.0 * t)
				draw_line(p2 - v, p2 + v, Color(0.6, 0.85, 1.0, t), 1.5)
		"shred":
			# Twin armor-shatter slash
			draw_line(p1, p2, col, 2.2)
			var s_len := 10.0
			draw_line(p2 + Vector2(-s_len, -s_len), p2 + Vector2(s_len, s_len), Color(0.31, 0.55, 0.22, t), 2.6)
			draw_line(p2 + Vector2(s_len, -s_len), p2 + Vector2(-s_len, s_len), Color(0.31, 0.55, 0.22, t), 2.0)
		"double_strike":
			# Twin parallel ink claw trails
			var dir := (p2 - p1).normalized()
			var perp := Vector2(-dir.y, dir.x) * 3.5
			draw_line(p1 + perp, p2 + perp, col, 2.2)
			draw_line(p1 - perp, p2 - perp, col, 2.2)
		_:
			draw_line(p1, p2, col, 2.4)

func _draw_cell_burst(b: Dictionary, font: Font) -> void:
	var center := _grid_to_center(Vector2(b["cell"]))
	var progress := 1.0 - clampf(float(b["ttl"]) / maxf(0.01, float(b["max_ttl"])), 0.0, 1.0)
	var alpha := 1.0 - progress
	var col: Color = b["color"]
	col.a = alpha * 0.9
	var kind: String = str(b["kind"])

	if kind == "synthesize":
		# Grand golden octagonal seal + expanding ink ring
		var r1 := _cell_size * (0.45 + progress * 1.15)
		var r2 := _cell_size * (0.30 + progress * 0.70)
		draw_arc(center, r1, 0.0, TAU, 8, Color(0.84, 0.62, 0.16, alpha), 3.4)
		draw_arc(center, r2, progress * PI, progress * PI + TAU, 8, col, 2.4)
		var lbl := str(b["label"])
		if not lbl.is_empty():
			draw_string(font, center + Vector2(-48.0, -r2 - 6.0), "★ " + lbl, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 14, Color(0.77, 0.23, 0.17, alpha))
	elif kind == "merge":
		var r := _cell_size * (0.35 + progress * 0.85)
		draw_arc(center, r, 0.0, TAU, 24, col, 3.0)
		draw_circle(center, r * 0.5, Color(col.r, col.g, col.b, alpha * 0.22))
	else:
		# Subtle placement / remove ink ripple
		var r := _cell_size * (0.28 + progress * 0.52)
		draw_arc(center, r, 0.0, TAU, 20, col, 2.0)
