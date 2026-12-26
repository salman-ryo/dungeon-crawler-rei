extends Node2D
class_name InteractPromptComponent
## Reusable interact prompt component for NPCs, shrines, stashes, portals, and props.
## Centralizes Area2D range detection, UI overlay suppression, HD prompt rendering
## with color variants, bobbing animation, and `interact` input handling.

const InteractPromptHelperScript = preload("res://ui/common/interact_prompt_helper.gd")

enum ColorVariant {
	GOLD,
	SHRINE,
	STASH,
	ALTAR,
	FISHING,
	PORTAL,
	CUSTOM,
}

const VARIANT_PALETTES := {
	ColorVariant.GOLD: {
		"bg": Color(0.05, 0.08, 0.20, 0.94),
		"border": Color(0.92, 0.82, 0.52, 1.0),
		"text": Color(1.0, 0.95, 0.78, 1.0),
	},
	ColorVariant.SHRINE: {
		"bg": Color(0.09, 0.06, 0.22, 0.94),
		"border": Color(0.95, 0.84, 0.48, 1.0),
		"text": Color(1.0, 0.96, 0.82, 1.0),
	},
	ColorVariant.STASH: {
		"bg": Color(0.14, 0.09, 0.05, 0.94),
		"border": Color(0.92, 0.72, 0.34, 1.0),
		"text": Color(1.0, 0.92, 0.62, 1.0),
	},
	ColorVariant.ALTAR: {
		"bg": Color(0.04, 0.11, 0.18, 0.94),
		"border": Color(0.45, 0.85, 1.0, 1.0),
		"text": Color(0.75, 0.96, 1.0, 1.0),
	},
	ColorVariant.FISHING: {
		"bg": Color(0.04, 0.13, 0.16, 0.94),
		"border": Color(0.42, 0.86, 0.84, 1.0),
		"text": Color(0.80, 0.98, 0.96, 1.0),
	},
	ColorVariant.PORTAL: {
		"bg": Color(0.11, 0.06, 0.20, 0.94),
		"border": Color(0.76, 0.56, 0.98, 1.0),
		"text": Color(0.94, 0.88, 1.0, 1.0),
	},
}

const OVERLAY_GROUPS: Array[StringName] = [
	&"dialogue_ui",
	&"npc_intro_overlay",
	&"shrine_cinematic_overlay",
	&"fishing_ui",
	&"gem_altar_ui",
	&"stash_ui",
	&"zone_select_ui",
]

const OVERLAY_NODE_PATHS: Array[String] = [
	"UI/SettingsMenuUI",
	"UI/PlayerMenuUI",
]

signal interacted()
signal player_range_changed(in_range: bool)
signal prompt_visibility_changed(is_visible: bool)

@export var prompt_verb: String = "Interact"
@export var prompt_text_override: String = ""
@export var color_variant: ColorVariant = ColorVariant.GOLD

@export_group("Custom Colors")
@export var custom_bg_color: Color = Color(0.05, 0.08, 0.20, 0.94)
@export var custom_border_color: Color = Color(0.92, 0.82, 0.52, 1.0)
@export var custom_text_color: Color = Color(1.0, 0.95, 0.78, 1.0)

@export_group("Behavior & Positioning")
## Area2D used for player detection. If empty and parent is an Area2D, uses parent automatically.
@export var interaction_area_path: NodePath = NodePath("../InteractionArea")
@export var world_offset: Vector2 = Vector2.ZERO
@export var bob_amplitude: float = 0.0
@export var bob_speed: float = 4.5
@export var require_living_player: bool = true
@export var enabled: bool = true

var _area: Area2D = null
var _player_in_range: bool = false
var _prompt_visible: bool = false
var _bob_time: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_bind_interaction_area()


func _exit_tree() -> void:
	InteractPromptHelperScript.update_hd_prompt(self, world_offset, "", false)


