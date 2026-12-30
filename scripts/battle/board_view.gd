class_name BoardView
extends Control

signal pending_cell_changed(cell: Vector2i, preview_info: Dictionary)
signal candidate_clicked(instance_id: int)

var controller: RunController
var remove_lantern_mode: bool = false
var pending_cell: Vector2i = Vector2i(-1, -1)
var pending_preview: Dictionary = {}

# Active attack VFX beams: [{"from": Vector2, "to": Vector2, "color": Color, "ttl": float}]
var vfx_beams: Array[Dictionary] = []

var _cell_size: float = 44.0
var _board_origin: Vector2 = Vector2.ZERO

func bind_controller(p_controller: RunController) -> void:
	controller = p_controller
	controller.state_changed.connect(_on_state_changed)
	controller.attack_vfx.connect(_on_attack_vfx)
	clear_pending()
	queue_redraw()

func clear_pending() -> void:
	pending_cell = Vector2i(-1, -1)
	pending_preview = {}
	emit_signal("pending_cell_changed", pending_cell, pending_preview)
	queue_redraw()

func confirm_pending_placement() -> bool:
	if controller == null or pending_cell.x < 0:
		return false
	if not bool(pending_preview.get("valid", false)):
		return false
	var placed := controller.place_candidate(pending_cell)
	clear_pending()
	return placed != null

func _on_state_changed() -> void:
	if controller != null and controller.phase != Enums.RunPhase.BUILD:
		if pending_cell.x >= 0:
			clear_pending()
	if controller != null and controller.phase == Enums.RunPhase.COMBAT:
		remove_lantern_mode = false
	queue_redraw()

func _on_attack_vfx(from_cell: Vector2, to_pos: Vector2, color: Color) -> void:
	vfx_beams.append({
		"from": from_cell,
		"to": to_pos,
		"color": color,
		"ttl": 0.16,
	})

func _process(delta: float) -> void:
	if controller == null:
		return
	var needs_redraw: bool = false
	if controller.phase == Enums.RunPhase.COMBAT:
		controller.step_combat(delta)
		needs_redraw = true

	if not vfx_beams.is_empty():
		var alive_beams: Array[Dictionary] = []
		for b in vfx_beams:
			b["ttl"] = float(b["ttl"]) - delta
			if float(b["ttl"]) > 0.0:
				alive_beams.append(b)
		vfx_beams = alive_beams
		needs_redraw = true

	if needs_redraw:
		queue_redraw()

func _compute_layout() -> void:
	if controller == null or controller.map_data == null:
		return
	var g := controller.map_data.grid_size
	var pad := 16.0
	var avail_w: float = maxf(64.0, size.x - pad * 2.0)
	var avail_h: float = maxf(64.0, size.y - pad * 2.0)
	_cell_size = floorf(minf(avail_w / float(g.x), avail_h / float(g.y)))
	var total_w := _cell_size * float(g.x)
	var total_h := _cell_size * float(g.y)
	_board_origin = Vector2((size.x - total_w) * 0.5, (size.y - total_h) * 0.5)

func _grid_to_center(cell_pos: Vector2) -> Vector2:
	return _board_origin + (cell_pos + Vector2(0.5, 0.5)) * _cell_size

func _screen_to_cell(local_pos: Vector2) -> Vector2i:
	var rel := (local_pos - _board_origin) / _cell_size
	return Vector2i(int(floorf(rel.x)), int(floorf(rel.y)))

func _gui_input(event: InputEvent) -> void:
	if controller == null or controller.map_data == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_compute_layout()
		var cell := _screen_to_cell(event.position)
		if not controller.map_data.is_in_bounds(cell):
			return
		_handle_cell_tap(cell)

func _handle_cell_tap(cell: Vector2i) -> void:
	# Lantern removal mode (blocked automatically during COMBAT)
	if remove_lantern_mode:
		if controller.remove_stone_lantern(cell):
			remove_lantern_mode = false
		return

	if controller.phase == Enums.RunPhase.BUILD:
		# Two-step placement: 1st tap previews path & step delta; 2nd tap on same valid cell confirms
		if cell == pending_cell and bool(pending_preview.get("valid", false)):
			confirm_pending_placement()
		else:
			pending_cell = cell
			pending_preview = controller.preview_place_candidate(cell)
			emit_signal("pending_cell_changed", pending_cell, pending_preview)
			queue_redraw()
	elif controller.phase == Enums.RunPhase.PICK:
		var t := controller.get_tower_at(cell)
		if t != null and t.is_candidate:
			emit_signal("candidate_clicked", t.instance_id)

