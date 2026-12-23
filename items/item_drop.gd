extends Area2D
class_name ItemDrop
## World pickup for any ItemData resource with rarity-colored glow, vertical beam,
## optional quest/key beacon, and AudioManager drop/pickup chimes.

const PlayerScript = preload("res://entities/player/player.gd")
const ItemData = preload("res://items/item_data.gd")
const RarityConfig = preload("res://items/rarity_config.gd")
const MAX_DROP_ICON_PX: float = 14.0

@export var item: ItemData
@export var quantity: int = 1
@export var pickup_delay: float = 0.28
@export var magnet_radius: float = 28.0
@export var magnet_speed: float = 160.0

var _elapsed: float = 0.0
var _collected: bool = false
var _sprite: Sprite2D = null
var _beam_rect: ColorRect = null
var _glow_rect: ColorRect = null
var _bob_offset: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_build_rarity_visuals()
	_apply_item_visuals()

	_bob_offset = randf() * TAU
	_play_spawn_hop()
	_play_drop_chime()


func setup(new_item: ItemData, qty: int = 1) -> void:
	item = new_item
	quantity = maxi(1, qty)
	if is_inside_tree():
		_apply_item_visuals()


func _build_rarity_visuals() -> void:
	_glow_rect = ColorRect.new()
	_glow_rect.name = "RarityGlow"
	_glow_rect.size = Vector2(14, 6)
	_glow_rect.position = Vector2(-7, 2)
	_glow_rect.z_index = -1
	_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow_rect)

	_beam_rect = ColorRect.new()
	_beam_rect.name = "RarityBeam"
	_beam_rect.z_index = -1
	_beam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_beam_rect)


func _apply_item_visuals() -> void:
	if item == null:
		if _beam_rect != null:
			_beam_rect.visible = false
		if _glow_rect != null:
			_glow_rect.visible = false
		return

	var col: Color = item.get_display_color()
	if _sprite != null:
		var tex: Texture2D = item.get_display_icon()
		if tex != null:
			_sprite.texture = tex
		else:
			_sprite.texture = _create_fallback_icon(col)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _sprite.texture != null:
			var tex_size: Vector2 = _sprite.texture.get_size()
			var max_dim: float = maxf(tex_size.x, tex_size.y)
			if max_dim > 18.0:
				_sprite.scale = Vector2.ONE * (MAX_DROP_ICON_PX / max_dim)
			else:
				_sprite.scale = Vector2.ONE

	var is_protected: bool = item.is_protected_item()
	var beam_h: float = 34.0 if is_protected else RarityConfig.get_loot_beam_height(int(item.rarity))
	if _beam_rect != null:
		if beam_h > 0.0:
			_beam_rect.visible = true
			_beam_rect.size = Vector2(4.0 if beam_h >= 28.0 else 2.0, beam_h)
			_beam_rect.position = Vector2(-_beam_rect.size.x * 0.5, -beam_h + 2.0)
			_beam_rect.color = Color(col.r, col.g, col.b, 0.36)
		else:
			_beam_rect.visible = false

	if _glow_rect != null:
		_glow_rect.visible = (beam_h > 0.0 or int(item.rarity) >= int(ItemData.Rarity.UNCOMMON))
		_glow_rect.color = Color(col.r, col.g, col.b, 0.34)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta

	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 4.5 + _bob_offset)
	if _sprite != null:
		_sprite.position.y = sin(_elapsed * 4.0 + _bob_offset) * 1.5
	if _beam_rect != null and _beam_rect.visible:
		_beam_rect.modulate.a = 0.65 + pulse * 0.35
	if _glow_rect != null and _glow_rect.visible:
		_glow_rect.modulate.a = 0.55 + pulse * 0.45

	if _elapsed < pickup_delay:
		return

	var player := get_tree().get_first_node_in_group("player") as PlayerScript
	if is_instance_valid(player) and not player.is_dead():
		if item == null or not is_instance_valid(player.inventory) or not player.inventory.can_accept_item(item, 1):
			return
		var dist: float = global_position.distance_to(player.global_position)
		if dist <= magnet_radius:
			if dist > 0.001:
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
	if _collected or item == null:
		return
	if not is_instance_valid(player.inventory):
		return
	var leftover: int = player.inventory.add_item(item, maxi(1, quantity))
	if leftover >= quantity:
		return # Inventory full; leave drop on ground.

	_collected = true
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(RarityConfig.get_loot_drop_sfx(int(item.rarity)))

	_spawn_pickup_text(quantity - leftover)
	queue_free()


func _play_drop_chime() -> void:
	if item == null:
		return
	if not item.is_protected_item() and int(item.rarity) < int(ItemData.Rarity.RARE):
		return
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(RarityConfig.get_loot_drop_sfx(int(item.rarity)))


func _play_spawn_hop() -> void:
	var scatter := Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0))
	var target_pos: Vector2 = position + scatter
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		_sprite.position.y = -10.0
		tw.parallel().tween_property(_sprite, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _spawn_pickup_text(picked_qty: int) -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node) or item == null:
		return
	var lbl := Label.new()
	lbl.text = ("%s x%d" % [item.display_name, picked_qty]) if picked_qty > 1 else item.display_name
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", item.get_display_color())
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.1, 0.94))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.global_position = global_position + Vector2(-24.0, -16.0)
	lbl.z_index = 20
	parent_node.add_child(lbl)

	var lbl_id: int = lbl.get_instance_id()
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 16.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(lbl_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


static func _create_fallback_icon(col: Color) -> ImageTexture:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := col.darkened(0.65)
	for y in range(2, 8):
		for x in range(2, 8):
			if x == 2 or x == 7 or y == 2 or y == 7:
				img.set_pixel(x, y, outline)
			else:
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
