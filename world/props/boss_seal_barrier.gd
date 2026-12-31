extends StaticBody2D
class_name BossSealBarrier
## Animated crimson magic circle barrier that seals boss arena doorways during combat.

const TeleportCircleTexture = preload("res://assets/art/props/teleport_circle/teleport_circle.png")
const GlowWarmTexture = preload("res://assets/art/village/props/glow_warm.png")

const SEAL_RED := Color(1.0, 0.14, 0.12, 0.96)
const GLOW_RED := Color(1.0, 0.18, 0.14, 0.72)

var _col: CollisionShape2D = null
var _circle_sprite: Sprite2D = null
var _glow_sprite: Sprite2D = null
var _is_sealed: bool = false
var _pulse_time: float = 0.0
var _base_circle_scale: Vector2 = Vector2(0.78, 0.78)


func setup(dir: StringName, world_pos: Vector2) -> void:
	name = "Barrier_" + String(dir)
	position = world_pos
	visible = false
	z_index = 2

	_col = CollisionShape2D.new()
	_col.disabled = true
	var shape := RectangleShape2D.new()
	if dir == &"north" or dir == &"south":
		shape.size = Vector2(32, 16)
	else:
		shape.size = Vector2(16, 32)
	_col.shape = shape
	add_child(_col)

	_glow_sprite = Sprite2D.new()
	_glow_sprite.name = "GlowSprite"
	_glow_sprite.texture = GlowWarmTexture
	_glow_sprite.modulate = GLOW_RED
	_glow_sprite.scale = Vector2(0.85, 0.85)
	_glow_sprite.z_index = -1
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_sprite.material = mat
	add_child(_glow_sprite)

	_circle_sprite = Sprite2D.new()
	_circle_sprite.name = "CircleSprite"
	_circle_sprite.texture = TeleportCircleTexture
	_circle_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_circle_sprite.modulate = SEAL_RED
	_circle_sprite.scale = _base_circle_scale
	add_child(_circle_sprite)


func _process(delta: float) -> void:
	if not _is_sealed or not visible:
		return
	_pulse_time += delta * 4.2
	var wave: float = 0.5 + 0.5 * sin(_pulse_time)
	if is_instance_valid(_circle_sprite):
		_circle_sprite.rotation += delta * 2.4
		var b: float = 0.92 + 0.14 * wave
		_circle_sprite.modulate = Color(b, 0.14 * b, 0.12 * b, 0.96)
	if is_instance_valid(_glow_sprite):
		var gs: float = 0.82 + 0.18 * wave
		_glow_sprite.scale = Vector2(gs, gs)
		_glow_sprite.modulate = Color(1.0, 0.18, 0.14, 0.52 + 0.30 * wave)


func is_sealed() -> bool:
	return _is_sealed


func set_locked(locked: bool) -> void:
	_is_sealed = locked
	visible = locked
	modulate.a = 1.0
	if is_instance_valid(_col):
		_col.set_deferred("disabled", not locked)
	if is_instance_valid(_circle_sprite):
		_circle_sprite.scale = _base_circle_scale
		_circle_sprite.modulate = SEAL_RED


func play_unseal_animation() -> void:
	if not _is_sealed:
		set_locked(false)
		return
	if is_instance_valid(_col):
		_col.set_deferred("disabled", true)

	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", &"teleport_spawn")

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(_circle_sprite):
		tw.tween_property(_circle_sprite, "scale", _base_circle_scale * 0.25, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(_glow_sprite):
		tw.tween_property(_glow_sprite, "scale", Vector2(0.2, 0.2), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished

	if is_instance_valid(self):
		_is_sealed = false
		visible = false
		modulate.a = 1.0
		if is_instance_valid(_circle_sprite):
			_circle_sprite.scale = _base_circle_scale
		if is_instance_valid(_glow_sprite):
			_glow_sprite.scale = Vector2(0.85, 0.85)


func play_seal_animation() -> void:
	_is_sealed = true
	visible = true
	if is_instance_valid(_col):
		_col.set_deferred("disabled", false)

	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", &"teleport_spawn")

	if is_instance_valid(_circle_sprite):
		_circle_sprite.scale = Vector2(0.12, 0.12)
		var cs_id: int = _circle_sprite.get_instance_id()
		var tw := _circle_sprite.create_tween()
		tw.tween_property(_circle_sprite, "scale", _base_circle_scale * 1.24, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_circle_sprite, "scale", _base_circle_scale, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			var sp := instance_from_id(cs_id) as Sprite2D
			if is_instance_valid(sp):
				sp.scale = _base_circle_scale
		)

	var sparks := CPUParticles2D.new()
	sparks.amount = 14
	sparks.lifetime = 0.55
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 10.0
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 14.0
	sparks.initial_velocity_max = 36.0
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 2.5
	sparks.color = Color(1.0, 0.22, 0.18, 0.95)
	var s_id: int = sparks.get_instance_id()
	add_child(sparks)
	sparks.emitting = true
	var tree := get_tree()
	if tree != null:
		tree.create_timer(0.8).timeout.connect(func() -> void:
			var n := instance_from_id(s_id) as Node
			if is_instance_valid(n):
				n.queue_free()
		)
