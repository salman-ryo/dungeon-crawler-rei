extends Node2D
class_name AttackTelegraph
## Ground-level ARPG attack telegraph renderer during Enemy WINDUP.
## Real gameplay displays modern filled danger zones (charge lanes, AoE rings, fan cones, drop targets)
## only for boss, mini-boss, and high-impact special skills.
## Basic enemy attack aim/range lines are hidden in gameplay and toggled via DevTools (F9).

const ElementType = preload("res://combat/element_type.gd")

enum ShapeMode {
	DEV_LINE,
	CHARGE_LANE,
	AOE_CIRCLE,
	CONE_FAN,
	TARGET_ZONE,
}

var mode: ShapeMode = ShapeMode.DEV_LINE
var direction: Vector2 = Vector2.RIGHT
var length_or_radius: float = 34.0
var half_width: float = 12.0
var half_angle: float = 0.45
var is_ranged_aim: bool = false
var is_locked: bool = false
var duration: float = 0.4
var color: Color = Color(0.96, 0.26, 0.20, 1.0)
var _elapsed: float = 0.0
var _active: bool = false
var _auto_free_on_complete: bool = false


func _ready() -> void:
	z_index = -1
	var dev := get_node_or_null("/root/DevTools")
	if is_instance_valid(dev) and dev.has_signal("attack_debug_lines_changed"):
		dev.connect("attack_debug_lines_changed", _on_dev_debug_toggled)


func is_dev_debug_enabled() -> bool:
	var dev := get_node_or_null("/root/DevTools")
	return is_instance_valid(dev) and dev.has_method("should_show_attack_debug_lines") and bool(dev.call("should_show_attack_debug_lines"))


func _on_dev_debug_toggled(_enabled: bool) -> void:
	if _active and mode == ShapeMode.DEV_LINE:
		visible = is_dev_debug_enabled()
		if visible:
			queue_redraw()


func _resolve_color(element: ElementType.Element) -> Color:
	if element == ElementType.Element.PHYSICAL:
		return Color(0.96, 0.26, 0.20, 1.0)
	var c: Color = ElementType.get_color(element)
	# Keep elemental telegraphs vivid against dark dungeon floors.
	return Color(clampf(c.r * 1.08, 0.25, 1.0), clampf(c.g * 1.08, 0.20, 1.0), clampf(c.b * 1.08, 0.20, 1.0), 1.0)


func _begin(p_mode: ShapeMode, p_duration: float, element: ElementType.Element) -> void:
	mode = p_mode
	duration = maxf(0.05, p_duration)
	color = _resolve_color(element)
	_elapsed = 0.0
	_active = true
	z_index = -1
	if mode == ShapeMode.DEV_LINE:
		visible = is_dev_debug_enabled()
	else:
		visible = true
	queue_redraw()


## Dev-only raw debug line for normal melee/ranged aim inspection (hidden unless F9 is ON).
func show_line(
	p_dir: Vector2,
	p_length: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.PHYSICAL,
	p_is_ranged: bool = false
) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	length_or_radius = maxf(16.0, p_length)
	is_ranged_aim = p_is_ranged
	is_locked = false
	_begin(ShapeMode.DEV_LINE, p_duration, element)


func update_line_direction(p_dir: Vector2, p_locked: bool = false) -> void:
	if not _active or (mode != ShapeMode.DEV_LINE and mode != ShapeMode.CONE_FAN and mode != ShapeMode.CHARGE_LANE):
		return
	if p_dir != Vector2.ZERO:
		direction = p_dir.normalized()
	is_locked = p_locked
	if visible:
		queue_redraw()


## Bordered rectangular charge lane with directional chevrons and advancing fill.
func show_charge_lane(
	p_dir: Vector2,
	p_length: float,
	p_half_width: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.PHYSICAL
) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	length_or_radius = maxf(24.0, p_length)
	half_width = maxf(6.0, p_half_width)
	is_ranged_aim = false
	is_locked = true
	_begin(ShapeMode.CHARGE_LANE, p_duration, element)


## Expanding radial AoE danger zone (ring border + tinted footprint + filling inner wave).
func show_aoe(
	p_radius: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.PHYSICAL
) -> void:
	length_or_radius = maxf(16.0, p_radius)
	is_ranged_aim = false
	is_locked = true
	_begin(ShapeMode.AOE_CIRCLE, p_duration, element)


## Directional fan / cone sector for spread volleys, dragon breath, and boss cleaves.
func show_cone(
	p_dir: Vector2,
	p_radius: float,
	p_half_angle_rad: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.PHYSICAL
) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	length_or_radius = maxf(20.0, p_radius)
	half_angle = clampf(p_half_angle_rad, 0.08, PI * 0.85)
	is_ranged_aim = false
	is_locked = true
	_begin(ShapeMode.CONE_FAN, p_duration, element)


