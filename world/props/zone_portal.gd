extends Area2D

const PlayerScript = preload("res://entities/player/player.gd")
const DialogueUIScript = preload("res://ui/modals/dialogue_ui.gd")
const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

signal player_entered_portal(target_zone_path: String, target_spawn_name: String)

@export_file("*.tscn") var target_zone_path: String = ""
@export var target_spawn_name: String = "Default"
@export var required_flag: StringName = &""
@export_multiline var locked_message: String = "The portal is sealed. Speak with Sir Kidnot in the Town Square first."
@export var use_procedural_dungeon: bool = false
@export var open_zone_selector: bool = false
@export var procedural_zones: Array[ZoneBiomeDataScript] = []
@export var is_internal_portal: bool = false
@export var require_interact: bool = true
@export var interact_verb: String = "Teleport"
@export var prompt_color_variant: InteractPromptComponentScript.ColorVariant = InteractPromptComponentScript.ColorVariant.PORTAL

var _interact_prompt: InteractPromptComponentScript = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	for z in procedural_zones:
		DungeonManager.register_zone(z)
	if require_interact:
		_ensure_prompt_component()
	else:
		body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	if is_instance_valid(_interact_prompt):
		_interact_prompt.enabled = require_interact and visible and monitoring


func _on_body_entered(body: Node2D) -> void:
	if not (body is PlayerScript) or (body as PlayerScript).is_dead():
		return
	if not require_interact:
		_activate_portal()


func _activate_portal() -> void:
	if not use_procedural_dungeon and not is_internal_portal and target_zone_path.is_empty():
		return
	var bypass_gate: bool = is_instance_valid(DevTools) and DevTools.should_bypass_quest_gates()
	if required_flag != &"" and not StoryFlags.has_flag(required_flag) and not bypass_gate:
		var tree: SceneTree = get_tree()
		if tree != null:
			var dialogue_ui: DialogueUIScript = tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Dungeon Portal", locked_message)
		return
	if use_procedural_dungeon:
		_enter_procedural_dungeon()
		return
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")
	print("Portal '%s' -> %s (spawn: %s)" % [name, target_zone_path, target_spawn_name])
	player_entered_portal.emit(target_zone_path, target_spawn_name)


func _ensure_prompt_component() -> void:
	_interact_prompt = InteractPromptComponentScript.new()
	_interact_prompt.name = "InteractPromptComponent"
	_interact_prompt.position = Vector2(0, -28)
	_interact_prompt.prompt_verb = interact_verb
	_interact_prompt.color_variant = prompt_color_variant
	_interact_prompt.interaction_area_path = NodePath("..")
	_interact_prompt.interacted.connect(_activate_portal)
	add_child(_interact_prompt)


func _enter_procedural_dungeon() -> void:
	for z in procedural_zones:
		DungeonManager.register_zone(z)
	var unlocked: Array[ZoneBiomeDataScript] = DungeonManager.get_unlocked_zones()
	if unlocked.is_empty():
		push_warning("ZonePortal: No unlocked procedural zones registered.")
		return
	if not open_zone_selector or unlocked.size() == 1:
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"teleport_spawn")
		DungeonManager.enter_zone_from_town(unlocked[0])
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		var select_ui: Node = tree.get_first_node_in_group(&"zone_select_ui")
		if is_instance_valid(select_ui) and select_ui.has_method("open_for_zones"):
			select_ui.call("open_for_zones", unlocked)
			return
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")
	DungeonManager.enter_zone_from_town(unlocked[0])
