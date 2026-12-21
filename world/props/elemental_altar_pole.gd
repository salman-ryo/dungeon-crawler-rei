extends StaticBody2D
class_name ElementalAltarPole
## Interactive town pole that opens the circular Arcuz 2-style Elemental Altar UI
## for combining gems (3 -> 1) and imbuing weapons with elemental power.

const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

@export var prompt_verb: String = "Altar"

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow_node: Node2D = $CrystalGlow
@onready var interact_prompt: InteractPromptComponentScript = $InteractPromptComponent

var _time: float = 0.0
var _is_open: bool = false


func _ready() -> void:
	if is_instance_valid(interact_prompt):
		interact_prompt.prompt_verb = prompt_verb
		interact_prompt.interacted.connect(_on_interacted)


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(glow_node):
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
		glow_node.modulate.a = 0.42 + 0.28 * pulse
		glow_node.scale = Vector2.ONE * (0.92 + 0.14 * pulse)


func _on_interacted() -> void:
	if _is_open:
		return
	var altar_ui: Node = _get_altar_ui()
	if not is_instance_valid(altar_ui) or not altar_ui.has_method("open"):
		return

	_set_altar_open(true)
	if altar_ui.has_signal("closed") and not altar_ui.is_connected("closed", _on_altar_closed):
		altar_ui.connect("closed", _on_altar_closed)
	altar_ui.open()


func _set_altar_open(opened: bool) -> void:
	_is_open = opened
	if is_instance_valid(interact_prompt):
		interact_prompt.enabled = not opened


func _on_altar_closed() -> void:
	_set_altar_open(false)


func _get_altar_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("gem_altar_ui") if tree != null else null
