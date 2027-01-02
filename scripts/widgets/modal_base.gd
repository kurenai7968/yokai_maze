class_name ModalBase
extends Control

# Shared base class for all modal overlays (Codex, MetaShrine, Result, BattleSettings).
# Guarantees full-rect coverage, MOUSE_FILTER_STOP, safe deferred backdrop close,
# Safe Area centering, responsive card sizing, and pop-in/restore animations.

signal closed

var _dim: ColorRect
var _margin: MarginContainer
var _center: CenterContainer
var _card: PanelContainer
var _body: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_modal_shell()
	_build_card_content(_body)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

func _is_backdrop_closeable() -> bool:
	return true

func _get_dim_color() -> Color:
	return UiConfig.MODAL_DIM_COLOR

func _get_safe_area_padding() -> Vector4i:
	return Vector4i(28, 18, 28, 18)

func _get_card_panel_style() -> StyleBox:
	return SumiTheme.make_scroll_panel_style(22.0, 0.98)

func _get_card_size_spec() -> Dictionary:
	return {
		"w_ratio": UiConfig.MODAL_DEFAULT_WIDTH_RATIO,
		"h_ratio": UiConfig.MODAL_DEFAULT_HEIGHT_RATIO,
		"max_w": UiConfig.MODAL_DEFAULT_MAX_WIDTH,
		"max_h": UiConfig.MODAL_DEFAULT_MAX_HEIGHT,
		"min_w": UiConfig.MODAL_DEFAULT_MIN_WIDTH,
		"min_h": UiConfig.MODAL_DEFAULT_MIN_HEIGHT,
	}

func _get_pop_duration() -> float:
	return UiConfig.MODAL_POP_DURATION

func _build_card_content(_body_root: VBoxContainer) -> void:
	pass

func _build_modal_shell() -> void:
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = _get_dim_color()
	if _is_backdrop_closeable():
		MobileUX.bind_backdrop_close(_dim, close_overlay)
	else:
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_center = CenterContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(_center)

	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card.add_theme_stylebox_override("panel", _get_card_panel_style())
	_center.add_child(_card)

	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_card.add_child(_body)

func _apply_safe_area() -> void:
	var pad := _get_safe_area_padding()
	SafeAreaHelper.apply_to_margin_container(_margin, get_viewport(), pad.x, pad.y, pad.z, pad.w)
	_apply_card_size()

func _apply_card_size() -> void:
	if _card == null:
		return
	var spec := _get_card_size_spec()
	var vp := get_viewport().get_visible_rect().size
	var insets := SafeAreaHelper.get_viewport_insets(get_viewport())
	var pad := _get_safe_area_padding()
	var min_w: float = float(spec.get("min_w", UiConfig.MODAL_DEFAULT_MIN_WIDTH))
	var min_h: float = float(spec.get("min_h", UiConfig.MODAL_DEFAULT_MIN_HEIGHT))
	var avail_w: float = maxf(min_w, vp.x - float(insets["left"]) - float(insets["right"]) - float(pad.x + pad.z))
	var avail_h: float = maxf(min_h, vp.y - float(insets["top"]) - float(insets["bottom"]) - float(pad.y + pad.w))
	var w: float = minf(minf(vp.x * float(spec.get("w_ratio", 0.86)), float(spec.get("max_w", 920.0))), avail_w)
	var h: float = minf(minf(vp.y * float(spec.get("h_ratio", 0.84)), float(spec.get("max_h", 580.0))), avail_h)
	_card.custom_minimum_size = Vector2(w, h)

func _show_modal_card() -> void:
	_apply_card_size()
	visible = true
	MobileUX.pop_in(_card, _get_pop_duration())

func close_overlay() -> void:
	MobileUX.haptic_tap()
	MobileUX.restore_pop_visuals(_card)
	visible = false
	emit_signal("closed")

func _clear_vbox(box: VBoxContainer) -> void:
	if box == null:
		return
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _configure_scroll(sc: ScrollContainer) -> void:
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
