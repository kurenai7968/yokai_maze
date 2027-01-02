class_name BoardVfx
extends RefCounted

# Combat juice: typed VFX, cell bursts, damage popups, tower pulses, shake, and banners.

var vfx_effects: Array[Dictionary] = []
var cell_bursts: Array[Dictionary] = []
var damage_popups: Array[Dictionary] = []
var _tower_attack_pulses: Dictionary = {}  # instance_id -> remaining seconds
var _shake_timer: float = 0.0
var _shake_max: float = 0.25
var _shake_intensity: float = 0.0
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_color: Color = Color("#C43B2B")
var _banner_ttl: float = 0.0
var _banner_max_ttl: float = 2.0
var _anim_time: float = 0.0

func clear_all() -> void:
	vfx_effects.clear()
	cell_bursts.clear()
	damage_popups.clear()
	_tower_attack_pulses.clear()
	_shake_timer = 0.0
	_shake_max = 0.25
	_shake_intensity = 0.0
	_banner_text = ""
	_banner_sub = ""
	_banner_ttl = 0.0

func on_combat_vfx(effect_kind: String, from_pos: Vector2, to_pos: Vector2, color: Color, damage: float) -> void:
	if vfx_effects.size() >= UiConfig.MAX_VFX_EFFECTS:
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
		if damage_popups.size() >= UiConfig.MAX_DAMAGE_POPUPS:
			damage_popups.pop_front()
		var pop_col := color.darkened(0.15)
		var label := str(int(roundf(damage)))
		if effect_kind == "shred" or effect_kind == "frost_shred":
			label += App.l10n.t("vfx.shred_suffix") if App != null and App.l10n != null else " 破"
		elif effect_kind == "burn" or effect_kind == "burn_slow":
			pop_col = Color("#C84B31")
		damage_popups.append({
			"pos": to_pos + Vector2(randf_range(-0.18, 0.18), -0.25),
			"text": label,
			"color": pop_col,
			"ttl": 0.52,
			"max_ttl": 0.52,
		})

func on_cell_vfx(effect_kind: String, cell: Vector2i, color: Color, label: String) -> void:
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
		trigger_shake(5.5, 0.28)
		_show_center_banner(
			_t("vfx.banner_seal_title", {"name": label}, "【結印・%s】" % label),
			_t("vfx.banner_seal_sub", {}, "大妖怪降臨結界！"),
			Color("#C43B2B"),
			1.85
		)
	elif effect_kind == "merge":
		MobileUX.haptic_heavy()
		trigger_shake(3.2, 0.20)
		_show_center_banner(
			_t("vfx.banner_merge_title", {"name": label}, "【同回合直合・%s】" % label),
			_t("vfx.banner_merge_sub", {}, "式神靈力昇華！"),
			Color("#C6932B"),
			1.35
		)

func on_tower_attacked(tower_id: int) -> void:
	_tower_attack_pulses[tower_id] = 0.22

func on_boss_incoming(wave_number: int, boss_name: String) -> void:
	MobileUX.haptic_heavy()
	trigger_shake(4.5, 0.34)
	_show_center_banner(
		_t("vfx.banner_boss_title", {"name": boss_name}, "【%s・降臨】" % boss_name),
		_t("vfx.banner_boss_sub", {"wave": wave_number}, "第 %d 波首領襲來！" % wave_number),
		Color("#8E1F15"),
		2.35
	)

func trigger_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)
	_shake_max = maxf(0.01, _shake_timer)

func _t(key: String, params: Dictionary, fallback: String) -> String:
	if App != null and App.l10n != null:
		return App.l10n.t(key, params)
	return fallback

func _show_center_banner(main_txt: String, sub_txt: String, col: Color, duration: float) -> void:
	_banner_text = main_txt
	_banner_sub = sub_txt
	_banner_color = col
	_banner_ttl = duration
	_banner_max_ttl = duration

func step(delta: float) -> bool:
	_anim_time += delta
	var needs_redraw: bool = false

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

	return needs_redraw

