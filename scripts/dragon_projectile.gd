extends Area2D

@export var speed: float = 160.0
@export var damage: int = 1
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Enemy:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage, direction)
		queue_free()
	elif body is StaticBody2D or body is TileMapLayer:
		queue_free()
