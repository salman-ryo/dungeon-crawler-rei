extends Node2D
class_name WeaponElementVfx
## Procedural + particle elemental VFX attached directly to the player's weapon sprite.
## Scales dramatically across gem tiers:
##   0 = Off
##   1 = Small (subtle rim glow & sparse sparks)
##   2 = Medium (pulsing blade aura & steady elemental trail)
##   3 = Large (over-the-top layered glow, dynamic arcs/flames/shards/orbs & flare rings)

const ElementType = preload("res://combat/element_type.gd")
const GemRegistry = preload("res://items/gem_registry.gd")

var _element: ElementType.Element = ElementType.Element.PHYSICAL
var _tier: int = 0
var _config: Dictionary = {}
var _time: float = 0.0
var _flare_timer: float = 0.0
var _arc_seed: int = 0
var _arc_timer: float = 0.0

var _particles: CPUParticles2D = null
var _secondary_particles: CPUParticles2D = null
var _additive_mat: CanvasItemMaterial = null
var _target_sprite: Sprite2D = null


func _ready() -> void:
	z_index = 1
	_additive_mat = CanvasItemMaterial.new()
	_additive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = _additive_mat
	_ensure_particles()
	_rebuild_visuals()


func bind_weapon_sprite(sprite: Sprite2D) -> void:
	_target_sprite = sprite
	_rebuild_visuals()


func configure(element: ElementType.Element, tier: int) -> void:
	var clamped_tier: int = clampi(tier, 0, 3)
	if element == ElementType.Element.PHYSICAL:
		clamped_tier = 0
	if _element == element and _tier == clamped_tier:
		return
	_element = element
	_tier = clamped_tier
	_config = GemRegistry.get_element_vfx_config(_element) if _tier > 0 else {}
	_rebuild_visuals()
	queue_redraw()


func get_slash_tint() -> Color:
	if _tier <= 0:
		return Color.WHITE
	var mid: Color = _config.get("mid", Color.WHITE) as Color
	match _tier:
		1:
			return Color.WHITE.lerp(mid, 0.35)
		2:
			return Color.WHITE.lerp(mid, 0.65)
		3:
			return mid.lerp(_config.get("core", Color.WHITE) as Color, 0.35)
	return Color.WHITE


func _process(delta: float) -> void:
	if _tier <= 0:
		return
	_time += delta
	if _tier >= 3:
		_arc_timer -= delta
		if _arc_timer <= 0.0:
			_arc_timer = 0.07
			_arc_seed = (_arc_seed + 1) % 997
		_flare_timer -= delta
		if _flare_timer <= 0.0:
			_flare_timer = 1.15
	elif _tier == 2:
		_arc_timer -= delta
		if _arc_timer <= 0.0:
			_arc_timer = 0.14
			_arc_seed = (_arc_seed + 1) % 997

	if is_instance_valid(_target_sprite) and _target_sprite.visible:
		var mid: Color = _config.get("mid", Color.WHITE) as Color
		var pulse: float = 0.5 + 0.5 * sin(_time * (3.5 + float(_tier) * 2.5))
		var blend: float = 0.12 if _tier == 1 else (0.28 if _tier == 2 else 0.48)
		_target_sprite.self_modulate = Color.WHITE.lerp(mid, blend * (0.7 + 0.3 * pulse))
	elif is_instance_valid(_target_sprite):
		_target_sprite.self_modulate = Color.WHITE

	queue_redraw()


func _ensure_particles() -> void:
	if _particles == null:
		_particles = CPUParticles2D.new()
		_particles.name = "ElementParticles"
		_particles.material = _additive_mat
		_particles.local_coords = false
		_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_particles.emission_rect_extents = Vector2(3.0, 9.0)
		_particles.position = Vector2(0.0, -4.0)
		_particles.emitting = false
		add_child(_particles)

	if _secondary_particles == null:
		_secondary_particles = CPUParticles2D.new()
		_secondary_particles.name = "ElementBurstParticles"
		_secondary_particles.material = _additive_mat
		_secondary_particles.local_coords = false
		_secondary_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_secondary_particles.emission_sphere_radius = 6.0
		_secondary_particles.position = Vector2(0.0, -6.0)
		_secondary_particles.emitting = false
		add_child(_secondary_particles)


