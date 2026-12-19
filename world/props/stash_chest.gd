extends StaticBody2D
class_name StashChest
## Interactive Town Stash Chest that stores items safely across dungeon deaths.

const InteractPromptHelperScript = preload("res://ui/interact_prompt_helper.gd")

@export var closed_texture: Texture2D = preload("res://assets/art/props/stash_chest/stash_chest_closed.png")
@export var open_texture: Texture2D = preload("res://assets/art/props/stash_chest/stash_chest_open.png")
@export var prompt_verb: String = "Stash"

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var interaction_area: Area2D = $InteractionArea

var _player_in_range: bool = false
var _prompt_base_y: float = 0.0
var _bob_time: float = 0.0
var _is_open: bool = false


func _ready() -> void:
	if is_instance_valid(sprite) and closed_texture != null:
		sprite.texture = closed_texture
	if is_instance_valid(prompt_label):
		prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb)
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
	var should_show: bool = _player_in_range and not _is_open and not _is_any_overlay_open()
	prompt_panel.visible = should_show
	if should_show:
		_bob_time += delta * 4.5
		prompt_panel.position.y = _prompt_base_y + sin(_bob_time) * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _is_open:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if _is_any_overlay_open():
		return

	var stash_ui: Node = _get_stash_ui()
	if not is_instance_valid(stash_ui) or not stash_ui.has_method("open"):
		return

	get_viewport().set_input_as_handled()
	_set_chest_open(true)
	if stash_ui.has_signal("closed") and not stash_ui.is_connected("closed", _on_stash_ui_closed):
		stash_ui.connect("closed", _on_stash_ui_closed)
	stash_ui.open()


func _set_chest_open(opened: bool) -> void:
	_is_open = opened
	if is_instance_valid(sprite):
		sprite.texture = open_texture if opened and open_texture != null else closed_texture


func _on_stash_ui_closed() -> void:
	_set_chest_open(false)


func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = true
		if is_instance_valid(prompt_label):
			prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb)


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = false


func _get_stash_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("stash_ui") if tree != null else null


func _is_any_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	for node_name in ["UI/SettingsMenuUI", "UI/PlayerMenuUI", "UI/DialogueUI", "UI/NPCIntroOverlay", "UI/ShrineCinematicOverlay", "UI/ZoneSelectUI", "UI/StashUI"]:
		var node := tree.current_scene.get_node_or_null(node_name)
		if is_instance_valid(node) and node.visible:
			return true
	return false
