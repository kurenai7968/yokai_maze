class_name SafeAreaHelper
extends RefCounted

# Computes logical viewport insets (left, top, right, bottom) to keep UI clear of
# mobile notches, iPhone Dynamic Islands, Android punch-hole cameras, and home gesture bars.

static func get_viewport_insets(viewport: Viewport) -> Dictionary:
	if viewport == null or DisplayServer.get_name() == "headless":
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_size: Vector2 = viewport.get_visible_rect().size
	return compute_insets(safe_rect, win_size, vp_size)

# Pure math helper (directly unit-testable in headless mode)
static func compute_insets(safe_rect: Rect2i, window_size: Vector2i, viewport_size: Vector2) -> Dictionary:
	if window_size.x <= 0 or window_size.y <= 0 or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}

	var sx: float = viewport_size.x / float(window_size.x)
	var sy: float = viewport_size.y / float(window_size.y)

	var left_px: float = maxf(0.0, float(safe_rect.position.x))
	var top_px: float = maxf(0.0, float(safe_rect.position.y))
	var right_px: float = maxf(0.0, float(window_size.x - (safe_rect.position.x + safe_rect.size.x)))
	var bottom_px: float = maxf(0.0, float(window_size.y - (safe_rect.position.y + safe_rect.size.y)))

	# Cap extreme outliers defensively so malformed OS values never collapse the UI
	var max_h: float = viewport_size.x * 0.14
	var max_v: float = viewport_size.y * 0.12

	return {
		"left": minf(left_px * sx, max_h),
		"top": minf(top_px * sy, max_v),
		"right": minf(right_px * sx, max_h),
		"bottom": minf(bottom_px * sy, max_v),
	}

static func apply_to_margin_container(
	mc: MarginContainer,
	viewport: Viewport,
	base_left: int = 24,
	base_top: int = 20,
	base_right: int = 24,
	base_bottom: int = 20
) -> void:
	if mc == null:
		return
	var insets := get_viewport_insets(viewport)
	mc.add_theme_constant_override("margin_left", base_left + int(ceilf(float(insets["left"]))))
	mc.add_theme_constant_override("margin_top", base_top + int(ceilf(float(insets["top"]))))
	mc.add_theme_constant_override("margin_right", base_right + int(ceilf(float(insets["right"]))))
	mc.add_theme_constant_override("margin_bottom", base_bottom + int(ceilf(float(insets["bottom"]))))
