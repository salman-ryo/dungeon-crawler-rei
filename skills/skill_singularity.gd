extends Node2D
class_name SkillSingularity
## Abyssal Singularity: Void vortex that pulls enemies inward, marks them, and violently implodes.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

const CORE_TEX_PATH := "res://assets/art/skills/singularity_core.png"

var source_node: Node = null
var rank: int = 1
var aoe_radius: float = 88.0
var pull_radius: float = 115.0
var pull_strength: float = 130.0
var duration: float = 2.4
var tick_interval: float = 0.45
var tick_damage: int = 12
var implosion_damage: int = 40
var bonus_per_trapped: float = 0.14
var crit_chance: float = 0.0

var _elapsed: float = 0.0
var _tick_accum: float = 0.0
var _core_sprite: Sprite2D = null
var _prop_hit_ids: Array[int] = []
var _imploded: bool = false


func setup(p_source: Node, p_rank: int, p_aoe_radius: float, p_intl: int, p_crit: float) -> void:
	source_node = p_source
	rank = clampi(p_rank, 1, 3)
	aoe_radius = maxf(48.0, p_aoe_radius)
	pull_radius = aoe_radius + 17.0 + float(rank - 1) * 10.0
	pull_strength = 115.0 + float(rank - 1) * 30.0
	duration = 2.2 + float(rank - 1) * 0.4
	tick_damage = 8 + rank * 4 + p_intl
	implosion_damage = 28 + rank * 14 + p_intl * 3
	bonus_per_trapped = 0.12 + float(rank - 1) * 0.03
	crit_chance = p_crit


func _ready() -> void:
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_core_sprite = Sprite2D.new()
	_core_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_core_sprite.texture = _load_texture(CORE_TEX_PATH)
	_core_sprite.scale = Vector2(1.25, 1.25)
	add_child(_core_sprite)
	AudioManager.play_sfx(&"skill_singularity")
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _imploded:
		return
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var dist: float = (node as Node2D).global_position.distance_to(global_position)
		if dist <= pull_radius and node.has_method("apply_pull_force"):
			node.apply_pull_force(global_position, pull_strength, 8.0)


func _process(delta: float) -> void:
	if _imploded:
		return
	_elapsed += delta
	_tick_accum += delta

	if is_instance_valid(_core_sprite):
		_core_sprite.rotation -= delta * 7.5
		var pulse: float = 1.2 + 0.14 * sin(_elapsed * 10.0)
		if _elapsed > duration - 0.25:
			# Telegraph shrink right before violent implosion
			var shrink_t: float = clampf((duration - _elapsed) / 0.25, 0.2, 1.0)
			pulse *= shrink_t
		_core_sprite.scale = Vector2(pulse, pulse)

	if _tick_accum >= tick_interval:
		_tick_accum -= tick_interval
		_apply_vortex_tick()

	queue_redraw()

	if _elapsed >= duration:
		_trigger_implosion()


func _apply_vortex_tick() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var enemy_node := node as Node2D
		var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
		if enemy_node.global_position.distance_to(global_position) <= aoe_radius + reach_bonus:
			var pull_dir: Vector2 = (global_position - enemy_node.global_position).normalized()
			if enemy_node.has_method("take_damage_packet"):
				var pkt := DamagePacket.create_elemental(ElementType.Element.ARCANE, tick_damage, pull_dir, 0.0, source_node, true)
				pkt.crit_chance = crit_chance
				pkt.trigger_hit_stop = false
				pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.ARCANE_MARK, 0.55, float(8 + rank * 3), 4.5))
				enemy_node.take_damage_packet(pkt)
			elif enemy_node.has_method("take_damage"):
				enemy_node.take_damage(tick_damage, pull_dir, 0.0)


func _trigger_implosion() -> void:
	_imploded = true
	var tree := get_tree()
	var trapped: int = 0
	if tree != null:
		for node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.has_method("is_dead") and node.is_dead():
				continue
			var reach_bonus: float = float(node.call("get_reach_bonus")) if node.has_method("get_reach_bonus") else 0.0
			if (node as Node2D).global_position.distance_to(global_position) <= aoe_radius + reach_bonus:
				trapped += 1

	var mult: float = 1.0 + minf(0.90, float(trapped) * bonus_per_trapped)
	var final_dmg: int = maxi(1, int(roundf(float(implosion_damage) * mult)))

	var ring := SkillAoeRing.new()
	ring.global_position = global_position
	ring.setup(final_dmg, aoe_radius + 8.0, 0.34, Color(0.82, 0.45, 1.0, 1.0), 2.1, 0.65, 1.5)
	ring.element = ElementType.Element.ARCANE
	ring.crit_chance = clampf(crit_chance + 0.15, 0.0, 1.0)
	ring.source_node = source_node
	var parent_node := get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(ring)

	if tree != null:
		DungeonPropHelper.hit_destructibles_in_area(tree, global_position, aoe_radius, final_dmg, Vector2.ZERO, -1.0, _prop_hit_ids)
		var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
		HitFeedback.shake_camera_rumble(tree, cam, 3.0, 0.22, 6)

	AudioManager.play_sfx(&"skill_singularity_implode")
	queue_free()


func _draw() -> void:
	var progress: float = clampf(_elapsed / maxf(0.1, duration), 0.0, 1.0)
	# Outer gravity well rim
	draw_circle(Vector2.ZERO, aoe_radius, Color(0.32, 0.12, 0.58, 0.12))
	draw_arc(Vector2.ZERO, aoe_radius, 0.0, TAU, 48, Color(0.74, 0.42, 1.0, 0.45), 1.5)

	# Inward-spiraling gravity arcs
	for i in range(4):
		var base_ang: float = _elapsed * 4.0 + float(i) * (PI * 0.5)
		var arm_r: float = lerpf(aoe_radius * 0.92, 16.0, fmod(_elapsed * 1.4 + float(i) * 0.25, 1.0))
		draw_arc(Vector2.ZERO, arm_r, base_ang, base_ang + 0.85, 8, Color(0.88, 0.65, 1.0, 0.55), 1.5)

	# Dark horizon glow
	var core_r: float = lerpf(10.0, 14.0, sin(progress * PI))
	draw_circle(Vector2.ZERO, core_r, Color(0.04, 0.01, 0.08, 0.85))


func _load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var gp := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(gp):
		var img := Image.load_from_file(gp)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
