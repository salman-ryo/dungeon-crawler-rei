extends Area2D

const PlayerScript = preload("res://scripts/player/player.gd")
const DialogueUIScript = preload("res://scripts/ui/dialogue_ui.gd")

signal player_entered_portal(target_zone_path: String, target_spawn_name: String)

@export_file("*.tscn") var target_zone_path: String = ""
@export var target_spawn_name: String = "Default"
@export var required_flag: StringName = &""
@export_multiline var locked_message: String = "The portal is sealed. Speak with Sir Kidnot in the Town Square first."


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is PlayerScript) or (body as PlayerScript).is_dead() or target_zone_path.is_empty():
		return
	if required_flag != &"" and not StoryFlags.has_flag(required_flag):
		var tree: SceneTree = get_tree()
		if tree != null:
			var dialogue_ui: DialogueUIScript = tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Dungeon Portal", locked_message)
		return
	print("Portal '%s' -> %s (spawn: %s)" % [name, target_zone_path, target_spawn_name])
	player_entered_portal.emit(target_zone_path, target_spawn_name)
