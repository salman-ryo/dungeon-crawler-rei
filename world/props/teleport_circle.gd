extends Area2D
class_name TeleportCircle
## Ground arcane teleportation circle allowing the player to warp to Floor 1 of any unlocked dungeon zone.

const PlayerScript = preload("res://entities/player/player.gd")
const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const DialogueUIScript = preload("res://ui/modals/dialogue_ui.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

const DEFAULT_ZONE_PATHS: Array[String] = [
	"res://data/zones/zone_1_cavern.tres",
	"res://data/zones/zone_2_venom_thicket.tres",
	"res://data/zones/zone_3_hell.tres",
]

@export var zones: Array[ZoneBiomeDataScript] = []
@export var required_flag: StringName = &"dungeon_portal_unlocked"
@export_multiline var locked_message: String = "The teleportation circle is dormant. Speak with Sir Kidnot in the Town Square first."
@export var interact_verb: String = "Teleport"

@onready var circle_sprite: Sprite2D = $CircleSprite
@onready var glow_sprite: Sprite2D = $GlowSprite

var _interact_prompt: InteractPromptComponentScript = null
var _pulse_time: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	z_index = -3

	_register_all_zones()
	_ensure_prompt_component()


func _process(delta: float) -> void:
	_pulse_time += delta
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * 2.6)
	if is_instance_valid(glow_sprite):
		glow_sprite.modulate = Color(0.42, 0.86, 1.0, 0.28 + 0.24 * wave)
		var gs: float = 0.92 + 0.12 * wave
		glow_sprite.scale = Vector2(gs, gs * 0.75)
	if is_instance_valid(circle_sprite):
		var glow_boost: float = 1.0 + 0.14 * wave
		circle_sprite.modulate = Color(glow_boost, glow_boost, glow_boost * 1.04, 1.0)


func _register_all_zones() -> void:
	if zones.is_empty():
		for path in DEFAULT_ZONE_PATHS:
			if ResourceLoader.exists(path):
				var res := load(path) as ZoneBiomeDataScript
				if res != null:
					zones.append(res)
	for z in zones:
		if z != null:
			DungeonManager.register_zone(z)


func _ensure_prompt_component() -> void:
	_interact_prompt = get_node_or_null("InteractPromptComponent") as InteractPromptComponentScript
	if _interact_prompt == null:
		_interact_prompt = InteractPromptComponentScript.new()
		_interact_prompt.name = "InteractPromptComponent"
		add_child(_interact_prompt)
	_interact_prompt.position = Vector2(0.0, -24.0)
	_interact_prompt.prompt_verb = interact_verb
	_interact_prompt.color_variant = InteractPromptComponentScript.ColorVariant.PORTAL
	_interact_prompt.interaction_area_path = NodePath("..")
	if not _interact_prompt.interacted.is_connected(_on_interacted):
		_interact_prompt.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	var bypass_gate: bool = is_instance_valid(DevTools) and DevTools.should_bypass_quest_gates()
	if required_flag != &"" and not StoryFlags.has_flag(required_flag) and not bypass_gate:
		var tree := get_tree()
		if tree != null:
			var dialogue_ui := tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Teleportation Circle", locked_message)
		return

	_register_all_zones()
	var unlocked: Array[ZoneBiomeDataScript] = DungeonManager.get_unlocked_zones()
	if unlocked.is_empty():
		return

	var tree := get_tree()
	if tree != null:
		var select_ui: Node = tree.get_first_node_in_group(&"zone_select_ui")
		if is_instance_valid(select_ui) and select_ui.has_method("open_for_zones"):
			select_ui.call("open_for_zones", unlocked)
			return

	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")
	DungeonManager.enter_zone_from_town(unlocked[0])