## Stationary ground impact zone (e.g., Dragon meteor drop or boss bombardment target).
func show_target_zone(
	p_radius: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.FIRE,
	auto_free: bool = false
) -> void:
	length_or_radius = maxf(14.0, p_radius)
	is_ranged_aim = false
	is_locked = true
	_auto_free_on_complete = auto_free
	_begin(ShapeMode.TARGET_ZONE, p_duration, element)


## Spawns a standalone world-space ground target zone on parent_node and returns it.
static func spawn_ground_target(
	parent_node: Node,
	world_pos: Vector2,
	p_radius: float,
	p_duration: float,
	element: ElementType.Element = ElementType.Element.FIRE
) -> AttackTelegraph:
	if not is_instance_valid(parent_node):
		return null
	var tele := AttackTelegraph.new()
	tele.global_position = world_pos
	parent_node.add_child(tele)
	tele.show_target_zone(p_radius, p_duration, element, true)
	return tele


func hide_telegraph() -> void:
	_active = false
	visible = false
	_auto_free_on_complete = false


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _auto_free_on_complete and _elapsed >= duration:
		queue_free()
		return
	if visible:
		queue_redraw()


func _draw() -> void:
	if not _active or not visible:
		return

	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	var climax: float = clampf((t - 0.84) / 0.16, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 22.0)
	var border_col := color.lerp(Color(1.0, 0.94, 0.72, 1.0), climax * 0.65)

	match mode:
		ShapeMode.DEV_LINE:
			_draw_dev_line(t)
		ShapeMode.CHARGE_LANE:
			_draw_charge_lane(t, climax, pulse, border_col)
		ShapeMode.AOE_CIRCLE:
			_draw_aoe_circle(t, climax, border_col)
		ShapeMode.CONE_FAN:
			_draw_cone_fan(t, climax, border_col)
		ShapeMode.TARGET_ZONE:
			_draw_target_zone(t, climax, pulse, border_col)


func _draw_dev_line(t: float) -> void:
	var end_pt: Vector2 = direction * length_or_radius
	var fill_pt: Vector2 = direction * (length_or_radius * t)
	if is_ranged_aim:
		var base_col := Color(1.0, 0.92, 0.55, 0.85) if is_locked else Color(color.r, color.g, color.b, 0.42)
		draw_line(Vector2.ZERO, end_pt, base_col, 1.2 if is_locked else 1.0, false)
		draw_line(Vector2.ZERO, fill_pt, Color(color.r, color.g, color.b, 0.85), 1.8, false)
		if is_locked:
			draw_circle(end_pt, 2.5, Color(1.0, 0.95, 0.7, 0.85))
	else:
		draw_line(Vector2.ZERO, end_pt, Color(color.r, color.g, color.b, 0.35), 4.0, false)
		draw_line(Vector2.ZERO, fill_pt, Color(color.r, color.g, color.b, 0.78), 2.0, false)
		draw_circle(end_pt, 2.2, Color(1.0, 1.0, 1.0, 0.55 * t))


func _draw_charge_lane(t: float, climax: float, pulse: float, border_col: Color) -> void:
	var fwd: Vector2 = direction
	var side: Vector2 = Vector2(-fwd.y, fwd.x) * half_width
	var p0: Vector2 = side
	var p1: Vector2 = fwd * length_or_radius + side
	var p2: Vector2 = fwd * length_or_radius - side
	var p3: Vector2 = -side

	# Base danger footprint
	draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), Color(color.r, color.g, color.b, 0.16 + 0.10 * climax))

	# Advancing charge fill
	var fill_len: float = maxf(2.0, length_or_radius * t)
	var f1: Vector2 = fwd * fill_len + side
	var f2: Vector2 = fwd * fill_len - side
	draw_colored_polygon(PackedVector2Array([p0, f1, f2, p3]), Color(color.r, color.g, color.b, 0.28 + 0.16 * climax))
	draw_line(f1, f2, Color(border_col.r, border_col.g, border_col.b, 0.85), 1.5, false)

	# Directional chevrons inside the lane
	var chev_span: float = maxf(3.0, half_width * 0.52)
	var chev_count: int = maxi(2, int(length_or_radius / 26.0))
	var scroll: float = fmod(_elapsed * 3.0, 1.0)
	for i in range(chev_count):
		var frac: float = (float(i) + scroll) / float(chev_count)
		if frac > 0.92:
			continue
		var d: float = frac * (length_or_radius - 6.0) + 4.0
		var tip: Vector2 = fwd * (d + 4.5)
		var w_a: Vector2 = fwd * d + Vector2(-fwd.y, fwd.x) * chev_span
		var w_b: Vector2 = fwd * d - Vector2(-fwd.y, fwd.x) * chev_span
		var alpha: float = (0.42 + 0.35 * pulse) * (1.0 if d <= fill_len else 0.55)
		draw_line(w_a, tip, Color(border_col.r, border_col.g, border_col.b, alpha), 1.2, false)
		draw_line(w_b, tip, Color(border_col.r, border_col.g, border_col.b, alpha), 1.2, false)

	# Outer crisp border
	var outline := PackedVector2Array([p0, p1, p2, p3, p0])
	draw_polyline(outline, Color(border_col.r, border_col.g, border_col.b, 0.82), 1.4, false)


