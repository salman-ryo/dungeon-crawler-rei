extends RefCounted
class_name PlayerMenuTheme
## Shared cohesive pixel-art Theme factory for PlayerMenuUI and all registered tabs.
## Uses invisible zero-width scrollbars (full mousewheel/drag scrolling preserved)
## paired with ScrollCue indicators for a clean, overlap-free RPG UI.

const COLOR_PANEL_BG := Color(0.085, 0.095, 0.14, 0.97)
const COLOR_PANEL_BORDER := Color(0.38, 0.42, 0.56, 1.0)
const COLOR_SUBPANEL_BG := Color(0.06, 0.068, 0.105, 0.96)
const COLOR_SUBPANEL_BORDER := Color(0.24, 0.27, 0.38, 1.0)
const COLOR_HEADER_DIVIDER := Color(0.26, 0.29, 0.42, 1.0)

const COLOR_ACCENT_GOLD := Color(0.98, 0.84, 0.42, 1.0)
const COLOR_ACCENT_GOLD_DIM := Color(0.76, 0.64, 0.34, 1.0)
const COLOR_GOLD_GLOW_BORDER := Color(1.0, 0.86, 0.40, 1.0)
const COLOR_GOLD_GLOW_SHADOW := Color(1.0, 0.80, 0.24, 0.40)
const COLOR_TEXT_PRIMARY := Color(0.92, 0.94, 0.98, 1.0)
const COLOR_TEXT_SECONDARY := Color(0.72, 0.77, 0.88, 1.0)
const COLOR_TEXT_MUTED := Color(0.55, 0.6, 0.72, 1.0)

const COLOR_BTN_BG := Color(0.11, 0.125, 0.19, 1.0)
const COLOR_BTN_BG_HOVER := Color(0.20, 0.175, 0.12, 1.0)
const COLOR_BTN_BG_PRESSED := Color(0.14, 0.12, 0.085, 1.0)
const COLOR_BTN_BG_DISABLED := Color(0.08, 0.085, 0.125, 0.8)
const COLOR_BTN_BORDER := Color(0.32, 0.35, 0.46, 1.0)
const COLOR_BTN_BORDER_HOVER := COLOR_GOLD_GLOW_BORDER
const COLOR_BTN_BORDER_DISABLED := Color(0.2, 0.22, 0.3, 0.75)

# Standardized HD UI Typography Tokens (1920x1080)
const FONT_TITLE: int = 44
const FONT_HEADING: int = 34
const FONT_BODY: int = 26
const FONT_SMALL: int = 22
const FONT_TINY: int = 18
const CUSTOM_FONT_PATH: String = "res://assets/fonts/pixel_font.ttf"

# Universal Screen Safe Margins (1920x1080 HD UI)
const SAFE_MARGIN_BOTTOM: float = 84.0
const SAFE_MARGIN_TOP: float = 36.0
const SAFE_MARGIN_SIDE: float = 40.0


static func apply_bottom_safe_margin(ctrl: Control, height: float, bottom_margin: float = SAFE_MARGIN_BOTTOM) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.offset_bottom = -bottom_margin
	ctrl.offset_top = -(bottom_margin + height)


static func apply_bottom_right_safe_margin(ctrl: Control, size: Vector2, bottom_margin: float = SAFE_MARGIN_BOTTOM, right_margin: float = SAFE_MARGIN_SIDE) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.offset_right = -right_margin
	ctrl.offset_left = -(right_margin + size.x)
	ctrl.offset_bottom = -bottom_margin
	ctrl.offset_top = -(bottom_margin + size.y)

static var _cached_theme: Theme = null
static var _empty_icon: ImageTexture = null
static var _cached_font: Font = null
static var _font_checked: bool = false


static func get_font() -> Font:
	if not _font_checked:
		_font_checked = true
		if ResourceLoader.exists(CUSTOM_FONT_PATH):
			var loaded := load(CUSTOM_FONT_PATH)
			if loaded is Font:
				_cached_font = loaded as Font
	return _cached_font


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	_cached_theme = _build_theme()
	return _cached_theme


static func make_panel_style(
	bg_color: Color = COLOR_SUBPANEL_BG,
	border_color: Color = COLOR_SUBPANEL_BORDER,
	border_width: int = 2,
	corner_radius: int = 4
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_color
	s.border_color = border_color
	s.border_width_left = border_width
	s.border_width_top = border_width
	s.border_width_right = border_width
	s.border_width_bottom = border_width
	s.corner_radius_top_left = corner_radius
	s.corner_radius_top_right = corner_radius
	s.corner_radius_bottom_right = corner_radius
	s.corner_radius_bottom_left = corner_radius
	return s


static func make_glow_style(
	bg_color: Color = COLOR_BTN_BG_HOVER,
	border_color: Color = COLOR_GOLD_GLOW_BORDER,
	glow_color: Color = COLOR_GOLD_GLOW_SHADOW,
	border_width: int = 2,
	corner_radius: int = 6,
	glow_size: int = 6
) -> StyleBoxFlat:
	var s := make_panel_style(bg_color, border_color, border_width, corner_radius)
	s.shadow_color = glow_color
	s.shadow_size = glow_size
	s.shadow_offset = Vector2.ZERO
	return s


static func make_modal_panel_style(
	border_color: Color = COLOR_ACCENT_GOLD_DIM,
	corner_radius: int = 8
) -> StyleBoxFlat:
	return make_glow_style(
		Color(0.065, 0.08, 0.14, 0.97),
		border_color,
		Color(0.0, 0.0, 0.0, 0.55),
		2,
		corner_radius,
		14
	)


static func make_button_style(
	bg_color: Color,
	border_color: Color,
	pad_h: int = 16,
	pad_v: int = 8,
	corner_radius: int = 6,
	glow_color: Color = Color(0.0, 0.0, 0.0, 0.0),
	glow_size: int = 0
) -> StyleBoxFlat:
	var s := make_panel_style(bg_color, border_color, 2, corner_radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	if glow_size > 0 and glow_color.a > 0.0:
		s.shadow_color = glow_color
		s.shadow_size = glow_size
		s.shadow_offset = Vector2.ZERO
	return s


static func apply_button_styles(
	btn: Button,
	normal_bg: Color = COLOR_BTN_BG,
	normal_border: Color = COLOR_BTN_BORDER,
	hover_bg: Color = COLOR_BTN_BG_HOVER,
	hover_border: Color = COLOR_BTN_BORDER_HOVER,
	pressed_bg: Color = COLOR_BTN_BG_PRESSED,
	pad_h: int = 16,
	pad_v: int = 8,
	allow_focus: bool = false
) -> void:
	btn.focus_mode = Control.FOCUS_ALL if allow_focus else Control.FOCUS_NONE
	var hover_style := make_button_style(hover_bg, hover_border, pad_h, pad_v, 6, COLOR_GOLD_GLOW_SHADOW, 6)
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, normal_border, pad_h, pad_v, 6))
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, hover_border, pad_h, pad_v, 6))
	btn.add_theme_stylebox_override("disabled", make_button_style(COLOR_BTN_BG_DISABLED, COLOR_BTN_BORDER_DISABLED, pad_h, pad_v, 6))
	btn.add_theme_stylebox_override("focus", hover_style if allow_focus else StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.78, 1.0))
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT_GOLD)