func _rebuild_visuals() -> void:
	_ensure_particles()
	if _tier <= 0:
		visible = false
		_particles.emitting = false
		_secondary_particles.emitting = false
		if is_instance_valid(_target_sprite):
			_target_sprite.self_modulate = Color.WHITE
		return

	visible = true
	var core: Color = _config.get("core", Color.WHITE) as Color
	var mid: Color = _config.get("mid", Color.WHITE) as Color
	var outer: Color = _config.get("outer", Color.WHITE) as Color
	var grav: Vector2 = _config.get("gravity", Vector2(0.0, -16.0)) as Vector2

	var grad := Gradient.new()
	grad.set_color(0, core)
	grad.add_point(0.45, mid)
	grad.set_color(grad.get_point_count() - 1, Color(outer.r, outer.g, outer.b, 0.0))

	_particles.color_ramp = grad
	_particles.gravity = grav
	_particles.spread = 180.0
	_particles.direction = Vector2(0, -1)

	match _tier:
		1:
			_particles.amount = 8
			_particles.lifetime = 0.42
			_particles.initial_velocity_min = 6.0
			_particles.initial_velocity_max = 14.0
			_particles.scale_amount_min = 1.0
			_particles.scale_amount_max = 1.8
			_particles.emission_rect_extents = Vector2(2.5, 6.0)
			_secondary_particles.emitting = false
		2:
			_particles.amount = 18
			_particles.lifetime = 0.55
			_particles.initial_velocity_min = 10.0
			_particles.initial_velocity_max = 26.0
			_particles.scale_amount_min = 1.4
			_particles.scale_amount_max = 2.6
			_particles.emission_rect_extents = Vector2(3.5, 8.5)
			_secondary_particles.emitting = false
		3:
			_particles.amount = 34
			_particles.lifetime = 0.65
			_particles.initial_velocity_min = 18.0
			_particles.initial_velocity_max = 42.0
			_particles.scale_amount_min = 1.8
			_particles.scale_amount_max = 3.6
			_particles.emission_rect_extents = Vector2(5.0, 11.0)

			_secondary_particles.color_ramp = grad
			_secondary_particles.gravity = grav * 0.4
			_secondary_particles.spread = 180.0
			_secondary_particles.amount = 16
			_secondary_particles.lifetime = 0.45
			_secondary_particles.initial_velocity_min = 24.0
			_secondary_particles.initial_velocity_max = 52.0
			_secondary_particles.scale_amount_min = 1.5
			_secondary_particles.scale_amount_max = 3.2
			_secondary_particles.emitting = true

	_particles.emitting = true


func _draw() -> void:
	if _tier <= 0:
		return
	var core: Color = _config.get("core", Color.WHITE) as Color
	var mid: Color = _config.get("mid", Color.WHITE) as Color
	var outer: Color = _config.get("outer", Color.WHITE) as Color
	var style: StringName = _config.get("style", &"generic") as StringName

	var pulse: float = 0.5 + 0.5 * sin(_time * (4.0 + float(_tier) * 3.0))
	var blade_center := Vector2(0.0, -5.0)

	# Layered additive glow halo
	var halo_radius: float = (5.0 if _tier == 1 else (8.5 if _tier == 2 else 13.5)) + pulse * (1.2 if _tier == 1 else (2.5 if _tier == 2 else 4.2))
	var halo_alpha: float = (0.16 if _tier == 1 else (0.30 if _tier == 2 else 0.48)) + pulse * 0.12
	draw_circle(blade_center, halo_radius, Color(outer.r, outer.g, outer.b, halo_alpha * 0.55))
	draw_circle(blade_center, halo_radius * 0.62, Color(mid.r, mid.g, mid.b, halo_alpha * 0.72))
	if _tier >= 2:
		draw_circle(blade_center, halo_radius * 0.30, Color(core.r, core.g, core.b, halo_alpha * 0.85))

	# Element-specific dynamic silhouette for Medium & Large
	if _tier >= 2:
		match style:
			&"flame":
				_draw_flames(blade_center, core, mid, outer)
			&"frost":
				_draw_frost_shards(blade_center, core, mid)
			&"lightning":
				_draw_lightning_arcs(blade_center, core, mid, outer)
			&"poison":
				_draw_poison_orbs(blade_center, core, mid, outer)
			_:
				_draw_frost_shards(blade_center, core, mid)

	# Large tier extra flare ring & orbiting sparks ("crazy look")
	if _tier >= 3:
		var ring_phase: float = fmod(_time * 1.4, 1.0)
		var ring_r: float = 4.0 + ring_phase * 16.0
		var ring_a: float = (1.0 - ring_phase) * 0.55
		draw_arc(blade_center, ring_r, 0.0, TAU, 20, Color(core.r, core.g, core.b, ring_a), 1.4)

		for i in range(4):
			var angle: float = _time * 4.8 + float(i) * (TAU / 4.0)
			var orbit_pos := blade_center + Vector2(cos(angle) * 10.5, sin(angle) * 12.5)
			draw_circle(orbit_pos, 2.2, Color(mid.r, mid.g, mid.b, 0.75))
			draw_circle(orbit_pos, 1.1, Color(core.r, core.g, core.b, 0.95))


