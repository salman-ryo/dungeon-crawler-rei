extends Node2D
class_name SkillProjectile
## Lightweight directional projectile for active skills (Arcane Bolt, Shockwave Thrust).

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

var direction: Vector2 = Vector2.RIGHT
var speed: float = 240.0
var damage: int = 14
var knockback_multiplier: float = 1.0
var hit_radius: float = 12.0
var lifetime: float = 1.1
var piercing: bool = false
var projectile_color: Color = Color(0.4, 0.72, 1.0, 1.0)
var element: ElementType.Element = ElementType.Element.PHYSICAL
var crit_chance: float = 0.0
var status_procs: Array[StatusProcData] = []
var source_node: Node = null

var _elapsed: float = 0.0
var _hit_enemy_ids: Array[int] = []


func setup(
	p_dir: Vector2,
	p_speed: float,
	p_damage: int,
	p_color: Color,
	p_piercing: bool = false,
	p_hit_radius: float = 12.0,
	p_knockback_mult: float = 1.0,
	p_lifetime: float = 1.1
) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	speed = maxf(40.0, p_speed)
	damage = maxi(1, p_damage)
	projectile_color = p_color
	piercing = p_piercing
	hit_radius = maxf(6.0, p_hit_radius)
	knockback_multiplier = maxf(0.0, p_knockback_mult)
	lifetime = maxf(0.15, p_lifetime)
	rotation = direction.angle()


func _ready() -> void:
	z_index = 2
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
		return

	var step: Vector2 = direction * speed * delta
	var space_state := get_world_2d().direct_space_state
	if space_state != null:
		var excluded: Array[RID] = []
		for _attempt in range(4):
			var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			query.exclude = excluded
			var hit: Dictionary = space_state.intersect_ray(query)
			if hit.is_empty():
				break
			var collider: Object = hit.get("collider")
			if collider == null:
				break
			var col_node := collider as Node
			if col_node.is_in_group("enemies") or col_node.is_in_group("player") or (col_node is TileMapLayer and col_node.name == "WaterLayer"):
				excluded.append(hit.get("rid"))
				continue
			var col_parent := col_node.get_parent()
			if is_instance_valid(col_parent) and col_parent is DungeonPropHelper and col_parent.is_destructible_alive():
				var pid: int = col_parent.get_instance_id()
				if not _hit_enemy_ids.has(pid):
					_hit_enemy_ids.append(pid)
					col_parent.apply_prop_damage(maxi(1, damage))
				if not piercing:
					queue_free()
					return
				excluded.append(hit.get("rid"))
				continue
			queue_free()
			return

	global_position += step
	_check_enemy_hits()


func _check_enemy_hits() -> void:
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
		var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
		var e_z: float = float(enemy_node.call("get_elevation_z")) if enemy_node.has_method("get_elevation_z") else 0.0
		var target_pos: Vector2 = enemy_node.global_position + Vector2(0.0, -10.0 - e_z)
		if target_pos.distance_to(global_position) <= hit_radius + reach_bonus:
			_hit_enemy_ids.append(enemy_id)
			if enemy_node.has_method("take_damage_packet"):
				var packet := DamagePacket.create_elemental(element, damage, direction, knockback_multiplier, source_node, true)
				packet.crit_chance = crit_chance
				for proc in status_procs:
					packet.add_proc(proc)
				enemy_node.take_damage_packet(packet)
			elif enemy_node.has_method("take_damage"):
				enemy_node.take_damage(damage, direction, knockback_multiplier)
			if not piercing:
				queue_free()
				return

	DungeonPropHelper.hit_destructibles_in_area(tree, global_position, hit_radius, damage, Vector2.ZERO, -1.0, _hit_enemy_ids)


func _draw() -> void:
	if piercing:
		draw_arc(Vector2.ZERO, hit_radius * 0.8, -0.9, 0.9, 12, Color(projectile_color.r, projectile_color.g, projectile_color.b, 0.95), 4.0, false)
		draw_arc(Vector2(-3, 0), hit_radius * 0.65, -0.75, 0.75, 10, Color(1.0, 1.0, 1.0, 0.7), 2.0, false)
	else:
		draw_circle(Vector2.ZERO, 4.5, Color(projectile_color.r, projectile_color.g, projectile_color.b, 0.45))
		draw_circle(Vector2.ZERO, 2.8, projectile_color)
		draw_circle(Vector2(1, 0), 1.5, Color.WHITE)
