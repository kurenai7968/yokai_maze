class_name MapPreview
extends Control

var map_data: MapData
var _cached_path: PackedVector2Array = PackedVector2Array()

func set_map_data(p_map: MapData) -> void:
	map_data = p_map
	if map_data != null:
		var pf := GridPathfinder.new()
		pf.setup(map_data)
		_cached_path = pf.compute_full_path()
	else:
		_cached_path = PackedVector2Array()
	queue_redraw()

func _draw() -> void:
	if map_data == null:
		return
	var g := map_data.grid_size
	var pad := 6.0
	var cs := minf((size.x - pad * 2.0) / float(g.x), (size.y - pad * 2.0) / float(g.y))
	var total := Vector2(g.x, g.y) * cs
	var origin := (size - total) * 0.5

	var rect := Rect2(origin, total)
	draw_rect(rect, Color("#F6F0E4"), true)
	draw_rect(rect, Color("#4A443C"), false, 1.5)

	# Obstacles
	for obs in map_data.natural_obstacles:
		var orect := Rect2(origin + Vector2(obs) * cs, Vector2(cs, cs)).grow(-1.0)
		draw_rect(orect, Color("#7A7469"), true)

	# Baseline path
	if _cached_path.size() >= 2:
		var pts := PackedVector2Array()
		for p in _cached_path:
			pts.append(origin + (p + Vector2(0.5, 0.5)) * cs)
		draw_polyline(pts, Color(0.25, 0.22, 0.19, 0.48), 1.6, true)

	# Waypoints
	var dot_r := maxf(2.5, cs * 0.36)
	draw_circle(origin + (Vector2(map_data.spawn_cell) + Vector2(0.5, 0.5)) * cs, dot_r, Color("#2A547D"))
	for cp in map_data.checkpoints:
		draw_circle(origin + (Vector2(cp) + Vector2(0.5, 0.5)) * cs, dot_r, Color("#C43B2B"))
	draw_circle(origin + (Vector2(map_data.goal_cell) + Vector2(0.5, 0.5)) * cs, dot_r, Color("#C6932B"))