static func apply_selectable_button_styles(
	btn: Button,
	pad_h: int = 22,
	pad_v: int = 12,
	normal_bg: Color = COLOR_BTN_BG,
	normal_border: Color = COLOR_BTN_BORDER
) -> void:
	apply_button_styles(
		btn,
		normal_bg,
		normal_border,
		COLOR_BTN_BG_HOVER,
		COLOR_GOLD_GLOW_BORDER,
		COLOR_BTN_BG_PRESSED,
		pad_h,
		pad_v,
		true
	)


static func _get_empty_icon() -> ImageTexture:
	if _empty_icon == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_empty_icon = ImageTexture.create_from_image(img)
	return _empty_icon


static func _build_theme() -> Theme:
	var theme := Theme.new()
	var empty_box := StyleBoxEmpty.new()
	empty_box.content_margin_left = 0
	empty_box.content_margin_right = 0
	empty_box.content_margin_top = 0
	empty_box.content_margin_bottom = 0
	var empty_icon := _get_empty_icon()

	# --- Buttons ---
	var focus_glow := make_button_style(COLOR_BTN_BG_HOVER, COLOR_GOLD_GLOW_BORDER, 16, 8, 6, COLOR_GOLD_GLOW_SHADOW, 6)
	theme.set_stylebox("normal", "Button", make_button_style(COLOR_BTN_BG, COLOR_BTN_BORDER, 16, 8, 6))
	theme.set_stylebox("hover", "Button", focus_glow)
	theme.set_stylebox("pressed", "Button", make_button_style(COLOR_BTN_BG_PRESSED, COLOR_ACCENT_GOLD_DIM, 16, 8, 6))
	theme.set_stylebox("disabled", "Button", make_button_style(COLOR_BTN_BG_DISABLED, COLOR_BTN_BORDER_DISABLED, 16, 8, 6))
	theme.set_stylebox("focus", "Button", focus_glow)
	theme.set_color("font_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.78, 1.0))
	theme.set_color("font_focus_color", "Button", Color(1.0, 0.96, 0.78, 1.0))
	theme.set_color("font_pressed_color", "Button", COLOR_ACCENT_GOLD)
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.58, 0.8))

	# --- Labels ---
	theme.set_color("font_color", "Label", COLOR_TEXT_PRIMARY)

	# --- Invisible Zero-Width ScrollBars (scroll with mousewheel/drag, zero overlap!) ---
	for sb_type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", sb_type, empty_box)
		theme.set_stylebox("scroll_focus", sb_type, empty_box)
		theme.set_stylebox("grabber", sb_type, empty_box)
		theme.set_stylebox("grabber_highlight", sb_type, empty_box)
		theme.set_stylebox("grabber_pressed", sb_type, empty_box)
		theme.set_icon("increment", sb_type, empty_icon)
		theme.set_icon("increment_highlight", sb_type, empty_icon)
		theme.set_icon("increment_pressed", sb_type, empty_icon)
		theme.set_icon("decrement", sb_type, empty_icon)
		theme.set_icon("decrement_highlight", sb_type, empty_icon)
		theme.set_icon("decrement_pressed", sb_type, empty_icon)

	# --- Tooltip Panel ---
	var tooltip_panel := make_panel_style(Color(0.05, 0.06, 0.1, 0.96), Color(0.55, 0.58, 0.72, 1.0), 2, 4)
	tooltip_panel.content_margin_left = 12
	tooltip_panel.content_margin_right = 12
	tooltip_panel.content_margin_top = 8
	tooltip_panel.content_margin_bottom = 8
	theme.set_stylebox("panel", "TooltipPanel", tooltip_panel)
	theme.set_color("font_color", "TooltipLabel", COLOR_TEXT_PRIMARY)
	theme.set_font_size("font_size", "TooltipLabel", FONT_SMALL)
	var custom_font := get_font()
	if custom_font != null:
		theme.default_font = custom_font

	# --- RichTextLabel ---
	theme.set_color("default_color", "RichTextLabel", COLOR_TEXT_PRIMARY)
	theme.set_stylebox("focus", "RichTextLabel", empty_box)

	return theme
