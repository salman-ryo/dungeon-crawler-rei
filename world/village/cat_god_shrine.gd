extends StaticBody2D
class_name CatGodShrine
## Interactive Cat God Statue that offers a Pray / Ignore choice when the player
## is nearby and triggers a spotlight blessing cinematic that restores full HP & MP.

const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const DialogueUIScript = preload("res://ui/modals/dialogue_ui.gd")
const ShrineCinematicOverlayScript = preload("res://ui/overlays/shrine_cinematic_overlay.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

@export var prompt_text: String = ""
@export var object_id: StringName = &"cat_god_shrine"
@export var shrine_dialogue: DialogueDataScript
@export var shrine_title: String = "CAT GOD STATUE"
@export var shrine_subtitle: String = "Shrine of Mystic Restoration"
@export_multiline var recovery_text: String = "A mystic purr echoes in the dark...\nYour HP and MP have been fully restored!"
@export var statue_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var interact_prompt: InteractPromptComponentScript = $InteractPromptComponent

var _awaiting_choice: bool = false


func _ready() -> void:
	if is_instance_valid(interact_prompt):
		interact_prompt.prompt_text_override = prompt_text
		interact_prompt.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	if not is_instance_valid(dialogue_ui):
		return

	var data: DialogueDataScript = shrine_dialogue if shrine_dialogue != null else _build_default_dialogue()
	_awaiting_choice = true
	if not dialogue_ui.choice_selected.is_connected(_on_dialogue_choice_selected):
		dialogue_ui.choice_selected.connect(_on_dialogue_choice_selected)
	if not dialogue_ui.dialogue_finished.is_connected(_on_dialogue_finished):
		dialogue_ui.dialogue_finished.connect(_on_dialogue_finished)
	dialogue_ui.start_dialogue(data, &"npc_talk", &"__NONE__")


func _on_dialogue_choice_selected(action_id: StringName) -> void:
	if not _awaiting_choice:
		return
	_awaiting_choice = false
	if action_id == &"pray":
		var qm := get_node_or_null("/root/QuestManager")
		if is_instance_valid(qm) and qm.has_method("report_object_interacted") and object_id != &"":
			qm.report_object_interacted(object_id)
		var cinematic: ShrineCinematicOverlayScript = _get_shrine_cinematic()
		if is_instance_valid(cinematic):
			var tex: Texture2D = statue_texture if statue_texture != null else (sprite.texture if is_instance_valid(sprite) else null)
			cinematic.play_blessing(tex, shrine_title, shrine_subtitle, recovery_text)


func _on_dialogue_finished(_dialogue: DialogueDataScript) -> void:
	_awaiting_choice = false
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	if is_instance_valid(dialogue_ui):
		if dialogue_ui.choice_selected.is_connected(_on_dialogue_choice_selected):
			dialogue_ui.choice_selected.disconnect(_on_dialogue_choice_selected)
		if dialogue_ui.dialogue_finished.is_connected(_on_dialogue_finished):
			dialogue_ui.dialogue_finished.disconnect(_on_dialogue_finished)


func _build_default_dialogue() -> DialogueDataScript:
	var data := DialogueDataScript.new()
	data.speaker_name = "Cat God Statue"
	data.portrait = statue_texture if statue_texture != null else (sprite.texture if is_instance_valid(sprite) else null)
	data.talk_sfx_id = &"npc_talk"
	data.start_node_id = &"prompt"

	var pray_choice := DialogueChoiceScript.new()
	pray_choice.label = "Pray"
	pray_choice.action_id = &"pray"

	var ignore_choice := DialogueChoiceScript.new()
	ignore_choice.label = "Ignore"
	ignore_choice.action_id = &"ignore"

	var node := DialogueNodeScript.new()
	node.node_id = &"prompt"
	node.text = "An ancient feline statue radiates a gentle warmth. Offer a prayer?"
	node.choices = [pray_choice, ignore_choice]

	data.nodes = [node]
	return data


func _get_dialogue_ui() -> DialogueUIScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript


func _get_shrine_cinematic() -> ShrineCinematicOverlayScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"shrine_cinematic_overlay") as ShrineCinematicOverlayScript
