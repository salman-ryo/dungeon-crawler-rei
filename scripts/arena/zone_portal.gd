extends Area2D

const PlayerScript = preload("res://scripts/player/player.gd")
const DialogueUIScript = preload("res://scripts/ui/dialogue_ui.gd")
const ZoneBiomeDataScript = preload("res://resources/dungeon/zone_biome_data.gd")
const InteractPromptHelperScript = preload("res://scripts/ui/interact_prompt_helper.gd")

signal player_entered_portal(target_zone_path: String, target_spawn_name: String)

@export_file("*.tscn") var target_zone_path: String = ""
@export var target_spawn_name: String = "Default"
@export var required_flag: StringName = &""
@export_multiline var locked_message: String = "The portal is sealed. Speak with Sir Kidnot in the Town Square first."
@export var use_procedural_dungeon: bool = false
@export var procedural_zones: Array[ZoneBiomeDataScript] = []
@export var is_internal_portal: bool = false
@export var require_interact: bool = true
@export var interact_verb: String = "Teleport"

var _player_in_range: bool = false
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _prompt_base_y: float = -28.0
var _bob_time: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if require_interact:
		_ensure_prompt_ui()


func _process(delta: float) -> void:
	if not require_interact or not is_instance_valid(_prompt_panel):
		return
	var should_show: bool = _player_in_range and visible and monitoring and not _is_any_overlay_open()
	_prompt_panel.visible = should_show
	if should_show:
		_bob_time += delta * 4.5
		_prompt_panel.position.y = _prompt_base_y + sin(_bob_time) * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if not require_interact or not _player_in_range or not visible or not monitoring:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if _is_any_overlay_open():
		return
	if not _has_living_player_in_range():
		return
	get_viewport().set_input_as_handled()
	_activate_portal()


func _on_body_entered(body: Node2D) -> void:
	if not (body is PlayerScript) or (body as PlayerScript).is_dead():
		return
	_player_in_range = true
	if not require_interact:
		_activate_portal()


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerScript:
		_player_in_range = _has_living_player_in_range()


func _has_living_player_in_range() -> bool:
	for body in get_overlapping_bodies():
		if body is PlayerScript and not (body as PlayerScript).is_dead():
			return true
	return false


func _activate_portal() -> void:
	if not use_procedural_dungeon and not is_internal_portal and target_zone_path.is_empty():
		return
	if required_flag != &"" and not StoryFlags.has_flag(required_flag):
		var tree: SceneTree = get_tree()
		if tree != null:
			var dialogue_ui: DialogueUIScript = tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Dungeon Portal", locked_message)
		return
	if use_procedural_dungeon:
		_enter_procedural_dungeon()
		return
	print("Portal '%s' -> %s (spawn: %s)" % [name, target_zone_path, target_spawn_name])
	player_entered_portal.emit(target_zone_path, target_spawn_name)


func _ensure_prompt_ui() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPromptPanel"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.z_index = 20
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.17, 0.9)
	style.border_color = Color(0.84, 0.72, 0.42, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	_prompt_panel.add_theme_stylebox_override("panel", style)

	_prompt_label = Label.new()
	_prompt_label.text = InteractPromptHelperScript.get_prompt_text(interact_verb)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 8)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55, 1.0))
	_prompt_panel.add_child(_prompt_label)

	_prompt_panel.position = Vector2(-36, _prompt_base_y)
	_prompt_panel.visible = false
	_prompt_panel.resized.connect(_on_prompt_resized)
	add_child(_prompt_panel)


func _on_prompt_resized() -> void:
	if is_instance_valid(_prompt_panel):
		_prompt_panel.position.x = -_prompt_panel.size.x * 0.5


func _is_any_overlay_open() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for grp in [&"dialogue_ui", &"zone_select_ui"]:
		var node: Node = tree.get_first_node_in_group(grp)
		if is_instance_valid(node) and node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _enter_procedural_dungeon() -> void:
	for z in procedural_zones:
		DungeonManager.register_zone(z)
	var unlocked: Array[ZoneBiomeDataScript] = DungeonManager.get_unlocked_zones()
	if unlocked.is_empty():
		push_warning("ZonePortal: No unlocked procedural zones registered.")
		return
	if unlocked.size() == 1:
		DungeonManager.enter_zone_from_town(unlocked[0])
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		var select_ui: Node = tree.get_first_node_in_group(&"zone_select_ui")
		if is_instance_valid(select_ui) and select_ui.has_method("open_for_zones"):
			select_ui.call("open_for_zones", unlocked)
			return
	DungeonManager.enter_zone_from_town(unlocked[0])
