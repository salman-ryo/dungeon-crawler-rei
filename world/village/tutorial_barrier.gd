extends StaticBody2D
class_name TutorialBarrier
## Reusable visual + physical energy barrier that blocks movement during scripted
## tutorial encounters and dissolves smoothly once cleared.

@export var barrier_size: Vector2 = Vector2(20.0, 56.0)
@export var barrier_color: Color = Color(0.35, 0.85, 1.0, 0.88)

var _sealed: bool = true
var _pulse_time: float = 0.0
var _dissolving: bool = false
var _shape: CollisionShape2D = null


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	z_index = 2
	_ensure_collision()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	queue_redraw()


func _ensure_collision() -> void:
	_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "CollisionShape2D"
		add_child(_shape)
	if _shape.shape == null:
		var rect := RectangleShape2D.new()
		rect.size = barrier_size
		_shape.shape = rect
	elif _shape.shape is RectangleShape2D:
		(_shape.shape as RectangleShape2D).size = barrier_size


func set_sealed(active: bool) -> void:
	_sealed = active
	_dissolving = false
	visible = active
	modulate = Color.WHITE
	scale = Vector2.ONE
	if is_instance_valid(_shape):
		_shape.set_deferred("disabled", not active)
	queue_redraw()


func dissolve(duration: float = 0.42) -> void:
	if not _sealed or _dissolving:
		return
	_dissolving = true
	_sealed = false
	if is_instance_valid(_shape):
		_shape.set_deferred("disabled", true)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, duration)
	tw.tween_property(self, "scale", Vector2(1.15, 1.15), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void:
		visible = false
		_dissolving = false
	)


func _draw() -> void:
	if not visible:
		return
	var half: Vector2 = barrier_size * 0.5
	var rect := Rect2(-half, barrier_size)
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 4.5)

	var fill_col := Color(barrier_color.r, barrier_color.g, barrier_color.b, 0.20 + 0.14 * pulse)
	var core_col := Color(barrier_color.r, barrier_color.g, barrier_color.b, 0.65 + 0.28 * pulse)
	var bright_col := Color(0.88, 0.97, 1.0, 0.72 + 0.25 * pulse)

	draw_rect(rect, fill_col, true)
	draw_rect(rect, core_col, false, 2.0)

	var horizontal: bool = barrier_size.x > barrier_size.y
	if horizontal:
		draw_line(Vector2(-half.x + 2.0, 0.0), Vector2(half.x - 2.0, 0.0), bright_col, 2.0)
		var steps: int = maxi(2, int(barrier_size.x / 14.0))
		for i in range(steps):
			var t: float = fposmod(_pulse_time * 0.75 + float(i) / float(steps), 1.0)
			var px: float = lerpf(-half.x + 4.0, half.x - 4.0, t)
			draw_circle(Vector2(px, sin(_pulse_time * 6.0 + float(i)) * 3.0), 2.0, bright_col)
	else:
		draw_line(Vector2(0.0, -half.y + 2.0), Vector2(0.0, half.y - 2.0), bright_col, 2.0)
		var steps: int = maxi(2, int(barrier_size.y / 14.0))
		for i in range(steps):
			var t: float = fposmod(_pulse_time * 0.75 + float(i) / float(steps), 1.0)
			var py: float = lerpf(-half.y + 4.0, half.y - 4.0, t)
			draw_circle(Vector2(sin(_pulse_time * 6.0 + float(i)) * 3.0, py), 2.0, bright_col)