func _bind_interaction_area() -> void:
	var candidate: Node = get_node_or_null(interaction_area_path) if not interaction_area_path.is_empty() else null
	if candidate == null and get_parent() is Area2D:
		candidate = get_parent()
	if not (candidate is Area2D):
		return
	_area = candidate as Area2D
	_area.collision_layer = 0
	_area.collision_mask = 2
	if not _area.body_entered.is_connected(_on_body_entered):
		_area.body_entered.connect(_on_body_entered)
	if not _area.body_exited.is_connected(_on_body_exited):
		_area.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var should_show: bool = enabled and _player_in_range and not is_any_overlay_open()
	if should_show:
		_bob_time += delta * bob_speed
	else:
		_bob_time = 0.0

	if should_show != _prompt_visible:
		_prompt_visible = should_show
		prompt_visibility_changed.emit(_prompt_visible)

	var bob_y: float = sin(_bob_time) * bob_amplitude if (should_show and bob_amplitude > 0.0) else 0.0
	var palette := _get_palette()
	InteractPromptHelperScript.update_hd_prompt(
		self,
		world_offset + Vector2(0.0, bob_y),
		get_display_text(),
		should_show,
		palette["bg"],
		palette["border"],
		palette["text"]
	)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not enabled or not _player_in_range:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if is_any_overlay_open():
		return
	if require_living_player and not _has_valid_player_in_range():
		return
	get_viewport().set_input_as_handled()
	interacted.emit()


func _on_body_entered(body: Node) -> void:
	if not _is_valid_player(body):
		return
	_set_player_in_range(true)


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_set_player_in_range(_has_valid_player_in_range())


func _set_player_in_range(value: bool) -> void:
	if _player_in_range == value:
		return
	_player_in_range = value
	player_range_changed.emit(_player_in_range)


func _is_valid_player(body: Node) -> bool:
	if body == null or not body.is_in_group("player"):
		return false
	if require_living_player and body.has_method("is_dead") and bool(body.call("is_dead")):
		return false
	return true


func _has_valid_player_in_range() -> bool:
	if not is_instance_valid(_area):
		return _player_in_range
	if not _area.monitoring:
		return false
	for body in _area.get_overlapping_bodies():
		if _is_valid_player(body):
			return true
	return false


func _get_palette() -> Dictionary:
	if color_variant != ColorVariant.CUSTOM and VARIANT_PALETTES.has(color_variant):
		return VARIANT_PALETTES[color_variant]
	return {
		"bg": custom_bg_color,
		"border": custom_border_color,
		"text": custom_text_color,
	}


func get_display_text() -> String:
	if not prompt_text_override.is_empty():
		return prompt_text_override
	return InteractPromptHelperScript.get_prompt_text(prompt_verb)


func is_player_in_range() -> bool:
	return _player_in_range


func is_prompt_visible() -> bool:
	return _prompt_visible


func set_prompt_verb(verb: String) -> void:
	prompt_verb = verb


func set_prompt_override(text: String) -> void:
	prompt_text_override = text


func set_enabled(value: bool) -> void:
	enabled = value


func is_any_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	if tree.root != null:
		var dm := tree.root.get_node_or_null("DungeonManager")
		if is_instance_valid(dm) and bool(dm.get("is_warping")):
			return true
	for grp in OVERLAY_GROUPS:
		var node := tree.get_first_node_in_group(grp)
		if is_instance_valid(node):
			if node.has_method("is_open"):
				if bool(node.call("is_open")):
					return true
			elif node is CanvasItem and (node as CanvasItem).visible:
				return true
	if tree.current_scene != null:
		for node_path in OVERLAY_NODE_PATHS:
			var node := tree.current_scene.get_node_or_null(node_path)
			if is_instance_valid(node):
				if node.has_method("is_open"):
					if bool(node.call("is_open")):
						return true
				elif node is CanvasItem and (node as CanvasItem).visible:
					return true
	return false
