extends Control
class_name SkillTreeCanvas
## Scrollable canvas that draws crisp 2px pixel-aligned prerequisite lines behind SkillSlot nodes.

const COLOR_LOCKED := Color(0.24, 0.27, 0.36, 0.85)
const COLOR_UNLOCKED := Color(0.42, 0.88, 1.0, 0.95)
const COLOR_BACKING := Color(0.05, 0.06, 0.09, 0.92)

var _connections: Array[Dictionary] = []


func set_connections(connections: Array[Dictionary]) -> void:
	_connections = connections
	queue_redraw()


func _draw() -> void:
	if _connections.is_empty():
		return

	var origin: Vector2 = global_position
	for conn in _connections:
		var from_slot: Control = conn.get("from", null) as Control
		var to_slot: Control = conn.get("to", null) as Control
		if not is_instance_valid(from_slot) or not is_instance_valid(to_slot):
			continue

		var from_rect: Rect2 = from_slot.get_global_rect()
		var to_rect: Rect2 = to_slot.get_global_rect()

		# Prerequisite is lower in the bottom-to-top tree; connect its top-center to child's bottom-center.
		var start: Vector2 = Vector2(
			roundf(from_rect.get_center().x - origin.x),
			roundf(from_rect.position.y - origin.y)
		)
		var finish: Vector2 = Vector2(
			roundf(to_rect.get_center().x - origin.x),
			roundf(to_rect.position.y + to_rect.size.y - origin.y)
		)

		var line_color: Color = COLOR_UNLOCKED if bool(conn.get("unlocked", false)) else COLOR_LOCKED

		if absf(start.x - finish.x) < 1.0:
			draw_line(start, finish, COLOR_BACKING, 4.0)
			draw_line(start, finish, line_color, 2.0)
		else:
			var mid_y: float = roundf((start.y + finish.y) * 0.5)
			var pts := PackedVector2Array([
				start,
				Vector2(start.x, mid_y),
				Vector2(finish.x, mid_y),
				finish,
			])
			draw_polyline(pts, COLOR_BACKING, 4.0)
			draw_polyline(pts, line_color, 2.0)
