extends Node2D
class_name FloatingDamageNumber
## Lightweight pixel-art damage popup colored by ElementType with crit/weak/resist styling.

const ElementType = preload("res://combat/element_type.gd")
const DamageResult = preload("res://combat/damage_result.gd")


static func spawn(parent: Node, world_pos: Vector2, result: DamageResult) -> void:
	if not is_instance_valid(parent) or result == null:
		return
	var tree := parent.get_tree()
	var sm := tree.root.get_node_or_null("SettingsManager") if (tree != null and tree.root != null) else null
	if sm != null and not bool(sm.call("get_value", "gameplay", "damage_numbers", true)):
		return
	var text: String = ""
	if result.effectiveness == DamageResult.Effectiveness.IMMUNE:
		text = "IMMUNE"
	else:
		text = str(result.total_damage)
		if result.effectiveness == DamageResult.Effectiveness.WEAK:
			text += "!"

	var color: Color = ElementType.get_color(result.primary_element)
	if result.effectiveness == DamageResult.Effectiveness.RESISTED:
		color = color.darkened(0.28)
	elif result.effectiveness == DamageResult.Effectiveness.IMMUNE:
		color = Color(0.7, 0.72, 0.78, 1.0)

	var main_node := tree.current_scene if tree != null else null
	var hd_overlay: CanvasLayer = null
	var use_hd: bool = false
	if main_node != null and main_node.has_method("get_hd_world_overlay") and main_node.has_method("world_to_hd_screen"):
		hd_overlay = main_node.call("get_hd_world_overlay") as CanvasLayer
		use_hd = is_instance_valid(hd_overlay)

	var popup := new()
	if use_hd:
		var hd_pos: Vector2 = main_node.call("world_to_hd_screen", world_pos + Vector2(randf_range(-6.0, 6.0), -18.0))
		popup.position = hd_pos
	else:
		popup.global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -18.0)
	popup.z_index = 20

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_hd:
		var hd_font_size: int = 32 if result.was_crit else 24
		if result.effectiveness == DamageResult.Effectiveness.RESISTED:
			hd_font_size = 20
		lbl.add_theme_font_size_override("font_size", hd_font_size)
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
		lbl.add_theme_constant_override("outline_size", 5)
		lbl.position = Vector2(-80.0, -24.0)
		lbl.size = Vector2(160.0, 48.0)
	else:
		var font_size: int = 10 if result.was_crit else 8
		if result.effectiveness == DamageResult.Effectiveness.RESISTED:
			font_size = 7
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.position = Vector2(-20.0, -8.0)
		lbl.size = Vector2(40.0, 16.0)
	lbl.add_theme_color_override("font_color", color)
	popup.add_child(lbl)

	if result.was_crit:
		popup.scale = Vector2(1.25, 1.25)

	if use_hd:
		hd_overlay.add_child(popup)
	else:
		parent.add_child(popup)

	var rise_dist: float = 64.0 if use_hd else 16.0
	var popup_id: int = popup.get_instance_id()
	var tween := popup.create_tween()
	tween.tween_property(popup, "position:y", popup.position.y - rise_dist, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(popup, "modulate:a", 0.0, 0.55).set_delay(0.18)
	tween.tween_callback(func() -> void:
		var node := instance_from_id(popup_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)
