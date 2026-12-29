extends Area2D
class_name GoldDrop
## Collectible gold coin dropped by defeated monsters.

const PlayerScript = preload("res://entities/player/player.gd")
const COIN_SHEET_PATH := "res://assets/art/items/coin_16x16.png"
const COIN_SHEET_FRAMES: int = 15
const STATIC_COIN_FRAMES: Array[int] = [0, 1, 2, 3]

@export var gold_amount: int = 1
@export var pickup_delay: float = 0.25
@export var magnet_radius: float = 36.0
@export var magnet_speed: float = 175.0

var _elapsed: float = 0.0
var _collected: bool = false
var _sprite: Sprite2D = null
var _bob_offset: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		if _sprite.texture == null:
			var coin_tex := load(COIN_SHEET_PATH) as Texture2D
			if coin_tex != null:
				_sprite.texture = coin_tex
				_sprite.hframes = COIN_SHEET_FRAMES
			else:
				_sprite.texture = _create_fallback_coin_texture()
				_sprite.hframes = 1
		_setup_coin_visuals()

	_bob_offset = randf() * TAU
	_play_spawn_hop()


func _setup_coin_visuals() -> void:
	if _sprite == null or _sprite.hframes <= 1:
		return
	var primary_frame: int = STATIC_COIN_FRAMES[randi_range(0, mini(2, STATIC_COIN_FRAMES.size() - 1))]
	_sprite.frame = primary_frame

	# Show a small pile of different coin angles for larger gold drops.
	if gold_amount >= 4:
		var pile_offsets: Array[Vector2] = [Vector2(-4.0, 2.0), Vector2(4.0, 1.0)]
		var extra_count: int = 2 if gold_amount >= 8 else 1
		for i in range(extra_count):
			var extra := Sprite2D.new()
			extra.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			extra.texture = _sprite.texture
			extra.hframes = _sprite.hframes
			extra.frame = STATIC_COIN_FRAMES[(primary_frame + i + 1) % STATIC_COIN_FRAMES.size()]
			extra.position = pile_offsets[i]
			extra.z_index = -1
			_sprite.add_child(extra)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta

	if _sprite != null:
		_sprite.position.y = sin(_elapsed * 5.0 + _bob_offset) * 1.5

	if _elapsed < pickup_delay:
		return

	var player := get_tree().get_first_node_in_group("player") as PlayerScript
	if is_instance_valid(player) and not player.is_dead():
		var dist: float = global_position.distance_to(player.global_position)
		if dist <= magnet_radius:
			var dir: Vector2 = (player.global_position - global_position).normalized()
			global_position += dir * magnet_speed * delta
			if dist <= 10.0:
				_collect(player)


func _on_body_entered(body: Node2D) -> void:
	if _collected or _elapsed < pickup_delay:
		return
	if body is PlayerScript:
		var player := body as PlayerScript
		if not player.is_dead():
			_collect(player)


func _collect(player: PlayerScript) -> void:
	if _collected:
		return
	_collected = true
	if is_instance_valid(player.progression):
		player.progression.add_gold(maxi(1, gold_amount))

	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(&"gold_pickup")

	_spawn_pickup_text()
	queue_free()


func _play_spawn_hop() -> void:
	var scatter := Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
	var target_pos: Vector2 = position + scatter
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		_sprite.position.y = -8.0
		tw.parallel().tween_property(_sprite, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _spawn_pickup_text() -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var lbl := Label.new()
	lbl.text = "+%d G" % maxi(1, gold_amount)
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.global_position = global_position + Vector2(-10.0, -14.0)
	lbl.z_index = 20
	parent_node.add_child(lbl)

	var lbl_id: int = lbl.get_instance_id()
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(lbl_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


static func _create_fallback_coin_texture() -> ImageTexture:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.29, 0.18, 0.04, 1.0)
	var gold := Color(0.92, 0.70, 0.13, 1.0)
	var hi := Color(1.0, 0.92, 0.45, 1.0)
	for y in range(1, 9):
		for x in range(2, 8):
			if y == 1 or y == 8 or x == 2 or x == 7:
				img.set_pixel(x, y, outline)
			elif x == 3 and y <= 4:
				img.set_pixel(x, y, hi)
			else:
				img.set_pixel(x, y, gold)
	return ImageTexture.create_from_image(img)
