extends Node2D
class_name ElementalAura
## Procedural ground aura ring + pixel particles for Elemental Variants, Elites, and Mini-Bosses.

const ElementType = preload("res://scripts/combat/element_type.gd")

var aura_color: Color = Color.WHITE
var tier_level: int = 1 # 1 = Variant, 2 = Elite, 3 = Mini-Boss
var base_radius: float = 12.0
var _elapsed: float = 0.0
var _particles: CPUParticles2D = null

static var _pixel_tex: ImageTexture = null


static func _get_pixel_texture() -> ImageTexture:
	if _pixel_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex


func setup(element: ElementType.Element, p_tier_level: int, p_scale: float = 1.0) -> void:
	aura_color = ElementType.get_color(element)
	tier_level = clampi(p_tier_level, 1, 3)
	base_radius = (11.0 + float(tier_level) * 2.5) * maxf(0.8, p_scale)
	z_index = -1

	if tier_level >= 2 and _particles == null:
		_particles = CPUParticles2D.new()
		_particles.name = "AuraParticles"
		_particles.texture = _get_pixel_texture()
		_particles.amount = 6 if tier_level == 2 else 12
		_particles.lifetime = 0.65
		_particles.preprocess = 0.2
		_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_particles.emission_sphere_radius = base_radius * 0.85
		_particles.direction = Vector2(0.0, -1.0)
		_particles.spread = 35.0
		_particles.gravity = Vector2(0.0, -18.0)
		_particles.initial_velocity_min = 8.0
		_particles.initial_velocity_max = 18.0
		_particles.color = Color(aura_color.r, aura_color.g, aura_color.b, 0.85)
		add_child(_particles)
	elif _particles != null:
		_particles.color = Color(aura_color.r, aura_color.g, aura_color.b, 0.85)

	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.85 + 0.15 * sin(_elapsed * 4.5)
	var r: float = base_radius * pulse
	var alpha: float = 0.35 if tier_level == 1 else (0.55 if tier_level == 2 else 0.78)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(aura_color.r, aura_color.g, aura_color.b, alpha), 1.5, false)
	if tier_level >= 3:
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.45), 1.0, false)
