## Creates and updates the overhead ProgressBar for enemies.


static func create_or_get(parent: Node, offset: Vector2, size: Vector2, max_hp: int) -> ProgressBar:
	var bar := parent.get_node_or_null("HPBar") as ProgressBar
	if bar == null:
		bar = ProgressBar.new()
		bar.name = "HPBar"
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.z_index = 1
		bar.position = offset
		bar.size = size

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.12, 0.1, 0.16, 0.9)
		bg.border_width_left = 1
		bg.border_width_top = 1
		bg.border_width_right = 1
		bg.border_width_bottom = 1
		bg.border_color = Color(0.0, 0.0, 0.0, 0.9)

		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.88, 0.22, 0.26, 1.0)
		fill.set_content_margin_all(0)

		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		parent.add_child(bar)

	bar.min_value = 0
	bar.max_value = max_hp
	bar.step = 1
	return bar


static func update_value(bar: ProgressBar, current_hp: int, max_hp: int) -> void:
	if is_instance_valid(bar):
		bar.max_value = max_hp
		bar.value = current_hp
