class_name BoardRenderer
extends RefCounted

# Stateless board drawing: washi grid, obstacles, paths, towers, and enemies.

var asset_repo: AssetRepository

func _init(p_asset_repo: AssetRepository = null) -> void:
	asset_repo = p_asset_repo

func _ensure_assets() -> void:
	if asset_repo != null:
		return
	if App != null:
		App.initialize_if_needed()
		asset_repo = App.asset_repo

func _display_font(fallback: Font) -> Font:
	_ensure_assets()
	if asset_repo != null:
		var disp := asset_repo.get_display_font()
		if disp != null:
			return disp
	return fallback

func draw_board(canvas: CanvasItem, scope: BattleScope, camera: BoardCamera, vfx: BoardVfx, view_state: Dictionary, font: Font, anim_time: float) -> void:
	if scope == null or scope.state.map_data == null:
		return
	_ensure_assets()
	var g := scope.state.map_data.grid_size
	var cell_size := camera._cell_size
	var board_origin := camera._board_origin

	var board_rect := Rect2(board_origin, Vector2(g.x, g.y) * cell_size)
	canvas.draw_rect(board_rect.grow(10.0), Color("#E3D7BF"), true)
	canvas.draw_rect(board_rect.grow(10.0), Color("#6B6053"), false, 1.5)
	var washi := asset_repo.get_washi_texture() if asset_repo != null else null
	if washi != null:
		canvas.draw_texture_rect(washi, board_rect, true)
	else:
		canvas.draw_rect(board_rect, Color("#F6F0E4"), true)
	canvas.draw_rect(board_rect, Color("#3E3831"), false, 2.6)

	var remove_lantern_mode: bool = bool(view_state.get("remove_lantern_mode", false))
	for x in range(g.x):
		for y in range(g.y):
			var c := Vector2i(x, y)
			var rect := Rect2(board_origin + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size))
			var ct := scope.pathfinder.get_cell_type(c)
			if ct == Enums.CellType.BLOCKED_FIXED:
				_draw_natural_obstacle(canvas, rect, cell_size)
			elif ct == Enums.CellType.STONE_LANTERN:
				_draw_stone_lantern(canvas, rect, cell_size, remove_lantern_mode, scope.state.phase)
			canvas.draw_rect(rect, Color(0.25, 0.22, 0.19, 0.15), false, 1.0)

	var cur_path := scope.pathfinder.compute_full_path()
	_draw_grid_polyline(canvas, camera, cur_path, Color(0.22, 0.20, 0.18, 0.42), 2.6)

	var upcoming := scope.combat.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (scope.state.phase == Enums.RunPhase.BUILD or scope.state.phase == Enums.RunPhase.PICK):
		var fly_path := scope.pathfinder.compute_flying_path()
		_draw_dashed_grid_polyline(canvas, camera, fly_path, Color(0.18, 0.44, 0.65, 0.80), 3.0)

	var selected_tower_id: int = int(view_state.get("selected_tower_id", -1))
	if selected_tower_id != -1:
		var sel := scope.state.get_tower_by_id(selected_tower_id)
		if sel != null:
			_draw_selected_tower_range(canvas, camera, sel, font)

	var pending_cell: Vector2i = view_state.get("pending_cell", Vector2i(-1, -1))
	var pending_preview: Dictionary = view_state.get("pending_preview", {})
	var tut_cell: Vector2i = view_state.get("tutorial_hint_cell", Vector2i(-1, -1))
	if scope.state.phase == Enums.RunPhase.BUILD and tut_cell.x >= 0 and tut_cell != pending_cell:
		var t_rect := Rect2(board_origin + Vector2(tut_cell) * cell_size, Vector2(cell_size, cell_size))
		var pulse := 0.5 + 0.5 * sin(anim_time * 5.2)
		canvas.draw_rect(t_rect.grow(-2.0), Color(0.85, 0.62, 0.16, 0.16 + 0.18 * pulse), true)
		canvas.draw_rect(t_rect.grow(-2.0 + 2.0 * pulse), Color(0.82, 0.56, 0.12, 0.85), false, 2.8)
		var c_pt := t_rect.get_center()
		var arm := cell_size * 0.18
		canvas.draw_line(c_pt + Vector2(-arm, 0), c_pt + Vector2(arm, 0), Color("#8E5D0A"), 2.2, true)
		canvas.draw_line(c_pt + Vector2(0, -arm), c_pt + Vector2(0, arm), Color("#8E5D0A"), 2.2, true)
	if scope.state.phase == Enums.RunPhase.BUILD and pending_cell.x >= 0:
		var p_rect := Rect2(board_origin + Vector2(pending_cell) * cell_size, Vector2(cell_size, cell_size))
		if bool(pending_preview.get("valid", false)):
			var new_path: PackedVector2Array = pending_preview["new_path"]
			_draw_grid_polyline(canvas, camera, new_path, Color("#C43B2B"), 3.2)
			canvas.draw_rect(p_rect.grow(-2.0), Color(0.77, 0.23, 0.17, 0.22), true)
			canvas.draw_rect(p_rect.grow(-2.0), Color("#C43B2B"), false, 2.8)
			var delta_steps: int = int(pending_preview.get("delta_steps", 0))
			var badge := "+%d" % delta_steps if delta_steps > 0 else ("%d" % delta_steps if delta_steps < 0 else "±0")
			canvas.draw_string(font, p_rect.position + Vector2(4, cell_size * 0.62), badge, HORIZONTAL_ALIGNMENT_CENTER, cell_size - 8.0, 14, Color("#8E1F15"))
		else:
			canvas.draw_rect(p_rect.grow(-2.0), Color(0.75, 0.15, 0.15, 0.30), true)
			canvas.draw_line(p_rect.position + Vector2(6, 6), p_rect.end - Vector2(6, 6), Color("#B02020"), 3.0)
			canvas.draw_line(Vector2(p_rect.end.x - 6, p_rect.position.y + 6), Vector2(p_rect.position.x + 6, p_rect.end.y - 6), Color("#B02020"), 3.0)

	var stamp_font := _display_font(font)
	_draw_waypoint(canvas, camera, scope.state.map_data.spawn_cell, "入", Color("#2A547D"), stamp_font, "")
	var cp_labels: Array[String] = ["一", "二", "三", "四", "五"]
	for i in range(scope.state.map_data.checkpoints.size()):
		var lbl: String = cp_labels[i] if i < cp_labels.size() else str(i + 1)
		_draw_waypoint(canvas, camera, scope.state.map_data.checkpoints[i], lbl, Color("#C43B2B"), stamp_font, "torii")
	_draw_waypoint(canvas, camera, scope.state.map_data.goal_cell, "社", Color("#B58900"), stamp_font, "shrine")

	var highlighted_recipe_tower_ids: Array = view_state.get("highlighted_recipe_tower_ids", [])
	for t in scope.state.towers:
		_draw_tower(canvas, camera, vfx, t, font, anim_time, selected_tower_id, highlighted_recipe_tower_ids)

	vfx.draw_cell_bursts(canvas, camera, font, anim_time)

	for e in scope.state.enemies:
		if not e.alive:
			continue
		_draw_enemy(canvas, camera, e)

	vfx.draw_combat_layer(canvas, camera, font, anim_time)

