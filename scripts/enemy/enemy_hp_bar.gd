## Creates and updates the overhead ProgressBar for enemies.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")
const CROWN_PATH: String = "res://assets/sprites/ui/mini_boss_crown.png"
static var _crown_tex: Texture2D = null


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


static func set_mini_boss_badge(bar: ProgressBar, enabled: bool, badge_color: Color = Color(1.0, 0.85, 0.25, 1.0)) -> void:
	if not is_instance_valid(bar):
		return
	var badge := bar.get_node_or_null("MiniBossBadge") as TextureRect
	if not enabled:
		if is_instance_valid(badge):
			badge.queue_free()
		return
	if badge == null:
		badge = TextureRect.new()
		badge.name = "MiniBossBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.texture = _get_crown_texture()
		badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		badge.size = Vector2(8.0, 8.0)
		badge.position = Vector2(-9.0, -3.0)
		bar.add_child(badge)
	badge.modulate = badge_color


static func _get_crown_texture() -> Texture2D:
	if _crown_tex != null:
		return _crown_tex
	if ResourceLoader.exists(CROWN_PATH):
		var loaded := load(CROWN_PATH) as Texture2D
		if loaded != null:
			_crown_tex = loaded
			return _crown_tex
	var img := Image.load_from_file(ProjectSettings.globalize_path(CROWN_PATH))
	if img != null and not img.is_empty():
		_crown_tex = ImageTexture.create_from_image(img)
	return _crown_tex


static func update_statuses(bar: ProgressBar, active_statuses: Array[StatusProcData.StatusType]) -> void:
	if not is_instance_valid(bar):
		return
	var strip := bar.get_node_or_null("StatusStrip") as HBoxContainer
	if strip == null:
		strip = HBoxContainer.new()
		strip.name = "StatusStrip"
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_theme_constant_override("separation", 2)
		strip.position = Vector2(0.0, -5.0)
		strip.size = Vector2(bar.size.x, 4.0)
		bar.add_child(strip)

	for child in strip.get_children():
		child.queue_free()

	for st in active_statuses:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(3.0, 3.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var elem := StatusProcData.get_element_for_status(st)
		dot.color = ElementType.get_color(elem)
		strip.add_child(dot)
