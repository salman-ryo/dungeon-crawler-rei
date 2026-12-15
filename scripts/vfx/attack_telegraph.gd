extends Node2D
class_name AttackTelegraph
## Ground-level attack warning indicator during Enemy WINDUP (directional lunge line or AoE slam ring).

const ElementType = preload("res://scripts/combat/element_type.gd")

var direction: Vector2 = Vector2.RIGHT
var length_or_radius: float = 34.0
var is_aoe: bool = false
var duration: float = 0.4
var color: Color = Color(1.0, 0.35, 0.25, 0.75)
var _elapsed: float = 0.0
var _active: bool = false


func show_line(p_dir: Vector2, p_length: float, p_duration: float, element: ElementType.Element = ElementType.Element.PHYSICAL) -> void:
	direction = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	length_or_radius = maxf(16.0, p_length)
	is_aoe = false
	duration = maxf(0.05, p_duration)
	color = Color(1.0, 0.38, 0.28, 0.75) if element == ElementType.Element.PHYSICAL else ElementType.get_color(element)
	_elapsed = 0.0
	_active = true
	visible = true
	z_index = -1
	queue_redraw()


func show_aoe(p_radius: float, p_duration: float, element: ElementType.Element = ElementType.Element.PHYSICAL) -> void:
	length_or_radius = maxf(16.0, p_radius)
	is_aoe = true
	duration = maxf(0.05, p_duration)
	color = Color(1.0, 0.38, 0.28, 0.75) if element == ElementType.Element.PHYSICAL else ElementType.get_color(element)
	_elapsed = 0.0
	_active = true
	visible = true
	z_index = -1
	queue_redraw()


func hide_telegraph() -> void:
	_active = false
	visible = false


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	if is_aoe:
		draw_arc(Vector2.ZERO, length_or_radius, 0.0, TAU, 28, Color(color.r, color.g, color.b, 0.65), 1.5, false)
		draw_circle(Vector2.ZERO, length_or_radius * t, Color(color.r, color.g, color.b, 0.22))
	else:
		var end_pt: Vector2 = direction * length_or_radius
		var fill_pt: Vector2 = direction * (length_or_radius * t)
		draw_line(Vector2.ZERO, end_pt, Color(color.r, color.g, color.b, 0.35), 4.0, false)
		draw_line(Vector2.ZERO, fill_pt, Color(color.r, color.g, color.b, 0.78), 2.0, false)
		draw_circle(end_pt, 2.5, Color(1.0, 1.0, 1.0, 0.55 * t))