func _draw_natural_obstacle(canvas: CanvasItem, rect: Rect2, cell_size: float) -> void:
	var boulder_tex := asset_repo.get_tile_sprite("boulder") if asset_repo != null else null
	if boulder_tex != null:
		canvas.draw_texture_rect(boulder_tex, rect.grow(-1.0), false)
		return
	var center := rect.get_center()
	var r := cell_size * 0.42
	var pts := PackedVector2Array([
		center + Vector2(-r, r * 0.65),
		center + Vector2(-r * 0.72, -r * 0.42),
		center + Vector2(-r * 0.12, -r * 0.85),
		center + Vector2(r * 0.52, -r * 0.52),
		center + Vector2(r * 0.92, r * 0.48),
		center + Vector2(r * 0.35, r * 0.82),
	])
	canvas.draw_colored_polygon(pts, Color("#7A7469"))
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#4E4941"), 1.6, true)

func _draw_stone_lantern(canvas: CanvasItem, rect: Rect2, cell_size: float, remove_lantern_mode: bool, phase: int) -> void:
	var lantern_tex := asset_repo.get_tile_sprite("stone_lantern") if asset_repo != null else null
	if lantern_tex != null:
		canvas.draw_texture_rect(lantern_tex, rect.grow(-1.0), false)
	else:
		var center := rect.get_center()
		var w := cell_size * 0.32
		canvas.draw_rect(rect.grow(-4.0), Color("#423F3B"), true)
		canvas.draw_rect(rect.grow(-7.5), Color("#635E56"), false, 1.4)
		canvas.draw_circle(center, w * 0.38, Color(0.95, 0.84, 0.58, 0.65))
	if remove_lantern_mode and phase != Enums.RunPhase.COMBAT:
		canvas.draw_rect(rect.grow(-2.0), Color("#C43B2B"), false, 2.6)

