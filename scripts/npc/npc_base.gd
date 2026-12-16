extends StaticBody2D
class_name NPCBase
## Reusable Y-sorted NPC entity with customizable placeholder visuals,
## proximity interaction prompt, and conditional DialogueData support.

const PlayerScript = preload("res://scripts/player/player.gd")
const DialogueDataScript = preload("res://scripts/dialogue/dialogue_data.gd")
const DialogueUIScript = preload("res://scripts/ui/dialogue_ui.gd")
const NPCIntroDataScript = preload("res://scripts/npc/npc_intro_data.gd")
const NPCIntroOverlayScript = preload("res://scripts/ui/npc_intro_overlay.gd")

@export var npc_name: String = "Villager"
@export var prompt_text: String = "[G / Space] Talk"
@export var sprite_texture: Texture2D
@export var sprite_tint: Color = Color.WHITE
@export var intro_dialogue: DialogueDataScript
@export var repeat_dialogue: DialogueDataScript
@export var completed_flag: StringName = &""
@export var cinematic_intro: NPCIntroDataScript
@export var talk_bgm_id_override: StringName = &""
@export var talk_sfx_id_override: StringName = &""

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var interaction_area: Area2D = $InteractionArea

var _player_in_range: bool = false
var _prompt_base_y: float = 0.0
var _bob_time: float = 0.0


func _ready() -> void:
	if is_instance_valid(sprite):
		if sprite_texture != null:
			sprite.texture = sprite_texture
		sprite.modulate = sprite_tint

	if is_instance_valid(prompt_label):
		prompt_label.text = prompt_text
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
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	var intro_overlay: NPCIntroOverlayScript = _get_intro_overlay()
	var ui_open: bool = (is_instance_valid(dialogue_ui) and dialogue_ui.is_open()) or (is_instance_valid(intro_overlay) and intro_overlay.is_open())
	var should_show: bool = _player_in_range and not ui_open
	prompt_panel.visible = should_show
	if should_show:
		_bob_time += delta * 4.5
		prompt_panel.position.y = _prompt_base_y + sin(_bob_time) * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	if not event.is_action_pressed(&"interact"):
		return
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	var intro_overlay: NPCIntroOverlayScript = _get_intro_overlay()
	if not is_instance_valid(dialogue_ui) or dialogue_ui.is_open():
		return
	if is_instance_valid(intro_overlay) and intro_overlay.is_open():
		return

	var chosen_dialogue: DialogueDataScript = _pick_dialogue()
	if chosen_dialogue == null:
		return

	get_viewport().set_input_as_handled()
	if _should_play_cinematic_intro(intro_overlay):
		var npc_talk_bgm: StringName = talk_bgm_id_override if talk_bgm_id_override != &"" else chosen_dialogue.bgm_id
		var npc_talk_sfx: StringName = talk_sfx_id_override if talk_sfx_id_override != &"" else chosen_dialogue.talk_sfx_id
		var fallback_tex: Texture2D = sprite.texture if is_instance_valid(sprite) else sprite_texture
		var dialogue_id: int = dialogue_ui.get_instance_id()
		var sfx_ov: StringName = talk_sfx_id_override
		var bgm_ov: StringName = talk_bgm_id_override
		intro_overlay.start_intro(
			cinematic_intro,
			fallback_tex,
			npc_talk_bgm,
			npc_talk_sfx,
			func(prev_music: StringName) -> void:
				var ui_inst: Object = instance_from_id(dialogue_id)
				if is_instance_valid(ui_inst):
					(ui_inst as DialogueUIScript).start_dialogue(chosen_dialogue, sfx_ov, bgm_ov, prev_music)
		)
		return

	dialogue_ui.start_dialogue(chosen_dialogue, talk_sfx_id_override, talk_bgm_id_override)


func _should_play_cinematic_intro(intro_overlay: NPCIntroOverlayScript) -> bool:
	if not is_instance_valid(intro_overlay) or cinematic_intro == null or not cinematic_intro.enabled:
		return false
	if cinematic_intro.seen_flag != &"" and StoryFlags.has_flag(cinematic_intro.seen_flag):
		return false
	return true


func _get_intro_overlay() -> NPCIntroOverlayScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"npc_intro_overlay") as NPCIntroOverlayScript


func _pick_dialogue() -> DialogueDataScript:
	if completed_flag != &"" and StoryFlags.has_flag(completed_flag) and repeat_dialogue != null:
		return repeat_dialogue
	return intro_dialogue if intro_dialogue != null else repeat_dialogue


func _get_dialogue_ui() -> DialogueUIScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript and not (body as PlayerScript).is_dead():
		_player_in_range = true
		_bob_time = 0.0


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerScript:
		_player_in_range = false
