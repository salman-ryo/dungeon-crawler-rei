## Facade routing enemy HP, Armor, and Status updates to EnemyBarManager (HDWorldOverlay)
## with a lightweight fallback ProgressBar if an enemy scene is launched standalone.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const EnemyBarManager = preload("res://ui/hud/health_bars/enemy_bar_manager.gd")
const EnemyOverheadBar = preload("res://ui/hud/health_bars/enemy_overhead_bar.gd")


static func create_or_get(parent: Node, offset: Vector2, size: Vector2, max_hp: int) -> Control:
	var mgr := EnemyBarManager.get_manager(parent)
	if mgr != null:
		return mgr.register_enemy(parent)
	if is_instance_valid(parent) and parent.is_in_group("bosses"):
		return null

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
		bg.set_border_width_all(1)
		bg.border_color = Color(0.0, 0.0, 0.0, 0.9)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.88, 0.22, 0.26, 1.0)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		parent.add_child(bar)
	bar.min_value = 0
	bar.max_value = max_hp
	bar.step = 1
	return bar


static func refresh_tier(_bar: Control, enemy: Node) -> void:
	var mgr := EnemyBarManager.get_manager(enemy)
	if mgr != null:
		mgr.refresh_enemy(enemy)


static func unregister_enemy(enemy: Node) -> void:
	if not is_instance_valid(enemy):
		return
	var mgr := EnemyBarManager.get_manager(enemy)
	if mgr != null:
		mgr.unregister_enemy_id(enemy.get_instance_id())


static func update_value(bar: Control, current_hp: int, max_hp: int) -> void:
	if not is_instance_valid(bar):
		return
	if bar is EnemyOverheadBar:
		(bar as EnemyOverheadBar).set_hp(current_hp, max_hp)
	elif bar is ProgressBar:
		var pb := bar as ProgressBar
		pb.max_value = max_hp
		pb.value = current_hp


static func update_armor(bar: Control, current_armor: int, max_armor: int) -> void:
	if is_instance_valid(bar) and bar is EnemyOverheadBar:
		(bar as EnemyOverheadBar).set_armor(current_armor, max_armor)


static func set_engaged(bar: Control, engaged: bool) -> void:
	if is_instance_valid(bar) and bar is EnemyOverheadBar:
		(bar as EnemyOverheadBar).set_engaged(engaged)


static func trigger_hit_flash(bar: Control, is_crit: bool = false) -> void:
	if is_instance_valid(bar) and bar is EnemyOverheadBar:
		(bar as EnemyOverheadBar).trigger_hit_flash(is_crit)


static func set_mini_boss_badge(_bar: Control, _enabled: bool, _badge_color: Color = Color(1.0, 0.85, 0.25, 1.0)) -> void:
	pass


static func update_statuses(bar: Control, active_statuses: Array[StatusProcData.StatusType]) -> void:
	if not is_instance_valid(bar):
		return
	if bar is EnemyOverheadBar:
		(bar as EnemyOverheadBar).set_statuses(active_statuses)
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
		dot.color = ElementType.get_color(StatusProcData.get_element_for_status(st))
		strip.add_child(dot)