func _draw_selected_tower_range(canvas: CanvasItem, camera: BoardCamera, t: TowerInstance, font: Font) -> void:
	var s_data: ShikigamiData = App.data_repo.get_shikigami(t.shikigami_id)
	if s_data == null:
		return
	var center := camera.cell_to_local_center(Vector2(t.cell))
	var radius_px: float = s_data.attack_range * camera._cell_size
	var ink_col: Color = s_data.ink_color
	canvas.draw_circle(center, radius_px, Color(ink_col.r, ink_col.g, ink_col.b, 0.10))
	var segments: int = 36
	for i in range(segments):
		if i % 2 == 1:
			continue
		var a0: float = float(i) / float(segments) * TAU
		var a1: float = float(i + 1) / float(segments) * TAU
		canvas.draw_arc(center, radius_px, a0, a1, 4, Color(ink_col.r, ink_col.g, ink_col.b, 0.72), 2.0)
	var rng_txt := App.l10n.t("board.range_label", {"rng": "%.1f" % s_data.attack_range}) if App != null and App.l10n != null else ("射程 %.1f" % s_data.attack_range)
	canvas.draw_string(
		font,
		center + Vector2(-36.0, -radius_px - 6.0),
		rng_txt,
		HORIZONTAL_ALIGNMENT_CENTER,
		72.0,
		11,
		ink_col.darkened(0.2)
	)

