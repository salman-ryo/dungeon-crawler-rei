extends Area2D

const PlayerScript = preload("res://entities/player/player.gd")
const DialogueUIScript = preload("res://ui/modals/dialogue_ui.gd")
const ZoneBiomeDataScript = preload("res://world/dungeon/zone_biome_data.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")
const GlowPortalTexture = preload("res://assets/art/village/props/glow_portal.png")

signal player_entered_portal(target_zone_path: String, target_spawn_name: String)

@export_file("*.tscn") var target_zone_path: String = ""
@export var target_spawn_name: String = "Default"
@export var target_biome_zone: ZoneBiomeDataScript = null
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
var _glow_sprite: Sprite2D = null
var _swirl_sprite: Sprite2D = null
var _base_glow_scale: Vector2 = Vector2(1.25, 1.25)
var _base_glow_color: Color = Color(0.85, 0.78, 1.0, 0.85)
var _warp_active: bool = false
var _pulse_time: float = 0.0
var _glow_tween: Tween = null


func _ready() -> void:
	add_to_group(&"zone_portals")
	collision_layer = 0
	collision_mask = 2
	for z in procedural_zones:
		DungeonManager.register_zone(z)
	_setup_visual_refs()
	if require_interact:
		_ensure_prompt_component()
	else:
		body_entered.connect(_on_body_entered)


func _setup_visual_refs() -> void:
	_swirl_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_glow_sprite = get_node_or_null("Glow") as Sprite2D
	if _glow_sprite == null:
		_glow_sprite = Sprite2D.new()
		_glow_sprite.name = "Glow"
		_glow_sprite.z_index = -1
		_glow_sprite.scale = Vector2(1.25, 1.25)
		_glow_sprite.modulate = Color(0.76, 0.68, 1.0, 0.85)
		_glow_sprite.texture = GlowPortalTexture
		add_child(_glow_sprite)
		move_child(_glow_sprite, 0)
	_base_glow_scale = _glow_sprite.scale
	_base_glow_color = _glow_sprite.modulate


func _process(delta: float) -> void:
	if is_instance_valid(_interact_prompt):
		_interact_prompt.enabled = require_interact and visible and monitoring and not _warp_active and not DungeonManager.is_warping
	if not visible or _warp_active or not is_instance_valid(_glow_sprite):
		return
	_pulse_time += delta
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * 3.0)
	_glow_sprite.scale = _base_glow_scale * (0.96 + 0.10 * wave)
	_glow_sprite.modulate = Color(
		_base_glow_color.r,
		_base_glow_color.g,
		_base_glow_color.b,
		_base_glow_color.a * (0.78 + 0.28 * wave)
	)


func set_warp_active(active: bool) -> void:
	_warp_active = active
	if is_instance_valid(_swirl_sprite) and _swirl_sprite.has_method("set_warp_surge"):
		_swirl_sprite.call("set_warp_surge", active)
	if not is_instance_valid(_glow_sprite):
		return
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = create_tween()
	_glow_tween.set_parallel(true)
	if active:
		_glow_tween.tween_property(_glow_sprite, "scale", _base_glow_scale * 1.65, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_glow_tween.tween_property(_glow_sprite, "modulate", Color(0.82, 0.96, 1.0, 1.0), 0.22)
	else:
		_glow_tween.tween_property(_glow_sprite, "scale", _base_glow_scale, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_glow_tween.tween_property(_glow_sprite, "modulate", _base_glow_color, 0.45)


func _on_body_entered(body: Node2D) -> void:
	if not (body is PlayerScript) or (body as PlayerScript).is_dead():
		return
	if not require_interact:
		_activate_portal()


func _activate_portal() -> void:
	if DungeonManager.is_warping or _warp_active:
		return
	if not use_procedural_dungeon and not is_internal_portal and target_biome_zone == null and target_zone_path.is_empty():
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
	await _begin_portal_warp_out()
	if not is_inside_tree():
		return
	if target_biome_zone != null:
		DungeonManager.enter_zone_from_town(target_biome_zone)
		return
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
	if open_zone_selector and unlocked.size() > 1:
		var tree: SceneTree = get_tree()
		if tree != null:
			var select_ui: Node = tree.get_first_node_in_group(&"zone_select_ui")
			if is_instance_valid(select_ui) and select_ui.has_method("open_for_zones"):
				select_ui.call("open_for_zones", unlocked)
				return
	await _begin_portal_warp_out()
	if not is_inside_tree():
		return
	DungeonManager.enter_zone_from_town(unlocked[0])


func _begin_portal_warp_out() -> void:
	DungeonManager.is_warping = true
	set_deferred("monitoring", false)
	if is_instance_valid(_interact_prompt):
		_interact_prompt.enabled = false

	var tree := get_tree()
	var player := tree.get_first_node_in_group(&"player") as Node2D if tree != null else null
	await TeleportWarpVFX.play_portal_departure(player, self)
	if not is_inside_tree():
		DungeonManager.clear_warp_state()
		return

	var main_node := tree.current_scene if tree != null else null
	var center_uv := Vector2(0.5, 0.5)
	if is_instance_valid(main_node) and main_node.has_method("world_to_hd_uv"):
		center_uv = main_node.call("world_to_hd_uv", global_position + Vector2(0.0, -2.0))
	DungeonManager.pending_warp_style = TeleportWarpVFX.WarpStyle.PORTAL
	DungeonManager.pending_warp_screen_uv = center_uv
