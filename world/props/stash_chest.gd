extends StaticBody2D
class_name StashChest
## Interactive Town Stash Chest that stores items safely across dungeon deaths.

const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

@export var closed_texture: Texture2D = preload("res://assets/art/props/stash_chest/stash_chest_closed.png")
@export var open_texture: Texture2D = preload("res://assets/art/props/stash_chest/stash_chest_open.png")
@export var prompt_verb: String = "Stash"

@onready var sprite: Sprite2D = $Sprite2D
@onready var interact_prompt: InteractPromptComponentScript = $InteractPromptComponent

var _is_open: bool = false


func _ready() -> void:
	if is_instance_valid(sprite) and closed_texture != null:
		sprite.texture = closed_texture
	if is_instance_valid(interact_prompt):
		interact_prompt.prompt_verb = prompt_verb
		interact_prompt.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	if _is_open:
		return
	var stash_ui: Node = _get_stash_ui()
	if not is_instance_valid(stash_ui) or not stash_ui.has_method("open"):
		return

	_set_chest_open(true)
	if stash_ui.has_signal("closed") and not stash_ui.is_connected("closed", _on_stash_ui_closed):
		stash_ui.connect("closed", _on_stash_ui_closed)
	stash_ui.open()


func _set_chest_open(opened: bool) -> void:
	_is_open = opened
	if is_instance_valid(interact_prompt):
		interact_prompt.enabled = not opened
	if is_instance_valid(sprite):
		sprite.texture = open_texture if opened and open_texture != null else closed_texture


func _on_stash_ui_closed() -> void:
	_set_chest_open(false)


func _get_stash_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("stash_ui") if tree != null else null
