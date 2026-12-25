extends Sprite2D
## Animates a circular portal swirl inside a Sprite2D without moving the sprite itself.
## Every pixel inside [member swirl_radius] around [member swirl_center] copies its color
## from a point further around the same circle in the original texture as time advances.

## Center of the swirl circle in sprite pixel coordinates (for 48x48 dungeon_portal-export.png).
@export var swirl_center: Vector2 = Vector2(24.0, 22.5)
## Radius of the swirl circle in pixels. Pixels outside this circle remain untouched.
@export var swirl_radius: float = 7.5
## Angular speed in radians per second (positive = clockwise, negative = counter-clockwise).
@export var swirl_speed: float = 2.5
## Optional extra angular twist (in radians) from outer edge to center of the swirl.
@export var swirl_twist: float = 0.0
## Update cadence in frames per second (0.0 updates every frame).
@export var animation_fps: float = 15.0

var _source_image: Image
var _animated_image: Image
var _runtime_texture: ImageTexture
var _width: int = 0
var _height: int = 0
var _swirl_pixels: Array[Dictionary] = []
var _angle_offset: float = 0.0
var _step_accumulator: float = 0.0
var _base_swirl_speed: float = 2.5
var _base_swirl_twist: float = 0.0
var _base_animation_fps: float = 15.0
var _surge_tween: Tween = null


func _ready() -> void:
	_base_swirl_speed = swirl_speed
	_base_swirl_twist = swirl_twist
	_base_animation_fps = animation_fps
	if texture == null or swirl_radius <= 0.0:
		set_process(false)
		return

	var base_image: Image = texture.get_image()
	if base_image == null:
		set_process(false)
		return

	if base_image.is_compressed():
		base_image.decompress()
	if base_image.get_format() != Image.FORMAT_RGBA8:
		base_image.convert(Image.FORMAT_RGBA8)

	_source_image = base_image
	_animated_image = base_image.duplicate() as Image
	_width = _source_image.get_width()
	_height = _source_image.get_height()

	_build_swirl_pixels()
	if _swirl_pixels.is_empty():
		set_process(false)
		return

	_runtime_texture = ImageTexture.create_from_image(_animated_image)
	texture = _runtime_texture
	_apply_swirl()


func _process(delta: float) -> void:
	if animation_fps > 0.0:
		var step_interval: float = 1.0 / animation_fps
		_step_accumulator += delta
		if _step_accumulator < step_interval:
			return
		var steps: int = int(floor(_step_accumulator / step_interval))
		_step_accumulator -= steps * step_interval
		_advance_swirl(steps * step_interval)
	else:
		_advance_swirl(delta)


func _build_swirl_pixels() -> void:
	_swirl_pixels.clear()
	for y in range(_height):
		for x in range(_width):
			var pixel_center := Vector2(x + 0.5, y + 0.5)
			var rel_pos: Vector2 = pixel_center - swirl_center
			var dist: float = rel_pos.length()
			if dist <= swirl_radius:
				_swirl_pixels.append({
					"pos": Vector2i(x, y),
					"dist": dist,
					"angle": rel_pos.angle(),
				})


func _advance_swirl(step_delta: float) -> void:
	_angle_offset = wrapf(_angle_offset + swirl_speed * step_delta, 0.0, TAU)
	_apply_swirl()


func _apply_swirl() -> void:
	for pixel in _swirl_pixels:
		var dist: float = pixel["dist"]
		var twist: float = swirl_twist * (1.0 - dist / swirl_radius)
		var source_angle: float = pixel["angle"] - _angle_offset - twist
		var source_pos: Vector2 = swirl_center + Vector2(cos(source_angle), sin(source_angle)) * dist
		var src_x: int = clampi(int(floor(source_pos.x)), 0, _width - 1)
		var src_y: int = clampi(int(floor(source_pos.y)), 0, _height - 1)
		_animated_image.set_pixelv(pixel["pos"], _source_image.get_pixel(src_x, src_y))

	_runtime_texture.update(_animated_image)


func set_warp_surge(active: bool) -> void:
	if _surge_tween != null and _surge_tween.is_valid():
		_surge_tween.kill()
	if active:
		animation_fps = 60.0
		_surge_tween = create_tween()
		_surge_tween.set_parallel(true)
		_surge_tween.tween_property(self, "swirl_speed", maxf(16.0, _base_swirl_speed * 6.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_surge_tween.tween_property(self, "swirl_twist", 2.4, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		var self_id: int = get_instance_id()
		_surge_tween = create_tween()
		_surge_tween.set_parallel(true)
		_surge_tween.tween_property(self, "swirl_speed", _base_swirl_speed, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_surge_tween.tween_property(self, "swirl_twist", _base_swirl_twist, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_surge_tween.chain().tween_callback(func() -> void:
			var inst := instance_from_id(self_id)
			if is_instance_valid(inst):
				inst.set("animation_fps", _base_animation_fps)
		)
