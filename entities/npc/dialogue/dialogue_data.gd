extends Resource
class_name DialogueData
## Complete branching dialogue tree for an NPC or interaction.

const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")

@export var speaker_name: String = "Villager"
@export var portrait: Texture2D
@export var bgm_id: StringName = &""
@export var talk_sfx_id: StringName = &"npc_talk"
@export var start_node_id: StringName = &"start"
@export var nodes: Array[DialogueNodeScript] = []


func get_node_by_id(target_id: StringName) -> DialogueNodeScript:
	for node in nodes:
		if node != null and node.node_id == target_id:
			return node
	return null
