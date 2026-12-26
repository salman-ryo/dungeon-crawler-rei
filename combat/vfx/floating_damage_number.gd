extends Node2D
class_name FloatingDamageNumber
## Lightweight pixel-art damage popup colored by ElementType with crit/weak/resist styling,
## plus distinct modern-RPG crimson arc popups for damage taken by the player.

const ElementType = preload("res://combat/element_type.gd")
const DamageResult = preload("res://combat/damage_result.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")


static func _are_damage_numbers_enabled(tree: SceneTree) -> bool:
	var sm := tree.root.get_node_or_null("SettingsManager") if (tree != null and tree.root != null) else null
	if sm != null and not bool(sm.call("get_value", "gameplay", "damage_numbers", true)):
		return false
	return true


static func _resolve_hd_context(tree: SceneTree) -> Dictionary:
	var main_node := tree.current_scene if tree != null else null
	var hd_overlay: CanvasLayer = null
	var use_hd: bool = false
	if main_node != null and main_node.has_method("get_hd_world_overlay") and main_node.has_method("world_to_hd_screen"):
		hd_overlay = main_node.call("get_hd_world_overlay") as CanvasLayer
		use_hd = is_instance_valid(hd_overlay)
	return {"main": main_node, "overlay": hd_overlay, "use_hd": use_hd}


static func spawn(parent: Node, world_pos: Vector2, result: DamageResult) -> void:
	if not is_instance_valid(parent) or result == null:
		return
	var tree := parent.get_tree()
	if not _are_damage_numbers_enabled(tree):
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

	var ctx := _resolve_hd_context(tree)
	var use_hd: bool = bool(ctx["use_hd"])
	var main_node: Node = ctx["main"] as Node
	var hd_overlay: CanvasLayer = ctx["overlay"] as CanvasLayer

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


