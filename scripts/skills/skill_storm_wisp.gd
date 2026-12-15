extends Node2D
class_name SkillStormWisp
## Autonomous storm wisp summoned by Summon Storm; chases nearby enemies and strikes with Lightning.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")

var owner_node: Node2D = null
var duration: float = 7.0
var damage: int = 16
var strike_interval: float = 0.75
var shock_chance: float = 0.45

var _strike_timer: float = 0.25
var _pulse: float = 0.0
var _bolt_points: PackedVector2Array = PackedVector2Array()
var _bolt_timer: float = 0.0


func _process(delta: float) -> void:
	duration -= delta
	if duration <= 0.0 or not is_instance_valid(owner_node):
		queue_free()
		return

	_pulse += delta * 6.0
	if _bolt_timer > 0.0:
		_bolt_timer -= delta
		if _bolt_timer <= 0.0:
			_bolt_points.clear()

	var target: Node2D = _find_nearest_enemy(160.0)
	var dest: Vector2 = owner_node.global_position + Vector2(0, -24)
	if is_instance_valid(target):
		dest = target.global_position + Vector2(0, -20)
	global_position = global_position.lerp(dest, clampf(delta * 4.5, 0.0, 1.0))

	_strike_timer -= delta
	if _strike_timer <= 0.0 and is_instance_valid(target):
		_strike_timer = strike_interval
		_strike_target(target)

	queue_redraw()


func _find_nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = e as Node2D
	return best


func _strike_target(target: Node2D) -> void:
	var local_end: Vector2 = target.global_position + Vector2(0, -8) - global_position
	var mid: Vector2 = local_end * 0.5 + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	_bolt_points = PackedVector2Array([Vector2.ZERO, mid, local_end])
	_bolt_timer = 0.14

	if target.has_method("take_damage_packet"):
		var pkt := DamagePacket.create_elemental(ElementType.Element.LIGHTNING, damage, Vector2.ZERO, 0.2, owner_node, true)
		pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.SHOCK, shock_chance, 0.2, 2.5))
		target.take_damage_packet(pkt)
	elif target.has_method("take_damage"):
		target.take_damage(damage, Vector2.ZERO)


func _draw() -> void:
	var r: float = 5.0 + sin(_pulse) * 1.2
	draw_circle(Vector2.ZERO, r + 3.0, Color(1.0, 0.88, 0.28, 0.3))
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.92, 0.45, 0.95))
	draw_circle(Vector2.ZERO, 2.0, Color.WHITE)
	if _bolt_points.size() >= 2:
		draw_polyline(_bolt_points, Color(0.75, 0.94, 1.0, 0.95), 2.0)