func _draw_aoe_circle(t: float, climax: float, border_col: Color) -> void:
	# Base danger footprint + crisp outer perimeter
	draw_circle(Vector2.ZERO, length_or_radius, Color(color.r, color.g, color.b, 0.15 + 0.10 * climax))
	draw_arc(Vector2.ZERO, length_or_radius, 0.0, TAU, 32, Color(border_col.r, border_col.g, border_col.b, 0.84), 1.5, false)

	# Expanding inner fill wave
	var cur_r: float = maxf(2.0, length_or_radius * t)
	draw_circle(Vector2.ZERO, cur_r, Color(color.r, color.g, color.b, 0.25 + 0.16 * climax))
	draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 28, Color(border_col.r, border_col.g, border_col.b, 0.72), 1.2, false)


func _draw_cone_fan(t: float, climax: float, border_col: Color) -> void:
	var base_ang: float = direction.angle()
	var start_ang: float = base_ang - half_angle
	var end_ang: float = base_ang + half_angle
	var segs: int = maxi(8, int(roundf((half_angle * 2.0) / 0.16)))

	var outer_pts := PackedVector2Array([Vector2.ZERO])
	var fill_pts := PackedVector2Array([Vector2.ZERO])
	var cur_r: float = maxf(3.0, length_or_radius * t)
	for i in range(segs + 1):
		var frac: float = float(i) / float(segs)
		var ang: float = lerpf(start_ang, end_ang, frac)
		var dir_v := Vector2(cos(ang), sin(ang))
		outer_pts.append(dir_v * length_or_radius)
		fill_pts.append(dir_v * cur_r)

	draw_colored_polygon(outer_pts, Color(color.r, color.g, color.b, 0.15 + 0.09 * climax))
	draw_colored_polygon(fill_pts, Color(color.r, color.g, color.b, 0.27 + 0.16 * climax))

	# Outer border lines & arc
	var side_a: Vector2 = Vector2(cos(start_ang), sin(start_ang)) * length_or_radius
	var side_b: Vector2 = Vector2(cos(end_ang), sin(end_ang)) * length_or_radius
	var bc := Color(border_col.r, border_col.g, border_col.b, 0.84)
	draw_line(Vector2.ZERO, side_a, bc, 1.3, false)
	draw_line(Vector2.ZERO, side_b, bc, 1.3, false)
	draw_arc(Vector2.ZERO, length_or_radius, start_ang, end_ang, segs, bc, 1.5, false)
	draw_arc(Vector2.ZERO, cur_r, start_ang, end_ang, segs, Color(border_col.r, border_col.g, border_col.b, 0.72), 1.2, false)


func _draw_target_zone(t: float, climax: float, pulse: float, border_col: Color) -> void:
	draw_circle(Vector2.ZERO, length_or_radius, Color(color.r, color.g, color.b, 0.16 + 0.10 * climax))
	draw_arc(Vector2.ZERO, length_or_radius, 0.0, TAU, 28, Color(border_col.r, border_col.g, border_col.b, 0.86), 1.5, false)

	var cur_r: float = maxf(2.0, length_or_radius * t)
	draw_circle(Vector2.ZERO, cur_r, Color(color.r, color.g, color.b, 0.28 + 0.18 * climax))
	draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 24, Color(border_col.r, border_col.g, border_col.b, 0.78), 1.2, false)

	# Subtle impact crosshair
	var cross_r: float = minf(6.0, length_or_radius * 0.28)
	var cross_col := Color(border_col.r, border_col.g, border_col.b, 0.55 + 0.35 * pulse)
	draw_line(Vector2(-cross_r, 0.0), Vector2(cross_r, 0.0), cross_col, 1.1, false)
	draw_line(Vector2(0.0, -cross_r), Vector2(0.0, cross_r), cross_col, 1.1, false)
	draw_arc(Vector2.ZERO, cross_r * 0.7, 0.0, TAU, 12, cross_col, 1.0, false)
