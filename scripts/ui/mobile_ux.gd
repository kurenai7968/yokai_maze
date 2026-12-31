class_name MobileUX
extends RefCounted

# Lightweight mobile haptics & tactile UI animation helpers.
# Safe to call on desktop/web/headless (automatically no-ops where unsupported).

static func _is_mobile_runtime() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")

static func haptic_tap() -> void:
	if _is_mobile_runtime():
		Input.vibrate_handheld(12, 0.35)

static func haptic_confirm() -> void:
	if _is_mobile_runtime():
		Input.vibrate_handheld(22, 0.6)

static func haptic_heavy() -> void:
	if _is_mobile_runtime():
		Input.vibrate_handheld(45, 0.9)

static func haptic_error() -> void:
	if _is_mobile_runtime():
		Input.vibrate_handheld(30, 0.75)

static func pop_in(node: Control, duration: float = 0.16) -> void:
	if node == null or not is_instance_valid(node) or DisplayServer.get_name() == "headless":
		return
	node.modulate.a = 0.0
	node.scale = Vector2(0.95, 0.95)
	if node.size.x > 0.0 and node.size.y > 0.0:
		node.pivot_offset = node.size * 0.5
	var tw := node.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration)
	tw.tween_property(node, "scale", Vector2.ONE, duration)

static func fade_in(node: Control, duration: float = 0.14) -> void:
	if node == null or not is_instance_valid(node) or DisplayServer.get_name() == "headless":
		return
	node.modulate.a = 0.0
	var tw := node.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration)