func _draw_flames(center: Vector2, core: Color, _mid: Color, outer: Color) -> void:
	var count: int = 3 if _tier == 2 else 6
	for i in range(count):
		var phase: float = _time * 9.0 + float(i) * 1.9
		var x_off: float = sin(phase) * (2.5 if _tier == 2 else 5.0)
		var base_y: float = center.y + 6.0 - float(i) * (10.0 / maxf(1.0, float(count)))
		var tip_h: float = (4.5 if _tier == 2 else 8.5) + sin(phase * 1.7) * 2.5
		var pts := PackedVector2Array([
			Vector2(x_off - 2.6, base_y),
			Vector2(x_off + 2.6, base_y),
			Vector2(x_off + cos(phase) * 1.6, base_y - tip_h),
		])
		draw_colored_polygon(pts, Color(outer.r, outer.g, outer.b, 0.68))
		if _tier >= 3:
			var inner_pts := PackedVector2Array([
				Vector2(x_off - 1.3, base_y - 0.5),
				Vector2(x_off + 1.3, base_y - 0.5),
				Vector2(x_off, base_y - tip_h * 0.62),
			])
			draw_colored_polygon(inner_pts, Color(core.r, core.g, core.b, 0.85))


func _draw_frost_shards(center: Vector2, core: Color, mid: Color) -> void:
	var count: int = 3 if _tier == 2 else 6
	for i in range(count):
		var a: float = _time * 2.4 + float(i) * (TAU / float(count))
		var dist: float = 6.5 if _tier == 2 else 11.0
		var p := center + Vector2(cos(a) * dist, sin(a) * (dist * 1.15))
		var s: float = 2.0 if _tier == 2 else 3.2
		var shard := PackedVector2Array([
			p + Vector2(0, -s),
			p + Vector2(s * 0.6, 0),
			p + Vector2(0, s),
			p + Vector2(-s * 0.6, 0),
		])
		draw_colored_polygon(shard, Color(mid.r, mid.g, mid.b, 0.72))
		draw_circle(p, s * 0.35, Color(core.r, core.g, core.b, 0.92))


func _draw_lightning_arcs(center: Vector2, core: Color, mid: Color, outer: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _arc_seed + 1337
	var bolts: int = 1 if _tier == 2 else 3
	for b in range(bolts):
		var pts := PackedVector2Array()
		var segs: int = 5 if _tier == 2 else 7
		var spread_x: float = 4.5 if _tier == 2 else 9.0
		for i in range(segs):
			var frac: float = float(i) / float(segs - 1)
			var y: float = center.y + 8.0 - frac * (16.0 if _tier == 2 else 22.0)
			var x: float = center.x + (rng.randf_range(-spread_x, spread_x) if (i > 0 and i < segs - 1) else rng.randf_range(-1.5, 1.5))
			pts.append(Vector2(x, y))
		draw_polyline(pts, Color(outer.r, outer.g, outer.b, 0.55), 3.0 if _tier >= 3 else 2.0)
		draw_polyline(pts, Color(mid.r, mid.g, mid.b, 0.90), 1.6 if _tier >= 3 else 1.2)
		draw_polyline(pts, Color(core.r, core.g, core.b, 0.95), 0.9)


func _draw_poison_orbs(center: Vector2, core: Color, mid: Color, outer: Color) -> void:
	var count: int = 3 if _tier == 2 else 6
	for i in range(count):
		var phase: float = _time * 3.0 + float(i) * 1.4
		var ox: float = sin(phase) * (5.5 if _tier == 2 else 9.5)
		var oy: float = center.y + 6.0 - fmod(_time * 12.0 + float(i) * 5.0, 18.0)
		var r: float = (1.6 if _tier == 2 else 2.6) + 0.5 * sin(phase * 2.0)
		draw_circle(Vector2(ox, oy), r + 1.0, Color(outer.r, outer.g, outer.b, 0.45))
		draw_circle(Vector2(ox, oy), r, Color(mid.r, mid.g, mid.b, 0.80))
		draw_circle(Vector2(ox - 0.5, oy - 0.5), r * 0.45, Color(core.r, core.g, core.b, 0.90))
