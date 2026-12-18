extends Resource
class_name DialogueNode
## Single step in a branching NPC conversation.

const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const DialogueGiftScript = preload("res://entities/npc/dialogue/dialogue_gift.gd")

@export var node_id: StringName = &"start"
@export_multiline var text: String = ""
@export var speaker_override: String = ""
@export var portrait_override: Texture2D
@export var next_node_id: StringName = &""
@export var choices: Array[DialogueChoiceScript] = []
@export var gifts: Array[DialogueGiftScript] = []
@export var sets_flag: StringName = &""
