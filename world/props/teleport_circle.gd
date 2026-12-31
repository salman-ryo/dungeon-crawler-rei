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
var _idle_particles: CPUParticles2D = null
var _pulse_time: float = 0.0
var _is_engaged: bool = false
var _warp_active: bool = false


func _ready() -> void:
	add_to_group(&"teleport_circles")
	collision_layer = 0
	collision_mask = 2
	z_index = -3

	_register_all_zones()
	_ensure_idle_particles()
	_ensure_prompt_component()


func _process(delta: float) -> void:
	var unlocked: bool = _is_circle_unlocked()
	if is_instance_valid(_idle_particles):
		_idle_particles.emitting = unlocked and not _warp_active

	var speed: float = 6.2 if (_warp_active or _is_engaged) else 2.6
	_pulse_time += delta * speed
	var wave: float = 0.5 + 0.5 * sin(_pulse_time)

	if is_instance_valid(glow_sprite):
		if _warp_active:
			glow_sprite.modulate = Color(0.65, 0.96, 1.0, 0.85 + 0.15 * wave)
			var gs_warp: float = 1.45 + 0.20 * wave
			glow_sprite.scale = Vector2(gs_warp, gs_warp * 0.72)
		elif _is_engaged:
			glow_sprite.modulate = Color(0.52, 0.92, 1.0, 0.56 + 0.28 * wave)
			var gs_eng: float = 1.12 + 0.14 * wave
			glow_sprite.scale = Vector2(gs_eng, gs_eng * 0.74)
		elif unlocked:
			glow_sprite.modulate = Color(0.42, 0.86, 1.0, 0.28 + 0.24 * wave)
			var gs: float = 0.92 + 0.12 * wave
			glow_sprite.scale = Vector2(gs, gs * 0.75)
		else:
			glow_sprite.modulate = Color(0.28, 0.42, 0.60, 0.12 + 0.08 * wave)
			glow_sprite.scale = Vector2(0.84, 0.62)

	if is_instance_valid(circle_sprite):
		if _warp_active:
			var boost_w: float = 1.38 + 0.24 * wave
			circle_sprite.modulate = Color(boost_w * 0.95, boost_w * 1.05, boost_w * 1.15, 1.0)
		elif _is_engaged:
			var boost_e: float = 1.16 + 0.16 * wave
			circle_sprite.modulate = Color(boost_e, boost_e * 1.04, boost_e * 1.10, 1.0)
		elif unlocked:
			var glow_boost: float = 1.0 + 0.14 * wave
			circle_sprite.modulate = Color(glow_boost, glow_boost, glow_boost * 1.04, 1.0)
		else:
			circle_sprite.modulate = Color(0.72, 0.76, 0.85, 1.0)


func set_engaged(active: bool) -> void:
	_is_engaged = active


func set_warp_active(active: bool) -> void:
	_warp_active = active
	if not active:
		_is_engaged = false


func _is_circle_unlocked() -> bool:
	if required_flag == &"":
		return true
	var bypass_gate: bool = is_instance_valid(DevTools) and DevTools.should_bypass_quest_gates()
	return bypass_gate or StoryFlags.has_flag(required_flag)


func _ensure_idle_particles() -> void:
	if _idle_particles != null:
		return
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)

	_idle_particles = CPUParticles2D.new()
	_idle_particles.name = "IdleMotes"
	_idle_particles.texture = tex
	_idle_particles.amount = 6
	_idle_particles.lifetime = 1.25
	_idle_particles.preprocess = 0.6
	_idle_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_idle_particles.emission_rect_extents = Vector2(14.0, 7.0)
	_idle_particles.gravity = Vector2(0.0, -14.0)
	_idle_particles.initial_velocity_min = 2.0
	_idle_particles.initial_velocity_max = 6.0
	_idle_particles.direction = Vector2.UP
	_idle_particles.spread = 20.0
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_idle_particles.material = mat
	var grad := Gradient.new()
	grad.set_color(0, Color(0.45, 0.92, 1.0, 0.0))
	grad.add_point(0.25, Color(0.55, 0.95, 1.0, 0.72))
	grad.add_point(0.75, Color(1.0, 0.88, 0.45, 0.45))
	grad.set_color(grad.get_point_count() - 1, Color(0.45, 0.92, 1.0, 0.0))
	_idle_particles.color_ramp = grad
	add_child(_idle_particles)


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
	if DungeonManager.is_warping or _warp_active:
		return
	var tree := get_tree()
	if not _is_circle_unlocked():
		if tree != null:
			var dialogue_ui := tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Teleportation Circle", locked_message)
		return

	_register_all_zones()
	var unlocked: Array[ZoneBiomeDataScript] = DungeonManager.get_unlocked_zones()
	if unlocked.is_empty():
		return

	var player := tree.get_first_node_in_group(&"player") as PlayerScript if tree != null else null
	var inv := player.get("inventory") as Node if is_instance_valid(player) else null
	var scroll_slot: int = int(inv.call("find_first_slot_by_id", &"teleport_scroll")) if is_instance_valid(inv) else -1
	if scroll_slot < 0:
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"altar_error")
		if tree != null:
			var dialogue_ui := tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript
			if is_instance_valid(dialogue_ui) and not dialogue_ui.is_open():
				dialogue_ui.show_notice("Teleportation Circle", "You need a Teleportation Scroll to activate the circle.")
		return

	if tree != null:
		var select_ui: Node = tree.get_first_node_in_group(&"zone_select_ui")
		if is_instance_valid(select_ui) and select_ui.has_method("open_for_zones"):
			set_engaged(true)
			select_ui.call("open_for_zones", unlocked, self)
			return

	inv.call("remove_item", scroll_slot, 1)
	set_engaged(false)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")
	DungeonManager.enter_zone_from_town(unlocked[0])
