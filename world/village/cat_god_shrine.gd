extends StaticBody2D
class_name CatGodShrine

const InteractPromptHelperScript = preload("res://ui/interact_prompt_helper.gd")
## Interactive Cat God Statue that offers a Pray / Ignore choice when the player
## is nearby and triggers a spotlight blessing cinematic that restores full HP & MP.

const PlayerScript = preload("res://entities/player/player.gd")
const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const DialogueUIScript = preload("res://ui/dialogue_ui.gd")
const NPCIntroOverlayScript = preload("res://ui/overlays/npc_intro_overlay.gd")
const ShrineCinematicOverlayScript = preload("res://ui/overlays/shrine_cinematic_overlay.gd")

@export var prompt_text: String = ""
@export var object_id: StringName = &"cat_god_shrine"
@export var shrine_dialogue: DialogueDataScript
@export var shrine_title: String = "CAT GOD STATUE"
@export var shrine_subtitle: String = "Shrine of Mystic Restoration"
@export_multiline var recovery_text: String = "A mystic purr echoes in the dark...\nYour HP and MP have been fully restored!"
@export var statue_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var interaction_area: Area2D = $InteractionArea

var _player_in_range: bool = false
var _prompt_base_y: float = 0.0
var _bob_time: float = 0.0
var _awaiting_choice: bool = false


func _ready() -> void:
	if is_instance_valid(prompt_label):
		prompt_label.text = prompt_text if not prompt_text.is_empty() else InteractPromptHelperScript.get_prompt_text()
	if is_instance_valid(prompt_panel):
		_prompt_base_y = prompt_panel.position.y
		prompt_panel.visible = false

	if is_instance_valid(interaction_area):
		interaction_area.collision_layer = 0
		interaction_area.collision_mask = 2
		interaction_area.body_entered.connect(_on_body_entered)
		interaction_area.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if not is_instance_valid(prompt_panel):
		return
	var should_show: bool = _player_in_range and not _is_any_overlay_open()
	prompt_panel.visible = should_show
	if should_show:
		_bob_time += delta * 4.5
		prompt_panel.position.y = _prompt_base_y + sin(_bob_time) * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if _is_any_overlay_open():
		return

	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	if not is_instance_valid(dialogue_ui):
		return

	var data: DialogueDataScript = shrine_dialogue if shrine_dialogue != null else _build_default_dialogue()
	get_viewport().set_input_as_handled()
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


func _is_any_overlay_open() -> bool:
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	if is_instance_valid(dialogue_ui) and dialogue_ui.is_open():
		return true
	var intro_overlay: NPCIntroOverlayScript = _get_intro_overlay()
	if is_instance_valid(intro_overlay) and intro_overlay.is_open():
		return true
	var cinematic: ShrineCinematicOverlayScript = _get_shrine_cinematic()
	if is_instance_valid(cinematic) and cinematic.is_open():
		return true
	return false


func _get_dialogue_ui() -> DialogueUIScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript


func _get_intro_overlay() -> NPCIntroOverlayScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"npc_intro_overlay") as NPCIntroOverlayScript


func _get_shrine_cinematic() -> ShrineCinematicOverlayScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"shrine_cinematic_overlay") as ShrineCinematicOverlayScript


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript and not (body as PlayerScript).is_dead():
		_player_in_range = true
		_bob_time = 0.0


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerScript:
		_player_in_range = false