func _draw() -> void:
	if controller == null or controller.map_data == null:
		return
	_compute_layout()
	var g := controller.map_data.grid_size
	var font := ThemeDB.fallback_font

	# 1. Warm washi paper backdrop
	var board_rect := Rect2(_board_origin, Vector2(g.x, g.y) * _cell_size)
	draw_rect(board_rect.grow(8.0), Color("#E8DEC8"), true)
	draw_rect(board_rect, Color("#F6F0E4"), true)
	draw_rect(board_rect, Color("#4A443C"), false, 2.5)

	# 2. Grid cells & ink lines
	for x in range(g.x):
		for y in range(g.y):
			var c := Vector2i(x, y)
			var rect := Rect2(_board_origin + Vector2(x, y) * _cell_size, Vector2(_cell_size, _cell_size))
			var ct := controller.pathfinder.get_cell_type(c)
			if ct == Enums.CellType.BLOCKED_FIXED:
				# Natural sumi-ink stone formation
				draw_rect(rect.grow(-2.0), Color("#7D776D"), true)
				draw_rect(rect.grow(-5.0), Color("#5B564E"), false, 1.5)
			elif ct == Enums.CellType.STONE_LANTERN:
				# Sealing Stone Lantern (封印石燈)
				draw_rect(rect.grow(-3.0), Color("#3F3D39"), true)
				draw_rect(rect.grow(-8.0), Color("#B8AF9E"), false, 1.5)
				if remove_lantern_mode and controller.phase != Enums.RunPhase.COMBAT:
					draw_rect(rect.grow(-2.0), Color("#C43B2B"), false, 2.5)
			draw_rect(rect, Color(0.25, 0.22, 0.19, 0.16), false, 1.0)

	# 3. Current ground maze path (ink wash dashed line)
	var cur_path := controller.pathfinder.compute_full_path()
	_draw_grid_polyline(cur_path, Color(0.22, 0.20, 0.18, 0.45), 2.5)

	# 4. Upcoming Air Wave preview line during BUILD / PICK
	var upcoming := controller.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK):
		var fly_path := controller.pathfinder.compute_flying_path()
		_draw_grid_polyline(fly_path, Color(0.22, 0.47, 0.65, 0.72), 3.0)

	# 5. Two-step placement preview path & badge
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

	# 6. Waypoints (Spawn, Torii Checkpoints, Shrine Goal)
	_draw_waypoint(controller.map_data.spawn_cell, "入", Color("#3B5998"), font)
	var cp_labels: Array[String] = ["一", "二", "三", "四", "五"]
	for i in range(controller.map_data.checkpoints.size()):
		var lbl: String = cp_labels[i] if i < cp_labels.size() else str(i + 1)
		_draw_waypoint(controller.map_data.checkpoints[i], lbl, Color("#C43B2B"), font)
	_draw_waypoint(controller.map_data.goal_cell, "社", Color("#B58900"), font)

	# 7. Shikigami Towers & Candidates
	for t in controller.towers:
		_draw_tower(t, font)

	# 8. Enemies
	for e in controller.enemies:
		if not e.alive:
			continue
		var pos := _grid_to_center(e.position)
		var r: float = _cell_size * (0.38 if e.is_boss else (0.24 if e.is_flying else 0.27))
		var body_color: Color = Color("#2C2A2E") if not e.is_flying else Color("#3E6B89")
		if e.is_boss:
			body_color = Color("#4A1E2E")
		draw_circle(pos, r, body_color)
		if e.slow_timer > 0.0:
			draw_arc(pos, r + 2.0, 0.0, TAU, 16, Color("#56B4E9"), 2.0)
		if e.burn_timer > 0.0:
			draw_arc(pos, r + 4.0, 0.0, TAU, 16, Color("#E66100"), 1.8)
		# HP bar
		var bar_w := _cell_size * 0.72
		var bar_pos := pos + Vector2(-bar_w * 0.5, -r - 7.0)
		var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, 4.0)), Color("#2A2A2A"), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, 4.0)), Color("#C43B2B"), true)

	# 9. Ink-stroke attack VFX
	for b in vfx_beams:
		var p1 := _grid_to_center(b["from"])
		var p2 := _grid_to_center(b["to"])
		var alpha := clampf(float(b["ttl"]) / 0.16, 0.0, 1.0)
		var col: Color = b["color"]
		col.a = alpha * 0.85
		draw_line(p1, p2, col, 2.6)

func _draw_grid_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var screen_pts := PackedVector2Array()
	for p in pts:
		screen_pts.append(_grid_to_center(p))
	draw_polyline(screen_pts, color, width, true)

func _draw_waypoint(cell: Vector2i, label: String, color: Color, font: Font) -> void:
	var center := _grid_to_center(Vector2(cell))
	var r := _cell_size * 0.36
	draw_circle(center, r, Color(color.r, color.g, color.b, 0.18))
	draw_arc(center, r, 0.0, TAU, 20, color, 2.2)
	draw_string(font, center + Vector2(-8.0, 5.0), label, HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, color)

func _draw_tower(t: TowerInstance, font: Font) -> void:
	var s_data: ShikigamiData = GameDatabase.shikigami_by_id.get(t.shikigami_id)
	var center := _grid_to_center(Vector2(t.cell))
	var ink_col: Color = s_data.ink_color if s_data != null else Color("#3A3A3A")
	var tier_col: Color = Enums.tier_color(t.tier)
	var r: float = _cell_size * (0.40 if (s_data != null and s_data.is_special) else 0.35)

	# Soft sumi-e ink halo
	draw_circle(center, r + 2.0, Color(ink_col.r, ink_col.g, ink_col.b, 0.22))
	draw_circle(center, r, Color("#FAF6EE"))
	draw_arc(center, r, 0.0, TAU, 24, tier_col, 3.0 if t.tier >= Enums.Tier.VERMILION else 2.0)

	if t.tier >= Enums.Tier.GOLD:
		draw_arc(center, r - 4.0, 0.0, TAU, 24, tier_col, 1.5)
	if t.is_candidate:
		# Highlight ring for current-round draft candidates
		var rect := Rect2(_board_origin + Vector2(t.cell) * _cell_size, Vector2(_cell_size, _cell_size))
		draw_rect(rect.grow(-2.0), Color("#D4A017"), false, 2.4)

	var kanji: String = s_data.kanji_seal if s_data != null else "?"
	draw_string(font, center + Vector2(-9.0, 6.0), kanji, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 16, ink_col)
