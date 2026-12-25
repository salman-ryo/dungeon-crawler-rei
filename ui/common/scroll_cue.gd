extends Label
## Subtle RPG scroll indicator ("▼ scroll" / "▲ ▼" / "▲ top") for invisible-scrollbar areas.
## Shows ONLY when hidden content overflows above/below so scrolling stays discoverable
## with zero ugly scrollbars and zero text overlap.

const SELF_SCRIPT := preload("res://ui/common/scroll_cue.gd")

var _target: Control = null
var _vbar: VScrollBar = null
var _t: float = 0.0
var _hide_when_idle: bool = true


static func attach_inline(row: HBoxContainer, scroll_source: Control) -> Label:
	var cue: Label = _create_base()
	cue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cue.custom_minimum_size = Vector2(38, 0)
	cue.set("_hide_when_idle", false)
	cue.modulate.a = 0.0
	row.add_child(cue)
	cue.call("_bind", scroll_source)
	return cue


static func attach_overlay(host: Control, scroll_source: Control, bottom_offset: float = 2.0, right_offset: float = 4.0) -> Label:
	var cue: Label = _create_base()
	cue.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cue.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cue.offset_left = -46.0
	cue.offset_top = -12.0 - bottom_offset
	cue.offset_right = -right_offset
	cue.offset_bottom = -bottom_offset
	cue.visible = false
	host.add_child(cue)
	cue.call("_bind", scroll_source)
	return cue


static func _create_base() -> Label:
	var cue: Label = SELF_SCRIPT.new()
	cue.name = "ScrollCue"
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cue.add_theme_font_size_override("font_size", 16)
	cue.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42, 0.9))
	cue.add_theme_color_override("font_outline_color", Color(0.04, 0.045, 0.08, 0.95))
	cue.add_theme_constant_override("outline_size", 2)
	return cue


func _bind(scroll_source: Control) -> void:
	_target = scroll_source
	if scroll_source is ScrollContainer:
		_vbar = (scroll_source as ScrollContainer).get_v_scroll_bar()
	elif scroll_source is RichTextLabel:
		_vbar = (scroll_source as RichTextLabel).get_v_scroll_bar()


func _process(delta: float) -> void:
	if not is_instance_valid(_vbar) or not is_instance_valid(_target) or not _target.is_visible_in_tree():
		if _hide_when_idle:
			visible = false
		else:
			modulate.a = 0.0
		return

	var scrollable_range: float = _vbar.max_value - _vbar.page
	if scrollable_range <= 1.5:
		if _hide_when_idle:
			visible = false
		else:
			modulate.a = 0.0
		return

	var can_up: bool = _vbar.value > 1.5
	var can_down: bool = _vbar.value < scrollable_range - 1.5
	if not can_up and not can_down:
		if _hide_when_idle:
			visible = false
		else:
			modulate.a = 0.0
		return

	visible = true
	if can_up and can_down:
		text = "▲ ▼"
	elif can_down:
		text = "▼ scroll"
	else:
		text = "▲ top"

	_t += delta * 4.0
	modulate.a = 0.58 + 0.38 * (0.5 + 0.5 * sin(_t))
