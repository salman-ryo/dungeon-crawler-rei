extends Node2D
class_name ElevationComponent
## Fake-3D (2.5D) virtual height component for top-down entities.
## Tracks ground-plane elevation `z >= 0`, vertical velocity, and draws a dynamic
## ground shadow at the entity's true (x, y) foot position.

signal landed(impact_speed: float)
signal elevation_changed(new_z: float)

@export var body_height: float = 18.0
@export var gravity: float = 520.0
@export var shadow_radius_x: float = 9.0
@export var shadow_radius_y: float = 4.0
@export var shadow_offset: Vector2 = Vector2.ZERO
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.36)
@export var shadow_min_scale: float = 0.45
@export var shadow_fade_height: float = 52.0
@export var show_shadow: bool = true

var z: float = 0.0
var z_velocity: float = 0.0
var gravity_scale: float = 1.0
var auto_apply_gravity: bool = true

var _last_drawn_z: float = -1.0


func _ready() -> void:
	z_index = -1
	queue_redraw()


func is_grounded(epsilon: float = 0.01) -> bool:
	return z <= epsilon


func is_airborne(epsilon: float = 0.01) -> bool:
	return z > epsilon


func get_z_min() -> float:
	return z


func get_z_max() -> float:
	return z + body_height


func jump(initial_velocity: float) -> void:
	z_velocity = initial_velocity
	if z <= 0.0:
		z = 0.01
	elevation_changed.emit(z)
	queue_redraw()


func set_z(new_z: float) -> void:
	var clamped: float = maxf(0.0, new_z)
	if is_equal_approx(clamped, z):
		return
	z = clamped
	elevation_changed.emit(z)
	queue_redraw()


func reset() -> void:
	z = 0.0
	z_velocity = 0.0
	gravity_scale = 1.0
	elevation_changed.emit(z)
	queue_redraw()


func update_physics(delta: float) -> void:
	if not auto_apply_gravity:
		if not is_equal_approx(z, _last_drawn_z):
			queue_redraw()
		return

	if z > 0.0 or z_velocity > 0.0:
		z_velocity -= gravity * gravity_scale * delta
		z += z_velocity * delta
		if z <= 0.0:
			var impact_speed: float = absf(z_velocity)
			z = 0.0
			z_velocity = 0.0
			gravity_scale = 1.0
			elevation_changed.emit(z)
			landed.emit(impact_speed)
			queue_redraw()
			return
		elevation_changed.emit(z)
		queue_redraw()


func _draw() -> void:
	if not show_shadow:
		_last_drawn_z = z
		return
	_last_drawn_z = z
	var t: float = clampf(z / maxf(1.0, shadow_fade_height), 0.0, 1.0)
	var scale_factor: float = lerpf(1.0, shadow_min_scale, t)
	var col := Color(shadow_color.r, shadow_color.g, shadow_color.b, shadow_color.a * lerpf(1.0, 0.45, t))
	var rx: float = shadow_radius_x * scale_factor
	var ry: float = shadow_radius_y * scale_factor
	var pts := PackedVector2Array()
	const SEGMENTS: int = 16
	pts.resize(SEGMENTS)
	for i in SEGMENTS:
		var ang: float = TAU * float(i) / float(SEGMENTS)
		pts[i] = shadow_offset + Vector2(cos(ang) * rx, sin(ang) * ry)
	draw_colored_polygon(pts, col)


static func overlaps_band(a_min: float, a_max: float, b_min: float, b_max: float) -> bool:
	return a_min <= b_max and b_min <= a_max