static func spawn_player_damage(
	parent: Node,
	world_pos: Vector2,
	amount: int,
	packet: DamagePacket = null,
	max_hp: int = 100,
	was_blocked: bool = false
) -> void:
	if not is_instance_valid(parent) or amount <= 0:
		return
	var tree := parent.get_tree()
	if not _are_damage_numbers_enabled(tree):
		return

	var is_dot: bool = packet != null and packet.is_dot
	var is_heavy: bool = not is_dot and max_hp > 0 and float(amount) >= float(max_hp) * 0.22
	var elem: ElementType.Element = packet.primary_element if packet != null else ElementType.Element.PHYSICAL

	var text: String = "-%d" % amount
	if is_heavy:
		text += "!"
	elif was_blocked:
		text += " (BLK)"

	# Distinct modern-RPG crimson/ruby incoming damage palette (blended subtly for elemental hits).
	var base_red := Color(1.0, 0.22, 0.24, 1.0)
	if is_heavy:
		base_red = Color(1.0, 0.14, 0.30, 1.0)
	elif is_dot:
		base_red = Color(0.95, 0.34, 0.30, 0.95)
	if elem != ElementType.Element.PHYSICAL:
		base_red = base_red.lerp(ElementType.get_color(elem), 0.28)
	if was_blocked:
		base_red = Color(0.88, 0.48, 0.38, 1.0)

	var ctx := _resolve_hd_context(tree)
	var use_hd: bool = bool(ctx["use_hd"])
	var main_node: Node = ctx["main"] as Node
	var hd_overlay: CanvasLayer = ctx["overlay"] as CanvasLayer

	var popup := new()
	var jitter := Vector2(randf_range(-5.0, 5.0), -20.0)
	if use_hd:
		popup.position = main_node.call("world_to_hd_screen", world_pos + jitter)
	else:
		popup.global_position = world_pos + jitter
	popup.z_index = 24

	# Subtle dark drop-shadow + bold crimson-black outline for crisp modern ARPG readability.
	var font_sz: int = 26
	var outline_sz: int = 6
	var box_w: float = 180.0
	var box_h: float = 52.0
	if use_hd:
		font_sz = 34 if is_heavy else (22 if is_dot else 27)
		outline_sz = 7 if is_heavy else 6
	else:
		font_sz = 11 if is_heavy else (7 if is_dot else 9)
		outline_sz = 3
		box_w = 60.0
		box_h = 20.0

	var shadow_lbl := Label.new()
	shadow_lbl.text = text
	shadow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shadow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow_lbl.add_theme_font_size_override("font_size", font_sz)
	shadow_lbl.add_theme_color_override("font_color", Color(0.08, 0.0, 0.02, 0.72))
	shadow_lbl.position = Vector2(-box_w * 0.5 + (3.0 if use_hd else 1.0), -box_h * 0.5 + (3.0 if use_hd else 1.0))
	shadow_lbl.size = Vector2(box_w, box_h)
	popup.add_child(shadow_lbl)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", base_red)
	lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.01, 0.03, 0.98))
	lbl.add_theme_constant_override("outline_size", outline_sz)
	lbl.position = Vector2(-box_w * 0.5, -box_h * 0.5)
	lbl.size = Vector2(box_w, box_h)
	popup.add_child(lbl)

	if use_hd:
		hd_overlay.add_child(popup)
	else:
		parent.add_child(popup)

	# Punchy scale pop + directional arc trajectory (distinct from straight-rising enemy numbers).
	var kb_x: float = 0.0
	if packet != null and absf(packet.knockback_dir.x) > 0.15:
		kb_x = signf(packet.knockback_dir.x)
	else:
		kb_x = -1.0 if randf() < 0.5 else 1.0

	var start_pos: Vector2 = popup.position
	var arc_x: float = kb_x * (randf_range(34.0, 56.0) if use_hd else randf_range(9.0, 14.0))
	var peak_y: float = -(48.0 if use_hd else 13.0) if not is_dot else -(32.0 if use_hd else 9.0)
	var drop_y: float = -(18.0 if use_hd else 5.0) if not is_dot else -(22.0 if use_hd else 6.0)

	var peak_scale: float = 1.48 if is_heavy else (1.15 if is_dot else 1.32)
	popup.scale = Vector2(peak_scale, peak_scale)

	var popup_id: int = popup.get_instance_id()
	var motion_tw := popup.create_tween()
	motion_tw.tween_property(popup, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion_tw.parallel().tween_property(popup, "position:x", start_pos.x + arc_x, 0.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion_tw.parallel().tween_property(popup, "modulate:a", 0.0, 0.34).set_delay(0.32)

	var arc_tw := popup.create_tween()
	arc_tw.tween_property(popup, "position:y", start_pos.y + peak_y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arc_tw.tween_property(popup, "position:y", start_pos.y + drop_y, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	arc_tw.tween_callback(func() -> void:
		var node := instance_from_id(popup_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


static func spawn_player_callout(parent: Node, world_pos: Vector2, text: String, color: Color) -> void:
	if not is_instance_valid(parent) or text.is_empty():
		return
	var tree := parent.get_tree()
	if not _are_damage_numbers_enabled(tree):
		return
	var ctx := _resolve_hd_context(tree)
	var use_hd: bool = bool(ctx["use_hd"])
	var main_node: Node = ctx["main"] as Node
	var hd_overlay: CanvasLayer = ctx["overlay"] as CanvasLayer

	var popup := new()
	var spawn_pt := world_pos + Vector2(0.0, -24.0)
	popup.position = main_node.call("world_to_hd_screen", spawn_pt) if use_hd else spawn_pt
	if not use_hd:
		popup.global_position = spawn_pt
	popup.z_index = 23

	var font_sz: int = 22 if use_hd else 8
	var outline_sz: int = 5 if use_hd else 2
	var box_w: float = 180.0 if use_hd else 60.0
	var box_h: float = 40.0 if use_hd else 16.0

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.96))
	lbl.add_theme_constant_override("outline_size", outline_sz)
	lbl.position = Vector2(-box_w * 0.5, -box_h * 0.5)
	lbl.size = Vector2(box_w, box_h)
	popup.add_child(lbl)

	if use_hd:
		hd_overlay.add_child(popup)
	else:
		parent.add_child(popup)

	popup.scale = Vector2(1.18, 1.18)
	var rise_dist: float = 44.0 if use_hd else 12.0
	var popup_id: int = popup.get_instance_id()
	var tw := popup.create_tween()
	tw.tween_property(popup, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(popup, "position:y", popup.position.y - rise_dist, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(popup, "modulate:a", 0.0, 0.32).set_delay(0.18)
	tw.tween_callback(func() -> void:
		var node := instance_from_id(popup_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)