func _draw_grid_polyline(canvas: CanvasItem, camera: BoardCamera, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var screen_pts := PackedVector2Array()
	for p in pts:
		screen_pts.append(camera.cell_to_local_center(p))
	canvas.draw_polyline(screen_pts, color, width, true)

func _draw_dashed_grid_polyline(canvas: CanvasItem, camera: BoardCamera, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	for i in range(pts.size() - 1):
		var a := camera.cell_to_local_center(pts[i])
		var b := camera.cell_to_local_center(pts[i + 1])
		var dist := a.distance_to(b)
		var dir := (b - a).normalized()
		var dash_len: float = 10.0
		var gap_len: float = 7.0
		var d: float = 0.0
		while d < dist:
			var p1 := a + dir * d
			var p2 := a + dir * minf(dist, d + dash_len)
			canvas.draw_line(p1, p2, color, width)
			d += dash_len + gap_len

func _draw_waypoint(canvas: CanvasItem, camera: BoardCamera, cell: Vector2i, label: String, color: Color, font: Font, tile_id: String = "") -> void:
	var center := camera.cell_to_local_center(Vector2(cell))
	var cell_size := camera._cell_size
	var tile_tex := asset_repo.get_tile_sprite(tile_id) if (not tile_id.is_empty() and asset_repo != null) else null
	if tile_tex != null:
		var sp_sz := cell_size * 1.02
		canvas.draw_texture_rect(tile_tex, Rect2(center - Vector2(sp_sz * 0.5, sp_sz * 0.5), Vector2(sp_sz, sp_sz)), false)
		var badge_pos := center + Vector2(cell_size * 0.30, cell_size * 0.28)
		canvas.draw_circle(badge_pos, 9.0, Color("#FAF6EE"))
		canvas.draw_arc(badge_pos, 9.0, 0.0, TAU, 16, color, 1.6)
		canvas.draw_string(font, badge_pos + Vector2(-7.0, 4.0), label, HORIZONTAL_ALIGNMENT_CENTER, 14.0, 11, color)
		return
	var r := cell_size * 0.36
	canvas.draw_circle(center, r, Color(color.r, color.g, color.b, 0.16))
	canvas.draw_arc(center, r, 0.0, TAU, 24, color, 2.2)
	canvas.draw_string(font, center + Vector2(-9.0, 5.0), label, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 14, color)

func _draw_tower(canvas: CanvasItem, camera: BoardCamera, vfx: BoardVfx, t: TowerInstance, font: Font, anim_time: float, selected_tower_id: int, highlighted_recipe_tower_ids: Array) -> void:
	var s_data: ShikigamiData = App.data_repo.get_shikigami(t.shikigami_id)
	var center := camera.cell_to_local_center(Vector2(t.cell))
	var cell_size := camera._cell_size
	var ink_col: Color = s_data.ink_color if s_data != null else Color("#3A3A3A")
	var tier_col: Color = Enums.tier_color(t.tier)
	var is_special: bool = s_data != null and s_data.is_special
	var r: float = cell_size * (0.41 if is_special else 0.35)

	if highlighted_recipe_tower_ids.has(t.instance_id):
		var pulse := 0.5 + 0.5 * sin(anim_time * 6.5)
		canvas.draw_circle(center, r + 6.0 + pulse * 3.0, Color(0.86, 0.65, 0.12, 0.25 + pulse * 0.2))
		canvas.draw_arc(center, r + 5.0 + pulse * 2.5, 0.0, TAU, 24, Color("#D4A017"), 2.8)

	if t.instance_id == selected_tower_id:
		canvas.draw_arc(center, r + 4.5, 0.0, TAU, 28, Color("#C43B2B"), 2.6)

	var cand_alpha: float = 0.62 if t.is_candidate else 1.0
	var disk_alpha: float = 0.68 if t.is_candidate else 1.0
	var ring_alpha: float = 0.78 if t.is_candidate else 1.0

	canvas.draw_circle(center, r + 2.0, Color(ink_col.r, ink_col.g, ink_col.b, 0.22 * cand_alpha))
	canvas.draw_circle(center, r, Color(0.980, 0.965, 0.933, disk_alpha))

	var scale_x: float = 1.0
	var scale_y: float = 1.0
	var pulse_rem := vfx.get_tower_pulse(t.instance_id)
	if pulse_rem > 0.0:
		var p_norm: float = clampf(pulse_rem / 0.22, 0.0, 1.0)
		var wave := sin(p_norm * PI)
		scale_x = 1.0 + wave * 0.18
		scale_y = 1.0 - wave * 0.08 + (wave * wave) * 0.22

	var sprite := asset_repo.get_shikigami_sprite(t.shikigami_id) if asset_repo != null else null
	if sprite != null:
		var sp_w := r * 1.90 * scale_x
		var sp_h := r * 1.90 * scale_y
		canvas.draw_texture_rect(sprite, Rect2(center - Vector2(sp_w * 0.5, sp_h * 0.5), Vector2(sp_w, sp_h)), false, Color(1.0, 1.0, 1.0, cand_alpha))
	else:
		var draw_ink := Color(ink_col.r, ink_col.g, ink_col.b, cand_alpha)
		_draw_shikigami_motif(canvas, t.shikigami_id, center, r * scale_x, draw_ink)
		var kanji: String = s_data.kanji_seal if s_data != null else "?"
		canvas.draw_string(_display_font(font), center + Vector2(-9.0, 6.0), kanji, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 16, draw_ink)

	var draw_tier := Color(tier_col.r, tier_col.g, tier_col.b, ring_alpha)
	canvas.draw_arc(center, r, 0.0, TAU, 24, draw_tier, 3.0 if t.tier >= Enums.Tier.VERMILION else 2.0)
	if t.tier >= Enums.Tier.GOLD:
		canvas.draw_arc(center, r - 4.0, 0.0, TAU, 24, draw_tier, 1.5)
	if is_special:
		for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
			var pt := center + Vector2(cos(angle), sin(angle)) * (r + 1.5)
			canvas.draw_circle(pt, 2.5, Color(0.776, 0.576, 0.169, cand_alpha))

	if t.infuse_level > 0:
		var badge_pos := center + Vector2(r * 0.72, -r * 0.72)
		var badge_r: float = maxf(9.0, cell_size * 0.18)
		canvas.draw_circle(badge_pos, badge_r, Color("#C6932B"))
		canvas.draw_arc(badge_pos, badge_r, 0.0, TAU, 16, Color("#FAF6EE"), 1.5)
		canvas.draw_string(
			font,
			badge_pos + Vector2(-badge_r, 4.0),
			"+%d" % t.infuse_level,
			HORIZONTAL_ALIGNMENT_CENTER,
			badge_r * 2.0,
			11,
			Color("#FAF6EE")
		)

	if t.is_candidate:
		var rect := Rect2(camera._board_origin + Vector2(t.cell) * cell_size, Vector2(cell_size, cell_size))
		canvas.draw_rect(rect.grow(-2.0), Color("#D4A017"), false, 2.4)

func _draw_shikigami_motif(canvas: CanvasItem, sid: String, center: Vector2, r: float, col: Color) -> void:
	var soft := Color(col.r, col.g, col.b, 0.18)
	match sid:
		"kitsune", "kyubi":
			canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.55, -r * 0.35),
				center + Vector2(-r * 0.42, -r * 0.92),
				center + Vector2(-r * 0.10, -r * 0.58),
			]), soft)
			canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.55, -r * 0.35),
				center + Vector2(r * 0.42, -r * 0.92),
				center + Vector2(r * 0.10, -r * 0.58),
			]), soft)
		"yukionna", "yuki_hime":
			for k in range(3):
				var a := float(k) * PI / 3.0
				var v := Vector2(cos(a), sin(a)) * (r * 0.72)
				canvas.draw_line(center - v, center + v, soft, 1.5)
		"raiju", "raijin":
			for k in range(6):
				var a := float(k) * TAU / 6.0
				canvas.draw_circle(center + Vector2(cos(a), sin(a)) * (r * 0.68), 2.2, soft)
		"karasu", "daitengu":
			canvas.draw_arc(center, r * 0.72, -PI * 0.85, -PI * 0.15, 10, soft, 2.5)
			canvas.draw_arc(center, r * 0.72, PI * 0.15, PI * 0.85, 10, soft, 2.5)
		"amaterasu_avatar":
			for k in range(8):
				var a := float(k) * TAU / 8.0
				canvas.draw_line(center + Vector2(cos(a), sin(a)) * (r * 0.55), center + Vector2(cos(a), sin(a)) * (r * 0.92), soft, 2.0)