func get_shake_offset() -> Vector2:
	if _shake_timer <= 0.0:
		return Vector2.ZERO
	var strength: float = _shake_intensity * (_shake_timer / maxf(0.01, _shake_max))
	return Vector2(sin(_anim_time * 68.0), cos(_anim_time * 54.0)) * strength

func get_tower_pulse(tower_id: int) -> float:
	if not _tower_attack_pulses.has(tower_id):
		return 0.0
	return float(_tower_attack_pulses[tower_id])

func has_active_effects() -> bool:
	return (
		not vfx_effects.is_empty()
		or not cell_bursts.is_empty()
		or not damage_popups.is_empty()
		or not _tower_attack_pulses.is_empty()
		or _shake_timer > 0.0
		or _banner_ttl > 0.0
	)

func draw_all(canvas: CanvasItem, camera: BoardCamera, font: Font, anim_time: float) -> void:
	draw_cell_bursts(canvas, camera, font, anim_time)
	draw_combat_layer(canvas, camera, font, anim_time)

func draw_cell_bursts(canvas: CanvasItem, camera: BoardCamera, font: Font, _anim_time: float) -> void:
	for b in cell_bursts:
		_draw_cell_burst(canvas, camera, b, font)

func draw_combat_layer(canvas: CanvasItem, camera: BoardCamera, font: Font, _anim_time: float) -> void:
	for fx in vfx_effects:
		_draw_combat_vfx(canvas, camera, fx)
	for p in damage_popups:
		var pos := camera.cell_to_local_center(Vector2(p["pos"]))
		var alpha := clampf(float(p["ttl"]) / maxf(0.01, float(p["max_ttl"])), 0.0, 1.0)
		var col: Color = p["color"]
		col.a = alpha
		canvas.draw_string(font, pos + Vector2(-18.0, 0.0), str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 12, col)
	if _banner_ttl > 0.0 and not _banner_text.is_empty():
		_draw_center_banner(canvas, font)

