class_name MobileUX
extends RefCounted

# Lightweight mobile haptics & tactile UI animation helpers.
# Safe to call on desktop/web/headless (automatically no-ops where unsupported).

const _POP_TWEEN_META := "_mobile_ux_pop_tween"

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

static func _kill_pop_tween(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta(_POP_TWEEN_META):
		var prev = node.get_meta(_POP_TWEEN_META)
		if prev is Tween:
			var tw := prev as Tween
			if tw.is_valid():
				tw.kill()
		node.remove_meta(_POP_TWEEN_META)

static func restore_pop_visuals(node: Control) -> void:
	_kill_pop_tween(node)
	if node == null or not is_instance_valid(node):
		return
	node.modulate.a = 1.0
	node.scale = Vector2.ONE

static func pop_in(node: Control, duration: float = 0.16) -> void:
	if node == null or not is_instance_valid(node):
		return
	_kill_pop_tween(node)
	node.modulate.a = 1.0
	node.scale = Vector2.ONE
	if DisplayServer.get_name() == "headless":
		return
	node.modulate.a = 0.0
	node.scale = Vector2(0.95, 0.95)
	var sz := node.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		sz = node.get_combined_minimum_size()
	if sz.x > 0.0 and sz.y > 0.0:
		node.pivot_offset = sz * 0.5
	var tw := node.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	node.set_meta(_POP_TWEEN_META, tw)
	tw.tween_property(node, "modulate:a", 1.0, duration)
	tw.tween_property(node, "scale", Vector2.ONE, duration)
	tw.finished.connect(func():
		if is_instance_valid(node) and node.has_meta(_POP_TWEEN_META) and node.get_meta(_POP_TWEEN_META) == tw:
			node.remove_meta(_POP_TWEEN_META)
			node.modulate.a = 1.0
			node.scale = Vector2.ONE
	)

static func bind_backdrop_close(dim: Control, on_close: Callable) -> void:
	if dim == null:
		return
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_meta("_backdrop_pressed", false)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			dim.accept_event()
			if ev.pressed:
				dim.set_meta("_backdrop_pressed", true)
			elif bool(dim.get_meta("_backdrop_pressed", false)):
				dim.set_meta("_backdrop_pressed", false)
				on_close.call_deferred()
	)

static func fade_in(node: Control, duration: float = 0.14) -> void:
	if node == null or not is_instance_valid(node) or DisplayServer.get_name() == "headless":
		return
	node.modulate.a = 0.0
	var tw := node.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration)