func _draw_enemy(canvas: CanvasItem, camera: BoardCamera, e: EnemyInstance) -> void:
	var pos := camera.cell_to_local_center(e.position)
	var cell_size := camera._cell_size
	var r: float = cell_size * (0.42 if e.is_boss else (0.30 if e.is_flying else 0.30))
	var sprite := asset_repo.get_enemy_sprite_for(e.enemy_type_id, e.is_boss, e.is_flying) if asset_repo != null else null

	if sprite != null:
		var sp_sz := r * 2.35
		canvas.draw_texture_rect(sprite, Rect2(pos - Vector2(sp_sz * 0.5, sp_sz * 0.5), Vector2(sp_sz, sp_sz)), false)
	else:
		var body_color: Color = Color("#2C2A2E") if not e.is_flying else Color("#2A547D")
		if e.is_boss:
			body_color = Color("#4A1E2E")
		if e.is_flying:
			var wing := PackedVector2Array([
				pos + Vector2(0.0, -r),
				pos + Vector2(r * 1.25, 0.0),
				pos + Vector2(0.0, r * 0.8),
				pos + Vector2(-r * 1.25, 0.0),
			])
			canvas.draw_colored_polygon(wing, body_color)
			canvas.draw_polyline(wing + PackedVector2Array([wing[0]]), Color("#DCE8F2"), 1.2, true)
		else:
			canvas.draw_circle(pos, r, body_color)
			if e.is_boss:
				canvas.draw_arc(pos, r + 2.0, 0.0, TAU, 20, Color("#C43B2B"), 2.2)

	if e.slow_timer > 0.0:
		canvas.draw_arc(pos, r + 2.5, 0.0, TAU, 16, Color("#4AA3DF"), 2.0)
	if e.burn_timer > 0.0:
		canvas.draw_arc(pos, r + 4.5, 0.0, TAU, 16, Color("#E66100"), 1.8)
	if e.shred_timer > 0.0:
		canvas.draw_arc(pos, r + 6.5, 0.0, PI, 10, Color("#4F772D"), 1.8)

	var bar_w := cell_size * (0.90 if e.is_boss else 0.72)
	var bar_pos := pos + Vector2(-bar_w * 0.5, -r - 8.0)
	var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
	canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w, 4.0)), Color("#2A2A2A"), true)
	canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, 4.0)), Color("#C43B2B"), true)
