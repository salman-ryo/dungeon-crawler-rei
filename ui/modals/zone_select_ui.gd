extends Control
class_name ZoneSelectUI
## Spacious Teleportation Circle zone selector allowing travel to Floor 1 of any unlocked Zone.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const PlayerScript = preload("res://entities/player/player.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")

@onready var panel: PanelContainer = $CenterContainer/Panel
@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/HeaderBox/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/Panel/Margin/VBox/HeaderBox/SubtitleLabel
@onready var list_box: VBoxContainer = $CenterContainer/Panel/Margin/VBox/ZoneList
@onready var cancel_button: Button = $CenterContainer/Panel/Margin/VBox/CancelButton

var _player: PlayerScript = null
var _source_circle: Node2D = null
var _just_opened_frame: bool = false


func _ready() -> void:
	add_to_group(&"zone_select_ui")
	visible = false
	theme = MenuThemeScript.get_theme()
	if is_instance_valid(panel):
		panel.add_theme_stylebox_override("panel", MenuThemeScript.make_modal_panel_style())
	MenuThemeScript.apply_selectable_button_styles(cancel_button, 24, 10)
	cancel_button.pressed.connect(close)


func bind_player(p: PlayerScript) -> void:
	_player = p


func is_open() -> bool:
	return visible


func open_for_zones(zones: Array[ZoneBiomeDataScript], source_circle: Node2D = null) -> void:
	_source_circle = source_circle
	for child in list_box.get_children():
		list_box.remove_child(child)
		child.queue_free()

	var nav_controls: Array[Control] = []
	for z in zones:
		var btn := Button.new()
		btn.text = "Zone %d: %s   —   Floor 1" % [z.zone_order, z.display_name]
		btn.custom_minimum_size = Vector2(0, 62)
		btn.add_theme_font_size_override("font_size", 24)
		MenuThemeScript.apply_selectable_button_styles(btn, 24, 14)
		btn.mouse_entered.connect(btn.grab_focus)
		btn.pressed.connect(_on_zone_chosen.bind(z))
		list_box.add_child(btn)
		nav_controls.append(btn)

	nav_controls.append(cancel_button)
	UINav.wire_vertical_list(nav_controls, true)

	visible = true
	_just_opened_frame = true
	call_deferred("_clear_just_opened")
	if is_instance_valid(_player):
		_player.set_input_enabled(false)
	UINav.focus_first(nav_controls)


func _clear_just_opened() -> void:
	_just_opened_frame = false


func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_source_circle) and _source_circle.has_method("set_engaged"):
		_source_circle.call("set_engaged", false)
	_source_circle = null
	if is_instance_valid(_player) and not _player.is_dead() and not DungeonManager.is_warping:
		_player.set_input_enabled(true)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _just_opened_frame:
		return
	if UINav.is_cancel(event):
		close()
		get_viewport().set_input_as_handled()


func _on_zone_chosen(zone: ZoneBiomeDataScript) -> void:
	if DungeonManager.is_warping:
		return
	DungeonManager.is_warping = true
	visible = false

	var circle_node: Node2D = _source_circle if is_instance_valid(_source_circle) else null
	_source_circle = null
	if is_instance_valid(_player):
		_player.set_input_enabled(false)

	var tree := get_tree()
	var main_node := tree.current_scene if tree != null else null
	var focus_pos: Vector2 = circle_node.global_position if is_instance_valid(circle_node) else (_player.global_position if is_instance_valid(_player) else Vector2.ZERO)

	if is_instance_valid(circle_node):
		await TeleportWarpVFX.play_circle_departure(_player, circle_node)
		if is_instance_valid(circle_node) and circle_node.has_method("set_engaged"):
			circle_node.call("set_engaged", false)
	else:
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"teleport_spawn")

	if not is_inside_tree():
		DungeonManager.clear_warp_state()
		return

	var center_uv := Vector2(0.5, 0.5)
	if is_instance_valid(main_node) and main_node.has_method("world_to_hd_uv"):
		center_uv = main_node.call("world_to_hd_uv", focus_pos)
	DungeonManager.pending_warp_style = TeleportWarpVFX.WarpStyle.CIRCLE
	DungeonManager.pending_warp_screen_uv = center_uv
	DungeonManager.enter_zone_from_town(zone)
