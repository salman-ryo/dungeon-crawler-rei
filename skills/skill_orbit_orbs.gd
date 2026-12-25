extends Node2D
class_name SkillOrbitOrbs
## Orbiting elemental spheres (Fire Elemental, Poison Orbs) or protective barrier (Guardian).

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")

var target_node: Node2D = null
var orb_count: int = 3
var orbit_radius: float = 48.0
var hit_cooldown: float = 0.50
var duration: float = 6.0
var damage_per_hit: int = 8
var element: ElementType.Element = ElementType.Element.FIRE
var status_proc: StatusProcData = null
var orb_color: Color = Color(1.0, 0.45, 0.18, 1.0)
var is_barrier: bool = false

var _angle: float = 0.0
var _tick_timer: float = 0.0
var _hit_cooldowns: Dictionary = {}


func _process(delta: float) -> void:
	if not is_instance_valid(target_node) or (target_node.has_method("is_dead") and target_node.is_dead()):
		queue_free()
		return

	duration -= delta
	if duration <= 0.0:
		queue_free()
		return

	global_position = target_node.global_position + Vector2(0, -10)
	_angle += delta * (2.6 if is_barrier else 3.8)
	queue_redraw()

	if is_barrier:
		return

	for key in _hit_cooldowns.keys():
		var rem: float = float(_hit_cooldowns[key]) - delta
		if rem <= 0.0:
			_hit_cooldowns.erase(key)
		else:
			_hit_cooldowns[key] = rem

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = 0.12
		_check_orb_hits()


func _check_orb_hits() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return
	for i in range(orb_count):
		var a: float = _angle + (TAU * float(i) / float(maxi(1, orb_count)))
		var orb_pos: Vector2 = global_position + Vector2(cos(a), sin(a)) * orbit_radius
		for e in enemies:
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			if e.has_method("is_dead") and e.is_dead():
				continue
			var eid: int = e.get_instance_id()
			if _hit_cooldowns.has(eid):
				continue
			var reach_bonus: float = float(e.call("get_reach_bonus")) if e.has_method("get_reach_bonus") else 0.0
			if orb_pos.distance_to((e as Node2D).global_position + Vector2(0, -8)) <= 16.0 + reach_bonus:
				_hit_cooldowns[eid] = hit_cooldown
				if e.has_method("take_damage_packet"):
					var kb: Vector2 = ((e as Node2D).global_position - target_node.global_position).normalized()
					var pkt := DamagePacket.create_elemental(element, damage_per_hit, kb, 0.3, target_node, true)
					if status_proc != null:
						pkt.add_proc(status_proc)
					e.take_damage_packet(pkt)
				elif e.has_method("take_damage"):
					e.take_damage(damage_per_hit, Vector2.ZERO)


func _draw() -> void:
	if is_barrier:
		draw_arc(Vector2.ZERO, orbit_radius, 0.0, TAU, 28, Color(orb_color.r, orb_color.g, orb_color.b, 0.45), 2.5)
		for i in range(4):
			var a: float = _angle + (TAU * float(i) / 4.0)
			var p := Vector2(cos(a), sin(a)) * orbit_radius
			draw_circle(p, 3.0, orb_color)
		return

	for i in range(orb_count):
		var a: float = _angle + (TAU * float(i) / float(maxi(1, orb_count)))
		var p := Vector2(cos(a), sin(a)) * orbit_radius
		draw_circle(p, 5.5, Color(orb_color.r, orb_color.g, orb_color.b, 0.35))
		draw_circle(p, 3.5, orb_color)
		draw_circle(p, 1.5, Color.WHITE)
