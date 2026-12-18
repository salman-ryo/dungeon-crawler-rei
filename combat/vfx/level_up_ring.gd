extends Node2D
class_name LevelUpRing
## Expanding golden glow shockwave spawned on level-up that damages and knocks back nearby enemies.

var max_radius: float = 120.0
var duration: float = 0.55
var damage: int = 10
var knockback_multiplier: float = 2.6

var _elapsed: float = 0.0
var _current_radius: float = 6.0
var _hit_enemy_ids: Array[int] = []


func _ready() -> void:
	z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_hit_enemies_in_radius(_current_radius)
	queue_redraw()


func setup(p_damage: int, p_max_radius: float = 120.0, p_duration: float = 0.55, p_knockback_mult: float = 2.6) -> void:
	damage = maxi(1, p_damage)
	max_radius = maxf(24.0, p_max_radius)
	duration = maxf(0.15, p_duration)
	knockback_multiplier = maxf(1.0, p_knockback_mult)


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
		var to_enemy: Vector2 = enemy_node.global_position - global_position
		if to_enemy.length() <= radius:
			_hit_enemy_ids.append(enemy_id)
			var push_dir: Vector2 = to_enemy.normalized() if to_enemy.length_squared() > 0.001 else Vector2.RIGHT
			if enemy_node.has_method("take_damage"):
				enemy_node.take_damage(damage, push_dir, knockback_multiplier)


func _draw() -> void:
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	var alpha: float = pow(1.0 - t, 1.35)
	if alpha <= 0.01:
		return

	# Soft outer golden aura
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 48, Color(1.0, 0.72, 0.16, 0.28 * alpha), 10.0, false)
	# Main bright golden ring
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 48, Color(1.0, 0.92, 0.42, 0.9 * alpha), 3.0, false)
	# Crisp white-gold inner edge
	draw_arc(Vector2.ZERO, maxf(2.0, _current_radius - 2.0), 0.0, TAU, 48, Color(1.0, 0.98, 0.85, 0.65 * alpha), 1.5, false)

	# Trailing secondary shockwave ring
	var inner_radius: float = maxf(2.0, _current_radius * 0.68)
	draw_arc(Vector2.ZERO, inner_radius, 0.0, TAU, 40, Color(1.0, 0.78, 0.24, 0.45 * alpha), 2.0, false)
