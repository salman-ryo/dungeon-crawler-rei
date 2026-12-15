extends Node2D
class_name EnemyProjectile
## Reusable enemy projectile supporting arrows, spinning thrown axes, and elemental energy bolts.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const PlayerScript = preload("res://scripts/player/player.gd")

enum Style {
	ENERGY_ORB,
	ARROW,
	THROWN_AXE,
}

var direction: Vector2 = Vector2.RIGHT
var speed: float = 155.0
var damage: int = 10
var element: ElementType.Element = ElementType.Element.PHYSICAL
var status_procs: Array[StatusProcData] = []
var source_node: Node = null
var style: Style = Style.ENERGY_ORB
var hit_radius: float = 9.0
var lifetime: float = 2.2

var _elapsed: float = 0.0
var _spin_angle: float = 0.0


func setup(
	p_dir: Vector2,
	p_speed: float,
	p_damage: int,
	p_element: ElementType.Element = ElementType.Element.PHYSICAL,
	p_style: Style = Style.ENERGY_ORB,
	p_procs: Array[StatusProcData] = [],
	p_source: Node = null
) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	speed = maxf(40.0, p_speed)
	damage = maxi(1, p_damage)
	element = p_element
	style = p_style
	status_procs = p_procs.duplicate()
	source_node = p_source
	rotation = direction.angle()


func _ready() -> void:
	z_index = 2
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
		return

	if style == Style.THROWN_AXE:
		_spin_angle += delta * 16.0
		queue_redraw()

	var step: Vector2 = direction * speed * delta
	var space_state := get_world_2d().direct_space_state
	if space_state != null:
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit: Dictionary = space_state.intersect_ray(query)
		if not hit.is_empty():
			var collider: Object = hit.get("collider")
			if collider != null and not (collider as Node).is_in_group("enemies") and not (collider is PlayerScript):
				queue_free()
				return

	global_position += step
	_check_player_hit()


func _check_player_hit() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("player"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var p_node := node as Node2D
		if p_node.has_method("is_dead") and p_node.is_dead():
			continue
		if p_node.global_position.distance_to(global_position) <= hit_radius + 6.0:
			if p_node.has_method("take_damage_packet"):
				var packet := DamagePacket.create_elemental(element, damage, direction, 0.85, source_node)
				for proc in status_procs:
					packet.add_proc(proc)
				p_node.take_damage_packet(packet)
			elif p_node.has_method("take_damage"):
				p_node.take_damage(damage, direction)
			queue_free()
			return


func _draw() -> void:
	var col: Color = ElementType.get_color(element)
	match style:
		Style.ARROW:
			draw_line(Vector2(-6, 0), Vector2(4, 0), col, 2.0, false)
			draw_polygon(PackedVector2Array([Vector2(7, 0), Vector2(2, -3), Vector2(2, 3)]), PackedColorArray([Color.WHITE, col, col]))
		Style.THROWN_AXE:
			var c: float = cos(_spin_angle)
			var s: float = sin(_spin_angle)
			var rot := func(v: Vector2) -> Vector2:
				return Vector2(v.x * c - v.y * s, v.x * s + v.y * c)
			draw_line(rot.call(Vector2(-5, 0)), rot.call(Vector2(5, 0)), Color(0.55, 0.36, 0.2), 2.0, false)
			draw_polygon(
				PackedVector2Array([rot.call(Vector2(1, -5)), rot.call(Vector2(6, -3)), rot.call(Vector2(6, 3)), rot.call(Vector2(1, 5))]),
				PackedColorArray([col, Color.WHITE, Color.WHITE, col])
			)
		_:
			draw_circle(Vector2.ZERO, 5.0, Color(col.r, col.g, col.b, 0.4))
			draw_circle(Vector2.ZERO, 3.0, col)
			draw_circle(Vector2(1, 0), 1.5, Color.WHITE)
