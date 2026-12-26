extends Node2D
class_name SkillAoeRing
## Expanding AoE ring VFX for active skills (Whirlwind Slash, Frost Nova, Phantom Strike).

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

var max_radius: float = 48.0
var duration: float = 0.28
var damage: int = 12
var knockback_multiplier: float = 1.4
var ring_color: Color = Color(1.0, 0.65, 0.25, 1.0)
var slow_multiplier: float = 1.0
var slow_duration: float = 0.0
var element: ElementType.Element = ElementType.Element.PHYSICAL
var crit_chance: float = 0.0
var status_procs: Array[StatusProcData] = []
var source_node: Node = null
var chain_depth: int = 0

var _elapsed: float = 0.0
var _current_radius: float = 8.0
var _hit_enemy_ids: Array[int] = []


func setup(
	p_damage: int,
	p_max_radius: float,
	p_duration: float,
	p_color: Color,
	p_knockback_mult: float = 1.4,
	p_slow_mult: float = 1.0,
	p_slow_dur: float = 0.0
) -> void:
	damage = maxi(1, p_damage)
	max_radius = maxf(16.0, p_max_radius)
	duration = maxf(0.1, p_duration)
	ring_color = p_color
	knockback_multiplier = maxf(0.0, p_knockback_mult)
	slow_multiplier = clampf(p_slow_mult, 0.15, 1.0)
	slow_duration = maxf(0.0, p_slow_dur)


func _ready() -> void:
	z_index = 2
	_hit_enemies_in_radius(_current_radius)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	var eased_t: float = 1.0 - pow(1.0 - t, 3.0)
	_current_radius = lerpf(8.0, max_radius, eased_t)

	_hit_enemies_in_radius(_current_radius)
	queue_redraw()

	if t >= 1.0:
		queue_free()


func _hit_enemies_in_radius(radius: float) -> void:
	if damage <= 0:
		return
	var tree := get_tree()
	if tree == null:
		return

	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var enemy_id: int = node.get_instance_id()
		if enemy_id in _hit_enemy_ids:
			continue

		var enemy_node := node as Node2D
		if enemy_node.has_method("is_dead") and enemy_node.is_dead():
			continue
		var to_enemy: Vector2 = enemy_node.global_position - global_position
		var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
		if to_enemy.length() <= radius + reach_bonus:
			_hit_enemy_ids.append(enemy_id)
			var push_dir: Vector2 = to_enemy.normalized() if to_enemy.length_squared() > 0.001 else Vector2.RIGHT
			if enemy_node.has_method("take_damage_packet"):
				var packet := DamagePacket.create_elemental(element, damage, push_dir, knockback_multiplier, source_node, true)
				packet.crit_chance = crit_chance
				packet.chain_depth = chain_depth
				for proc in status_procs:
					packet.add_proc(proc)
				if slow_duration > 0.0:
					packet.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.CHILL, 1.0, 1.0 - slow_multiplier, slow_duration))
				enemy_node.take_damage_packet(packet)
			elif enemy_node.has_method("take_damage"):
				enemy_node.take_damage(damage, push_dir, knockback_multiplier)
				if slow_duration > 0.0 and enemy_node.has_method("apply_slow"):
					enemy_node.apply_slow(slow_multiplier, slow_duration)

	DungeonPropHelper.hit_destructibles_in_area(tree, global_position, radius, damage, Vector2.ZERO, -1.0, _hit_enemy_ids)


func _draw() -> void:
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	var alpha: float = pow(1.0 - t, 1.3)
	if alpha <= 0.01:
		return

	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 36, Color(ring_color.r, ring_color.g, ring_color.b, 0.35 * alpha), 6.0, false)
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 36, Color(ring_color.r, ring_color.g, ring_color.b, 0.9 * alpha), 2.5, false)
	draw_arc(Vector2.ZERO, maxf(2.0, _current_radius * 0.65), 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.45 * alpha), 1.5, false)
