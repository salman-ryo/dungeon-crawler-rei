extends Area2D

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")

@export var speed: float = 245.0
@export var damage: int = 1
@export var lifetime: float = 2.6
@export var element: ElementType.Element = ElementType.Element.FIRE
@export var burn_chance: float = 0.35
@export var burn_potency: float = 4.0
@export var burn_duration: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0

static var _pixel_tex: ImageTexture = null


static func _get_pixel_texture() -> ImageTexture:
	if _pixel_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	var trail := CPUParticles2D.new()
	trail.texture = _get_pixel_texture()
	trail.amount = 12
	trail.lifetime = 0.3
	trail.direction = Vector2.LEFT
	trail.spread = 30.0
	trail.gravity = Vector2(0.0, -40.0)
	trail.initial_velocity_min = 15.0
	trail.initial_velocity_max = 35.0
	trail.color = ElementType.get_color(element)
	add_child(trail)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Enemy:
		return
	if body.has_method("take_damage_packet"):
		var packet := DamagePacket.create_elemental(element, damage, direction, 1.0, self)
		packet.is_ranged = true
		if burn_chance > 0.0:
			packet.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.BURN, burn_chance, burn_potency, burn_duration))
		body.take_damage_packet(packet)
		queue_free()
	elif body.has_method("take_damage"):
		body.take_damage(damage, direction)
		queue_free()
	elif body is StaticBody2D or (body is TileMapLayer and body.name != "WaterLayer"):
		_spawn_impact_sparks()
		queue_free()


func _spawn_impact_sparks() -> void:
	var parent_node := get_parent()
	if not is_instance_valid(parent_node):
		return
	var sparks := CPUParticles2D.new()
	sparks.texture = _get_pixel_texture()
	sparks.global_position = global_position
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 8
	sparks.lifetime = 0.25
	sparks.direction = -direction
	sparks.spread = 70.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 30.0
	sparks.initial_velocity_max = 70.0
	sparks.color = ElementType.get_color(element)
	parent_node.add_child(sparks)
	sparks.emitting = true
	var sid := sparks.get_instance_id()
	var tree := get_tree()
	if tree != null:
		tree.create_timer(0.35).timeout.connect(func() -> void:
			var node := instance_from_id(sid) as Node
			if is_instance_valid(node):
				node.queue_free()
		)
