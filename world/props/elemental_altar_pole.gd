extends StaticBody2D
class_name ElementalAltarPole
## Interactive town pole that opens the circular Arcuz 2-style Elemental Altar UI
## for combining gems (3 -> 1) and imbuing weapons with elemental power.

const InteractPromptHelperScript = preload("res://ui/interact_prompt_helper.gd")

@export var prompt_verb: String = "Altar"

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow_node: Node2D = $CrystalGlow
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var interaction_area: Area2D = $InteractionArea

var _player_in_range: bool = false
var _prompt_base_y: float = 0.0
var _time: float = 0.0
var _is_open: bool = false


func _ready() -> void:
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
	_time += delta
	if is_instance_valid(glow_node):
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
		glow_node.modulate.a = 0.42 + 0.28 * pulse
		glow_node.scale = Vector2.ONE * (0.92 + 0.14 * pulse)
	if not is_instance_valid(prompt_panel):
		return
	var should_show: bool = _player_in_range and not _is_open and not _is_any_overlay_open()
	prompt_panel.visible = should_show
	if should_show:
		prompt_panel.position.y = _prompt_base_y + sin(_time * 4.5) * 1.5


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _is_open:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if _is_any_overlay_open():
		return

	var altar_ui: Node = _get_altar_ui()
	if not is_instance_valid(altar_ui) or not altar_ui.has_method("open"):
		return

	get_viewport().set_input_as_handled()
	_is_open = true
	if altar_ui.has_signal("closed") and not altar_ui.is_connected("closed", _on_altar_closed):
		altar_ui.connect("closed", _on_altar_closed)
	altar_ui.open()


func _on_altar_closed() -> void:
	_is_open = false


func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = true
		if is_instance_valid(prompt_label):
			prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb)


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = false


func _get_altar_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("gem_altar_ui") if tree != null else null


func _is_any_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	for node_name in [
		"UI/SettingsMenuUI",
		"UI/PlayerMenuUI",
		"UI/DialogueUI",
		"UI/NPCIntroOverlay",
		"UI/ShrineCinematicOverlay",
		"UI/ZoneSelectUI",
		"UI/StashUI",
		"UI/GemAltarUI",
	]:
		var node := tree.current_scene.get_node_or_null(node_name)
		if is_instance_valid(node) and node.visible:
			return true
	return false
