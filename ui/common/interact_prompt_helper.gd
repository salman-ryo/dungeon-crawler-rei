extends RefCounted
class_name InteractPromptHelper
## Shared helper for formatting world-space interact prompts from the `interact` InputMap action.


const DEFAULT_BG_COLOR := Color(0.05, 0.08, 0.2, 0.94)
const DEFAULT_BORDER_COLOR := Color(0.92, 0.82, 0.52, 1.0)
const DEFAULT_TEXT_COLOR := Color(1.0, 0.95, 0.78, 1.0)


static func get_interact_key_label() -> String:
	if InputMap.has_action(&"interact"):
		for ev in InputMap.action_get_events(&"interact"):
			if ev is InputEventKey:
				var key_ev := ev as InputEventKey
				var label: String = key_ev.as_text_physical_keycode()
				if label.is_empty():
					label = OS.get_keycode_string(key_ev.keycode)
				if not label.is_empty():
					return label
	return "G"


static func get_prompt_text(verb: String = "Interact") -> String:
	return "[%s] %s" % [get_interact_key_label(), verb]


static func update_hd_prompt(
	anchor: Node2D,
	world_offset: Vector2,
	text: String,
	visible_flag: bool,
	bg_color: Color = DEFAULT_BG_COLOR,
	border_color: Color = DEFAULT_BORDER_COLOR,
	text_color: Color = DEFAULT_TEXT_COLOR
) -> void:
	if not is_instance_valid(anchor):
		return
	var meta_key := &"__hd_prompt_node"
	var pill: PanelContainer = (anchor.get_meta(meta_key) if anchor.has_meta(meta_key) else null) as PanelContainer
	if not visible_flag:
		if is_instance_valid(pill):
			pill.visible = false
		return

	var tree := anchor.get_tree()
	var main_node := tree.current_scene if tree != null else null
	if main_node == null or not main_node.has_method("get_hd_world_overlay") or not main_node.has_method("world_to_hd_screen"):
		return
	var overlay := main_node.call("get_hd_world_overlay") as CanvasLayer
	if not is_instance_valid(overlay):
		return

	if not is_instance_valid(pill):
		pill = PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.z_index = 15
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg_color
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.border_color = border_color
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_right = 4
		sb.corner_radius_bottom_left = 4
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		pill.add_theme_stylebox_override("panel", sb)

		var lbl := Label.new()
		lbl.name = "Label"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_color_override("font_color", text_color)
		lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		lbl.add_theme_constant_override("outline_size", 4)
		pill.add_child(lbl)

		overlay.add_child(pill)
		anchor.set_meta(meta_key, pill)
		var pill_id: int = pill.get_instance_id()
		anchor.tree_exiting.connect(func() -> void:
			var p := instance_from_id(pill_id) as Node
			if is_instance_valid(p):
				p.queue_free()
		)
	else:
		var sb := pill.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.bg_color = bg_color
			sb.border_color = border_color

	var label_node := pill.get_node_or_null("Label") as Label
	if is_instance_valid(label_node):
		label_node.text = text
		label_node.add_theme_color_override("font_color", text_color)
	pill.visible = true
	var hd_pos: Vector2 = main_node.call("world_to_hd_screen", anchor.global_position + world_offset)
	pill.position = hd_pos - Vector2(pill.size.x * 0.5, pill.size.y)
