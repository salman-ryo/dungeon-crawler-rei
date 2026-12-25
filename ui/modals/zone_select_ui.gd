extends Control
class_name ZoneSelectUI
## Spacious Teleportation Circle zone selector allowing travel to Floor 1 of any unlocked Zone.

const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const PlayerScript = preload("res://entities/player/player.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

@onready var panel: PanelContainer = $CenterContainer/Panel
@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/HeaderBox/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/Panel/Margin/VBox/HeaderBox/SubtitleLabel
@onready var list_box: VBoxContainer = $CenterContainer/Panel/Margin/VBox/ZoneList
@onready var cancel_button: Button = $CenterContainer/Panel/Margin/VBox/CancelButton

var _player: PlayerScript = null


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


func open_for_zones(zones: Array[ZoneBiomeDataScript]) -> void:
	for child in list_box.get_children():
		child.queue_free()

	for z in zones:
		var btn := Button.new()
		btn.text = "Zone %d: %s   —   Floor 1" % [z.zone_order, z.display_name]
		btn.custom_minimum_size = Vector2(0, 62)
		btn.add_theme_font_size_override("font_size", 24)
		MenuThemeScript.apply_selectable_button_styles(btn, 24, 14)
		btn.mouse_entered.connect(btn.grab_focus)
		btn.pressed.connect(_on_zone_chosen.bind(z))
		list_box.add_child(btn)

	visible = true
	if is_instance_valid(_player):
		_player.set_input_enabled(false)
	if list_box.get_child_count() > 0:
		var first_btn := list_box.get_child(0) as Control
		if first_btn != null:
			first_btn.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_player) and not _player.is_dead():
		_player.set_input_enabled(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_zone_chosen(zone: ZoneBiomeDataScript) -> void:
	visible = false
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")
	DungeonManager.enter_zone_from_town(zone)
