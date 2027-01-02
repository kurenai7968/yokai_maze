class_name SumiTheme
extends RefCounted

const COL_WASHI_BG: Color = Color("#F5EFE3")
const COL_PANEL_BG: Color = Color("#F9F4EA")
const COL_PANEL_ALT: Color = Color("#EFE6D5")
const COL_INK_DARK: Color = Color("#2B2621")
const COL_INK_MUTED: Color = Color("#6A6156")
const COL_INK_BORDER: Color = Color("#5A5044")
const COL_VERMILION: Color = Color("#C43B2B")
const COL_VERMILION_HOVER: Color = Color("#D94A39")
const COL_GOLD: Color = Color("#C6932B")
const COL_INDIGO: Color = Color("#2A547D")
const COL_JADE: Color = Color("#2F7A57")
const COL_GLASS_DARK: Color = Color(0.14, 0.12, 0.10, 0.84)
const COL_GLASS_WASHI: Color = Color(0.98, 0.96, 0.91, 0.93)

static func apply_display_font(ctrl: Control, font_size: int = -1) -> void:
	if ctrl == null or App == null or App.asset_repo == null:
		return
	var disp := App.asset_repo.get_display_font()
	if disp != null:
		ctrl.add_theme_font_override("font", disp)
	if font_size > 0:
		ctrl.add_theme_font_size_override("font_size", font_size)

static func create_theme() -> Theme:
	var t := Theme.new()

	var custom_font := App.asset_repo.get_custom_font() if App != null and App.asset_repo != null else null
	if custom_font != null:
		t.default_font = custom_font
	# Mobile-first legible base font size
	t.default_font_size = 16

	# Global text colors
	t.set_color("font_color", "Label", COL_INK_DARK)
	t.set_color("default_color", "RichTextLabel", COL_INK_DARK)
	t.set_color("font_color", "Button", COL_INK_DARK)
	t.set_color("font_hover_color", "Button", COL_INK_DARK)
	t.set_color("font_pressed_color", "Button", COL_INK_DARK)
	t.set_color("font_focus_color", "Button", COL_INK_DARK)
	t.set_color("font_disabled_color", "Button", Color("#9A9185"))
	t.set_color("font_color", "OptionButton", COL_INK_DARK)
	t.set_color("font_hover_color", "OptionButton", COL_INK_DARK)

	# PanelContainer (warm rounded parchment card with subtle drop shadow)
	var panel_sb := make_card(COL_PANEL_BG, COL_INK_BORDER, 2, 14, 14, 6)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons (tactile rounded mobile buttons with generous touch padding)
	var btn_normal := make_card(COL_PANEL_ALT, COL_INK_BORDER, 1, 10, 12, 2)
	var btn_hover := make_card(Color("#E8DBC5"), COL_VERMILION, 2, 10, 12, 3)
	var btn_pressed := make_card(Color("#D8C6A8"), COL_VERMILION, 2, 10, 12, 0)
	var btn_disabled := make_box(Color("#E8E2D6"), Color("#B8B0A2"), 1, 10, 10)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_hover)

	t.set_stylebox("normal", "OptionButton", btn_normal)
	t.set_stylebox("hover", "OptionButton", btn_hover)
	t.set_stylebox("pressed", "OptionButton", btn_pressed)

	# TabContainer (pill-like tabs for mobile)
	var tab_panel := make_box(COL_PANEL_BG, COL_INK_BORDER, 2, 12, 12)
	t.set_stylebox("panel", "TabContainer", tab_panel)
	t.set_stylebox("tab_selected", "TabContainer", make_box(COL_VERMILION, COL_VERMILION.darkened(0.2), 2, 10, 12))
	t.set_stylebox("tab_unselected", "TabContainer", make_box(COL_PANEL_ALT, COL_INK_BORDER, 1, 10, 10))
	t.set_color("font_selected_color", "TabContainer", Color("#FAF6EE"))
	t.set_color("font_unselected_color", "TabContainer", COL_INK_MUTED)
	t.set_font_size("font_size", "TabContainer", 16)

	# Separator
	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(0.35, 0.31, 0.27, 0.28)
	sep_sb.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep_sb)

	return t

static func make_scroll_panel_style(content_pad: float = 24.0, alpha: float = 0.96) -> StyleBox:
	var frame_tex := App.asset_repo.get_panel_frame() if App != null and App.asset_repo != null else null
	if frame_tex != null:
		var sbt := StyleBoxTexture.new()
		sbt.texture = frame_tex
		sbt.texture_margin_left = 32.0
		sbt.texture_margin_top = 32.0
		sbt.texture_margin_right = 32.0
		sbt.texture_margin_bottom = 32.0
		var pad: float = maxf(content_pad, 24.0)
		sbt.content_margin_left = pad
		sbt.content_margin_right = pad
		sbt.content_margin_top = pad
		sbt.content_margin_bottom = pad
		sbt.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		return sbt
	return make_card(Color(COL_PANEL_BG.r, COL_PANEL_BG.g, COL_PANEL_BG.b, alpha), COL_INK_BORDER, 2, 16, int(content_pad), 8)

static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 10,
	pad: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad)
	sb.content_margin_right = float(pad)
	sb.content_margin_top = float(pad * 0.72)
	sb.content_margin_bottom = float(pad * 0.72)
	return sb

static func make_card(
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 14,
	pad: int = 12,
	shadow_px: int = 6
) -> StyleBoxFlat:
	var sb := make_box(bg, border, border_w, radius, pad)
	if shadow_px > 0:
		sb.shadow_color = Color(0.12, 0.10, 0.08, 0.22)
		sb.shadow_size = shadow_px
		sb.shadow_offset = Vector2(0, 2)
	return sb

static func make_pill(
	bg: Color = COL_GLASS_WASHI,
	border: Color = COL_INK_BORDER,
	border_w: int = 2,
	pad_h: int = 14,
	pad_v: int = 7
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.shadow_color = Color(0.12, 0.10, 0.08, 0.20)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return sb

static func style_accent_button(btn: Button, bg: Color, hover_bg: Color, text_col: Color = Color("#FAF6EE"), radius: int = 12) -> void:
	btn.add_theme_stylebox_override("normal", make_card(bg, bg.darkened(0.28), 2, radius, 10, 4))
	btn.add_theme_stylebox_override("hover", make_card(hover_bg, bg.darkened(0.15), 2, radius, 10, 5))
	btn.add_theme_stylebox_override("pressed", make_card(bg.darkened(0.16), bg.darkened(0.35), 2, radius, 10, 1))
	btn.add_theme_stylebox_override("focus", make_card(hover_bg, bg.darkened(0.15), 2, radius, 10, 4))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)

static func style_pill_button(btn: Button, bg: Color = COL_GLASS_WASHI, border: Color = COL_INK_BORDER, text_col: Color = COL_INK_DARK) -> void:
	btn.add_theme_stylebox_override("normal", make_pill(bg, border, 2, 14, 7))
	btn.add_theme_stylebox_override("hover", make_pill(bg.lightened(0.06), COL_VERMILION, 2, 14, 7))
	btn.add_theme_stylebox_override("pressed", make_pill(bg.darkened(0.08), COL_VERMILION, 2, 14, 7))
	btn.add_theme_stylebox_override("focus", make_pill(bg, COL_VERMILION, 2, 14, 7))
	btn.add_theme_stylebox_override("disabled", make_pill(Color(0.88, 0.85, 0.80, 0.72), Color("#B8B0A2"), 1, 14, 7))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
