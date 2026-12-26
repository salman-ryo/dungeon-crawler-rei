extends Node2D
class_name SkillTargetReticle
## Pixel-crisp ground AoE target indicator for ranged ground-targeted skills.
## Draws an outer max-cast-range ring around the caster and a movable AoE coverage circle.

var caster: Node2D = null
var target_radius: float = 72.0
var max_cast_range: float = 150.0
var accent_color: Color = Color(1.0, 0.5, 0.2, 1.0)
var target_world_pos: Vector2 = Vector2.ZERO
var is_at_max_range: bool = false

var _pulse_time: float = 0.0


func setup(p_caster: Node2D, p_target_radius: float, p_max_range: float, p_color: Color) -> void:
	caster = p_caster
	target_radius = maxf(12.0, p_target_radius)
	max_cast_range = maxf(target_radius, p_max_range)
	accent_color = p_color
	target_world_pos = p_caster.global_position if is_instance_valid(p_caster) else Vector2.ZERO
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func update_target(p_world_pos: Vector2, p_at_max: bool) -> void:
	target_world_pos = p_world_pos
	is_at_max_range = p_at_max
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta * 4.5
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(caster):
		return

	var caster_local: Vector2 = to_local(caster.global_position)
	var target_local: Vector2 = to_local(target_world_pos)
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time)

	# 1. Outer max cast range boundary (dashed pixel ring centered on caster)
	if max_cast_range > 0.0:
		var range_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.28 if not is_at_max_range else 0.45)
		_draw_dashed_circle(caster_local, max_cast_range, 36, range_col, 1.0)

	# 2. Subtle tether from caster to reticle when moved away from feet
	var offset_len: float = caster_local.distance_to(target_local)
	if offset_len > 8.0:
		var tether_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.30)
		draw_dashed_line(caster_local, target_local, tether_col, 1.0, 4.0)

	# 3. AoE coverage fill + crisp perimeter ring
	var fill_alpha: float = lerpf(0.14, 0.24, pulse)
	var fill_col := Color(accent_color.r, accent_color.g, accent_color.b, fill_alpha)
	draw_circle(target_local, target_radius, fill_col)

	var ring_col := accent_color.lightened(0.25 * pulse)
	ring_col.a = 0.92
	draw_arc(target_local, target_radius, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.55), 3.0)
	draw_arc(target_local, target_radius, 0.0, TAU, 48, ring_col, 1.5)

	# 4. Inner rotating rune ring & cardinal crosshair ticks
	var inner_r: float = maxf(6.0, target_radius * 0.28)
	var rot_offset: float = _pulse_time * 0.35
	_draw_dashed_circle(target_local, inner_r, 12, Color(ring_col.r, ring_col.g, ring_col.b, 0.65), 1.0, rot_offset)

	var tick_inner: float = target_radius - 5.0
	var tick_outer: float = target_radius + 3.0
	for i in range(4):
		var a: float = float(i) * (PI * 0.5)
		var dir := Vector2(cos(a), sin(a))
		draw_line(target_local + dir * tick_inner, target_local + dir * tick_outer, ring_col, 1.5)

	# Center pip
	draw_circle(target_local, 2.5, Color(1.0, 1.0, 1.0, 0.9))


func _draw_dashed_circle(center: Vector2, radius: float, segments: int, color: Color, width: float, angle_offset: float = 0.0) -> void:
	var step: float = TAU / float(maxi(4, segments))
	for i in range(segments):
		if i % 2 == 1:
			continue
		var a0: float = angle_offset + float(i) * step
		var a1: float = angle_offset + (float(i) + 0.65) * step
		draw_arc(center, radius, a0, a1, 3, color, width)
