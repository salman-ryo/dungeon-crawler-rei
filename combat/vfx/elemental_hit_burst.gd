extends Node2D
class_name ElementalHitBurst
## Reusable elemental impact particle burst + mini shockwave ring for all 6 elements.

const ElementType = preload("res://combat/element_type.gd")

static var _pixel_tex: ImageTexture = null

var _ring_color: Color = Color.WHITE
var _ring_radius: float = 10.0
var _elapsed: float = 0.0
var _duration: float = 0.22


static func _get_pixel_texture() -> ImageTexture:
	if _pixel_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex


static func spawn(parent: Node, world_pos: Vector2, element: ElementType.Element, was_crit: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	var burst := new()
	burst.global_position = world_pos + Vector2(0.0, -8.0)
	burst.z_index = 12
	burst._ring_color = ElementType.get_color(element)
	burst._ring_radius = 14.0 if was_crit else 9.0

	var particles := CPUParticles2D.new()
	particles.texture = _get_pixel_texture()
	particles.one_shot = true
	particles.explosiveness = 1.0
	var base_amount: int = 14 if was_crit else 8
	var density_mult: float = 1.0
	var tree := parent.get_tree()
	var sm := tree.root.get_node_or_null("SettingsManager") if (tree != null and tree.root != null) else null
	if sm != null:
		var density: String = String(sm.call("get_value", "performance", "vfx_density", "high"))
		if density == "low":
			density_mult = 0.4
		elif density == "medium":
			density_mult = 0.7
	particles.amount = maxi(2, roundi(float(base_amount) * density_mult))
	particles.lifetime = 0.32
	particles.spread = 180.0
	particles.initial_velocity_min = 35.0
	particles.initial_velocity_max = 75.0 if was_crit else 55.0
	particles.color = burst._ring_color

	match element:
		ElementType.Element.FIRE:
			particles.gravity = Vector2(0.0, -90.0)
		ElementType.Element.POISON:
			particles.gravity = Vector2(0.0, 110.0)
		ElementType.Element.ICE:
			particles.gravity = Vector2(0.0, 30.0)
			particles.initial_velocity_max = 85.0
		ElementType.Element.LIGHTNING:
			particles.gravity = Vector2.ZERO
			particles.initial_velocity_min = 60.0
			particles.initial_velocity_max = 110.0
			particles.lifetime = 0.20
		_:
			particles.gravity = Vector2(0.0, 20.0)

	burst.add_child(particles)
	parent.add_child(burst)
	particles.emitting = true

	var burst_id: int = burst.get_instance_id()
	var timer := parent.get_tree().create_timer(0.45)
	timer.timeout.connect(func() -> void:
		var node := instance_from_id(burst_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	if _elapsed >= _duration:
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var r: float = lerpf(2.0, _ring_radius, t)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color(_ring_color.r, _ring_color.g, _ring_color.b, 0.75 * (1.0 - t)), 1.5, false)