func _draw_center_banner(canvas: CanvasItem, font: Font) -> void:
	var view_size := Vector2(1280.0, 720.0)
	if canvas is Control:
		view_size = (canvas as Control).size
	var progress: float = 1.0 - (_banner_ttl / maxf(0.01, _banner_max_ttl))
	var alpha: float = 1.0
	if progress < 0.12:
		alpha = progress / 0.12
	elif progress > 0.78:
		alpha = (1.0 - progress) / 0.22
	alpha = clampf(alpha, 0.0, 1.0)
	var pop_scale: float = 1.0 + (1.0 - minf(1.0, progress / 0.14)) * 0.16
	var w: float = minf(view_size.x - 48.0, 420.0) * pop_scale
	var h: float = 68.0 * pop_scale
	var rect := Rect2((view_size.x - w) * 0.5, 58.0, w, h)

	canvas.draw_rect(rect, Color(0.969, 0.945, 0.898, 0.94 * alpha), true)
	canvas.draw_rect(rect, Color(0.22, 0.19, 0.16, 0.92 * alpha), false, 3.0)
	var inner_col := _banner_color
	inner_col.a = 0.92 * alpha
	canvas.draw_rect(rect.grow(-5.0), inner_col, false, 1.8)
	var banner_font := font
	if App != null and App.asset_repo != null:
		var disp := App.asset_repo.get_display_font()
		if disp != null:
			banner_font = disp
	canvas.draw_string(banner_font, Vector2(rect.position.x, rect.position.y + 30.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 22, inner_col)
	if not _banner_sub.is_empty():
		canvas.draw_string(font, Vector2(rect.position.x, rect.position.y + 54.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, Color(0.26, 0.23, 0.20, 0.90 * alpha))

func _draw_combat_vfx(canvas: CanvasItem, camera: BoardCamera, fx: Dictionary) -> void:
	var p1 := camera.cell_to_local_center(Vector2(fx["from"]))
	var p2 := camera.cell_to_local_center(Vector2(fx["to"]))
	var t := clampf(float(fx["ttl"]) / maxf(0.01, float(fx["max_ttl"])), 0.0, 1.0)
	var col: Color = fx["color"]
	col.a = t * 0.9
	var kind: String = str(fx["kind"])

	match kind:
		"chain", "anti_air_chain":
			var pts := PackedVector2Array([p1])
			var segs: int = 5
			var dir := p2 - p1
			var perp := Vector2(-dir.y, dir.x).normalized()
			for i in range(1, segs):
				var frac := float(i) / float(segs)
				var offset := sin(float(i) * 4.3 + t * 20.0) * 7.0
				pts.append(p1 + dir * frac + perp * offset)
			pts.append(p2)
			canvas.draw_polyline(pts, col, 2.8, true)
			canvas.draw_circle(p2, 5.0 * t, col)
		"burn", "burn_slow":
			canvas.draw_line(p1, p2, col, 2.4)
			var orb_pos := p1.lerp(p2, 1.0 - t * 0.4)
			canvas.draw_circle(orb_pos, 4.5 * t, Color(0.95, 0.42, 0.16, t))
			canvas.draw_arc(p2, (1.0 - t) * 18.0 + 4.0, 0.0, TAU, 16, Color(0.92, 0.35, 0.15, t), 2.0)
		"slow", "rapid_slow", "frost_shred":
			canvas.draw_line(p1, p2, col, 2.0)
			var rad := (1.0 - t) * 20.0 + 5.0
			canvas.draw_arc(p2, rad, 0.0, TAU, 18, Color(0.32, 0.62, 0.85, t * 0.9), 2.2)
			for k in range(3):
				var a := float(k) * PI / 3.0
				var v := Vector2(cos(a), sin(a)) * (8.0 * t)
				canvas.draw_line(p2 - v, p2 + v, Color(0.6, 0.85, 1.0, t), 1.5)
		"shred":
			canvas.draw_line(p1, p2, col, 2.2)
			var s_len := 10.0
			canvas.draw_line(p2 + Vector2(-s_len, -s_len), p2 + Vector2(s_len, s_len), Color(0.31, 0.55, 0.22, t), 2.6)
			canvas.draw_line(p2 + Vector2(s_len, -s_len), p2 + Vector2(-s_len, s_len), Color(0.31, 0.55, 0.22, t), 2.0)
		"double_strike":
			var dir := (p2 - p1).normalized()
			var perp := Vector2(-dir.y, dir.x) * 3.5
			canvas.draw_line(p1 + perp, p2 + perp, col, 2.2)
			canvas.draw_line(p1 - perp, p2 - perp, col, 2.2)
		_:
			canvas.draw_line(p1, p2, col, 2.4)

func _draw_cell_burst(canvas: CanvasItem, camera: BoardCamera, b: Dictionary, font: Font) -> void:
	var center := camera.cell_to_local_center(Vector2(b["cell"]))
	var progress := 1.0 - clampf(float(b["ttl"]) / maxf(0.01, float(b["max_ttl"])), 0.0, 1.0)
	var alpha := 1.0 - progress
	var col: Color = b["color"]
	col.a = alpha * 0.9
	var kind: String = str(b["kind"])
	var cell_size := camera._cell_size

	if kind == "synthesize":
		var r1 := cell_size * (0.45 + progress * 1.15)
		var r2 := cell_size * (0.30 + progress * 0.70)
		canvas.draw_arc(center, r1, 0.0, TAU, 8, Color(0.84, 0.62, 0.16, alpha), 3.4)
		canvas.draw_arc(center, r2, progress * PI, progress * PI + TAU, 8, col, 2.4)
		var lbl := str(b["label"])
		if not lbl.is_empty():
			canvas.draw_string(font, center + Vector2(-48.0, -r2 - 6.0), "★ " + lbl, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 14, Color(0.77, 0.23, 0.17, alpha))
	elif kind == "merge":
		var r := cell_size * (0.35 + progress * 0.85)
		canvas.draw_arc(center, r, 0.0, TAU, 24, col, 3.0)
		canvas.draw_circle(center, r * 0.5, Color(col.r, col.g, col.b, alpha * 0.22))
	else:
		var r := cell_size * (0.28 + progress * 0.52)
		canvas.draw_arc(center, r, 0.0, TAU, 20, col, 2.0)
