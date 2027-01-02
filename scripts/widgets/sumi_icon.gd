class_name SumiIcon
extends Control

# Pure-GDScript Sumi-e vector line icons & red-dot notification badges.
# Avoids OS emoji / font-glyph gaps across zh_TW, zh_CN, ja, ko, and en.

var icon_kind: String = "menu":
	set(value):
		if icon_kind != value:
			icon_kind = value
			queue_redraw()

var icon_color: Color = SumiTheme.COL_INK_DARK:
	set(value):
		if icon_color != value:
			icon_color = value
			queue_redraw()

var stroke_width: float = 2.2:
	set(value):
		stroke_width = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(20, 20)

static func create(kind: String, col: Color = SumiTheme.COL_INK_DARK, icon_size: Vector2 = Vector2(20, 20), width: float = 2.2) -> SumiIcon:
	var ic := SumiIcon.new()
	ic.icon_kind = kind
	ic.icon_color = col
	ic.custom_minimum_size = icon_size
	ic.stroke_width = width
	return ic

static func attach_icon_to_button(btn: Button, kind: String, col: Color = SumiTheme.COL_INK_DARK, icon_size: Vector2 = Vector2(20, 20)) -> SumiIcon:
	btn.text = ""
	var center := CenterContainer.new()
	center.name = "SumiIconHost"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)
	var ic := create(kind, col, icon_size)
	ic.name = "SumiIcon"
	center.add_child(ic)
	return ic

static func create_red_dot_badge(show_count: bool = false) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = "RedDotBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 0.0
	badge.anchor_bottom = 0.0
	if show_count:
		badge.offset_left = -20.0
		badge.offset_right = 4.0
		badge.offset_top = -6.0
		badge.offset_bottom = 14.0
		badge.custom_minimum_size = Vector2(20, 20)
		badge.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_VERMILION, Color("#FAF6EE"), 1, 10, 2))
		var lbl := Label.new()
		lbl.name = "CountLabel"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color("#FAF6EE"))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(lbl)
	else:
		badge.offset_left = -12.0
		badge.offset_right = 0.0
		badge.offset_top = -2.0
		badge.offset_bottom = 10.0
		badge.custom_minimum_size = Vector2(12, 12)
		badge.add_theme_stylebox_override("panel", SumiTheme.make_box(SumiTheme.COL_VERMILION, Color("#FAF6EE"), 1, 6, 0))
	badge.visible = false
	return badge

static func set_red_dot_count(badge: PanelContainer, count: int) -> void:
	if badge == null:
		return
	badge.visible = count > 0
	var lbl := badge.get_node_or_null("CountLabel") as Label
	if lbl != null:
		lbl.text = str(count) if count <= 9 else "9+"

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	var w := stroke_width
	var col := icon_color

	match icon_kind:
		"pause":
			var bar_w := maxf(2.6, r * 0.34)
			var bar_h := r * 1.45
			var gap := r * 0.34
			draw_rect(Rect2(c.x - gap - bar_w, c.y - bar_h * 0.5, bar_w, bar_h), col, true)
			draw_rect(Rect2(c.x + gap, c.y - bar_h * 0.5, bar_w, bar_h), col, true)
		"play":
			var pts := PackedVector2Array([
				Vector2(c.x - r * 0.55, c.y - r * 0.78),
				Vector2(c.x + r * 0.85, c.y),
				Vector2(c.x - r * 0.55, c.y + r * 0.78),
			])
			draw_colored_polygon(pts, col)
		"countdown":
			draw_arc(c, r * 0.88, 0.0, TAU, 24, col, w, true)
			draw_line(c, c + Vector2(0.0, -r * 0.52), col, w, true)
			draw_line(c, c + Vector2(r * 0.42, r * 0.18), col, w, true)
		"recenter":
			draw_arc(c, r * 0.62, 0.0, TAU, 20, col, w, true)
			draw_line(c + Vector2(-r, 0.0), c + Vector2(-r * 0.36, 0.0), col, w, true)
			draw_line(c + Vector2(r * 0.36, 0.0), c + Vector2(r, 0.0), col, w, true)
			draw_line(c + Vector2(0.0, -r), c + Vector2(0.0, -r * 0.36), col, w, true)
			draw_line(c + Vector2(0.0, r * 0.36), c + Vector2(0.0, r), col, w, true)
			draw_circle(c, maxf(1.8, r * 0.18), col)
		"codex":
			var rect := Rect2(c.x - r * 0.78, c.y - r * 0.85, r * 1.56, r * 1.70)
			draw_rect(rect, col, false, w)
			draw_line(Vector2(rect.position.x + rect.size.x * 0.28, rect.position.y), Vector2(rect.position.x + rect.size.x * 0.28, rect.end.y), col, w * 0.85, true)
			draw_line(Vector2(rect.position.x + rect.size.x * 0.46, c.y - r * 0.26), Vector2(rect.end.x - rect.size.x * 0.16, c.y - r * 0.26), col, w * 0.8, true)
			draw_line(Vector2(rect.position.x + rect.size.x * 0.46, c.y + r * 0.18), Vector2(rect.end.x - rect.size.x * 0.16, c.y + r * 0.18), col, w * 0.8, true)
		"menu":
			var half_w := r * 0.86
			for dy in [-r * 0.56, 0.0, r * 0.56]:
				draw_line(Vector2(c.x - half_w, c.y + dy), Vector2(c.x + half_w, c.y + dy), col, w, true)
		"chevron_right":
			var pts := PackedVector2Array([
				Vector2(c.x - r * 0.35, c.y - r * 0.70),
				Vector2(c.x + r * 0.42, c.y),
				Vector2(c.x - r * 0.35, c.y + r * 0.70),
			])
			draw_polyline(pts, col, w, true)
		"chevron_left":
			var pts := PackedVector2Array([
				Vector2(c.x + r * 0.35, c.y - r * 0.70),
				Vector2(c.x - r * 0.42, c.y),
				Vector2(c.x + r * 0.35, c.y + r * 0.70),
			])
			draw_polyline(pts, col, w, true)
		"pin":
			var head_c := c + Vector2(0.0, -r * 0.22)
			draw_arc(head_c, r * 0.48, 0.0, TAU, 18, col, w, true)
			draw_circle(head_c, maxf(1.6, r * 0.16), col)
			draw_line(head_c + Vector2(-r * 0.32, r * 0.36), c + Vector2(0.0, r * 0.86), col, w, true)
			draw_line(head_c + Vector2(r * 0.32, r * 0.36), c + Vector2(0.0, r * 0.86), col, w, true)
		"info":
			draw_arc(c, r * 0.88, 0.0, TAU, 22, col, w * 0.9, true)
			draw_circle(c + Vector2(0.0, -r * 0.36), maxf(1.4, w * 0.55), col)
			draw_line(c + Vector2(0.0, -r * 0.06), c + Vector2(0.0, r * 0.48), col, w, true)
