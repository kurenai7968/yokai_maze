class_name BoardCamera
extends RefCounted

# Board zoom, pan, HUD margins, layout, and pointer/pinch gesture state.

var zoom_level: float = 1.0
var pan_offset: Vector2 = Vector2.ZERO
var _hud_margin_left: float = 16.0
var _hud_margin_top: float = 64.0
var _hud_margin_right: float = 16.0
var _hud_margin_bottom: float = 92.0
var _cell_size: float = 44.0
var _board_origin: Vector2 = Vector2.ZERO

var _is_pointer_down: bool = false
var _is_dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_drag_pos: Vector2 = Vector2.ZERO
var _active_touches: Dictionary = {}  # touch_index -> Vector2
var _last_pinch_dist: float = 0.0

var _viewport_size: Vector2 = Vector2.ZERO
var _map_data: MapData = null
var _last_shake_offset: Vector2 = Vector2.ZERO

func set_zoom(new_zoom: float) -> void:
	zoom_level = clampf(new_zoom, UiConfig.MIN_ZOOM, UiConfig.MAX_ZOOM)
	if zoom_level <= 1.001:
		zoom_level = 1.0
		pan_offset = Vector2.ZERO
	else:
		clamp_pan(_viewport_size, _map_data)

func zoom_in() -> void:
	set_zoom(zoom_level + 0.25)

func zoom_out() -> void:
	set_zoom(zoom_level - 0.25)

func reset_view() -> void:
	zoom_level = 1.0
	pan_offset = Vector2.ZERO

func set_hud_margins(left_m: float, top_m: float, right_m: float, bottom_m: float) -> void:
	_hud_margin_left = left_m
	_hud_margin_top = top_m
	_hud_margin_right = right_m
	_hud_margin_bottom = bottom_m

func bind_layout_context(viewport_size: Vector2, map_data: MapData) -> void:
	_viewport_size = viewport_size
	_map_data = map_data

func clamp_pan(viewport_size: Vector2, map_data: MapData) -> void:
	bind_layout_context(viewport_size, map_data)
	if map_data == null:
		return
	var g := map_data.grid_size
	var avail_w: float = maxf(64.0, viewport_size.x - _hud_margin_left - _hud_margin_right)
	var avail_h: float = maxf(64.0, viewport_size.y - _hud_margin_top - _hud_margin_bottom)
	var base_cs := floorf(minf(avail_w / float(g.x), avail_h / float(g.y)))
	var scaled_w := base_cs * zoom_level * float(g.x)
	var scaled_h := base_cs * zoom_level * float(g.y)
	var max_x := maxf(0.0, (scaled_w - avail_w) * 0.5 + 36.0)
	var max_y := maxf(0.0, (scaled_h - avail_h) * 0.5 + 36.0)
	pan_offset.x = clampf(pan_offset.x, -max_x, max_x)
	pan_offset.y = clampf(pan_offset.y, -max_y, max_y)

func compute_layout(viewport_size: Vector2, map_data: MapData, shake_offset: Vector2) -> void:
	bind_layout_context(viewport_size, map_data)
	_last_shake_offset = shake_offset
	if map_data == null:
		return
	var g := map_data.grid_size
	var avail_w: float = maxf(64.0, viewport_size.x - _hud_margin_left - _hud_margin_right)
	var avail_h: float = maxf(64.0, viewport_size.y - _hud_margin_top - _hud_margin_bottom)
	var base_cs := floorf(minf(avail_w / float(g.x), avail_h / float(g.y)))
	_cell_size = base_cs * zoom_level
	var total_w := _cell_size * float(g.x)
	var total_h := _cell_size * float(g.y)
	clamp_pan(viewport_size, map_data)
	var center_x := _hud_margin_left + (avail_w - total_w) * 0.5
	var center_y := _hud_margin_top + (avail_h - total_h) * 0.5
	_board_origin = Vector2(center_x, center_y) + pan_offset + shake_offset

func screen_to_cell(local_pos: Vector2, map_data: MapData) -> Vector2i:
	bind_layout_context(_viewport_size, map_data)
	var rel := (local_pos - _board_origin) / _cell_size
	return Vector2i(int(floorf(rel.x)), int(floorf(rel.y)))

func cell_to_local_center(cell: Vector2) -> Vector2:
	return _board_origin + (cell + Vector2(0.5, 0.5)) * _cell_size

func get_cell_global_rect(control_global_pos: Vector2, viewport_size: Vector2, map_data: MapData, cell: Vector2i) -> Rect2:
	compute_layout(viewport_size, map_data, _last_shake_offset)
	var local_pos := _board_origin + Vector2(float(cell.x), float(cell.y)) * _cell_size
	return Rect2(control_global_pos + local_pos, Vector2(_cell_size, _cell_size))

func active_touch_count() -> int:
	return _active_touches.size()

func is_dragging() -> bool:
	return _is_dragging

func begin_pointer(pos: Vector2) -> void:
	_is_pointer_down = true
	_is_dragging = false
	_press_pos = pos
	_last_drag_pos = pos

func end_pointer() -> bool:
	var was_drag := _is_dragging
	_is_pointer_down = false
	_is_dragging = false
	return not was_drag and _active_touches.size() < 2

func update_pointer_drag(pos: Vector2, viewport_size: Vector2, map_data: MapData) -> bool:
	if not _is_pointer_down or zoom_level <= 1.001 or _active_touches.size() >= 2:
		return false
	var delta_move: Vector2 = pos - _last_drag_pos
	if not _is_dragging and pos.distance_to(_press_pos) >= UiConfig.DRAG_THRESHOLD_PX:
		_is_dragging = true
	if _is_dragging:
		pan_offset += delta_move
		clamp_pan(viewport_size, map_data)
		_last_drag_pos = pos
		return true
	return false

func begin_touch(index: int, pos: Vector2) -> void:
	_active_touches[index] = pos
	if _active_touches.size() == 2:
		var pts := _active_touches.values()
		_last_pinch_dist = Vector2(pts[0]).distance_to(Vector2(pts[1]))
		_is_dragging = true

func end_touch(index: int) -> void:
	_active_touches.erase(index)
	if _active_touches.size() < 2:
		_last_pinch_dist = 0.0

func update_touch_drag(index: int, pos: Vector2) -> float:
	_active_touches[index] = pos
	if _active_touches.size() != 2:
		return 0.0
	var pts := _active_touches.values()
	var cur_dist := Vector2(pts[0]).distance_to(Vector2(pts[1]))
	var zoom_factor: float = 0.0
	if _last_pinch_dist > 10.0:
		zoom_factor = cur_dist / _last_pinch_dist
	_last_pinch_dist = cur_dist
	return zoom_factor
