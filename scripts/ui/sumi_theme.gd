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

static func create_theme() -> Theme:
	var t := Theme.new()

	# Optional custom font from ArtRegistry
	var custom_font := ArtRegistry.get_custom_font() if ArtRegistry != null else null
	if custom_font != null:
		t.default_font = custom_font
	t.default_font_size = 14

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

	# PanelContainer (9-slice Sumi-e brush frame when available, fallback to StyleBoxFlat)
	var panel_sb := make_scroll_panel_style(12.0)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons (Ink bordered parchment)
	var btn_normal := make_box(COL_PANEL_ALT, COL_INK_BORDER, 1, 5, 6)
	var btn_hover := make_box(Color("#E6D9C2"), COL_VERMILION, 2, 5, 6)
	var btn_pressed := make_box(Color("#D8C6A8"), COL_VERMILION, 2, 5, 6)
	var btn_disabled := make_box(Color("#E8E2D6"), Color("#B8B0A2"), 1, 5, 6)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_hover)

	t.set_stylebox("normal", "OptionButton", btn_normal)
	t.set_stylebox("hover", "OptionButton", btn_hover)
	t.set_stylebox("pressed", "OptionButton", btn_pressed)

	# TabContainer
	var tab_panel := make_box(COL_PANEL_BG, COL_INK_BORDER, 2, 6, 10)
	t.set_stylebox("panel", "TabContainer", tab_panel)
	t.set_stylebox("tab_selected", "TabContainer", make_box(COL_PANEL_BG, COL_VERMILION, 2, 4, 8))
	t.set_stylebox("tab_unselected", "TabContainer", make_box(COL_PANEL_ALT, COL_INK_BORDER, 1, 4, 8))
	t.set_color("font_selected_color", "TabContainer", COL_VERMILION)
	t.set_color("font_unselected_color", "TabContainer", COL_INK_MUTED)

	# Separator
	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(0.35, 0.31, 0.27, 0.35)
	sep_sb.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep_sb)

	return t

static func make_scroll_panel_style(content_pad: float = 12.0, alpha: float = 0.96) -> StyleBox:
	var frame_tex := ArtRegistry.get_panel_frame() if ArtRegistry != null else null
	if frame_tex != null:
		var sbt := StyleBoxTexture.new()
		sbt.texture = frame_tex
		sbt.texture_margin_left = 32.0
		sbt.texture_margin_top = 32.0
		sbt.texture_margin_right = 32.0
		sbt.texture_margin_bottom = 32.0
		sbt.content_margin_left = content_pad
		sbt.content_margin_right = content_pad
		sbt.content_margin_top = content_pad * 0.85
		sbt.content_margin_bottom = content_pad * 0.85
		sbt.modulate_color = Color(1.0, 1.0, 1.0, alpha)
		return sbt
	var fallback := make_box(Color(COL_PANEL_BG.r, COL_PANEL_BG.g, COL_PANEL_BG.b, alpha), COL_INK_BORDER, 2, 6, int(content_pad))
	return fallback

static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 6,
	pad: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad)
	sb.content_margin_right = float(pad)
	sb.content_margin_top = float(pad * 0.75)
	sb.content_margin_bottom = float(pad * 0.75)
	return sb

static func style_accent_button(btn: Button, bg: Color, hover_bg: Color, text_col: Color = Color("#FAF6EE")) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, bg.darkened(0.25), 2, 5, 7))
	btn.add_theme_stylebox_override("hover", make_box(hover_bg, bg.darkened(0.15), 2, 5, 7))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.15), bg.darkened(0.35), 2, 5, 7))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
