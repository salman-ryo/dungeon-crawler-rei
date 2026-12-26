extends Node2D
class_name ItemDrop
## World pickup for any ItemData resource with rarity-colored glow, vertical beam,
## optional quest/key beacon, and manual [Interact] pickup via InteractPromptComponent.

const ItemDataScript = preload("res://items/item_data.gd")
const RarityConfigScript = preload("res://items/rarity_config.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")
const MAX_DROP_ICON_PX: float = 14.0

@export var item: ItemDataScript
@export var quantity: int = 1
@export var pickup_delay: float = 0.28

var _elapsed: float = 0.0
var _collected: bool = false
var _sprite: Sprite2D = null
var _beam_rect: ColorRect = null
var _glow_rect: ColorRect = null
var _interact_prompt: InteractPromptComponentScript = null
var _bob_offset: float = 0.0


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_interact_prompt = get_node_or_null("InteractPromptComponent") as InteractPromptComponentScript
	if is_instance_valid(_interact_prompt):
		_interact_prompt.interacted.connect(_on_interacted)
		_interact_prompt.enabled = false

	_build_rarity_visuals()
	_apply_item_visuals()

	_bob_offset = randf() * TAU
	_play_spawn_hop()
	_play_drop_chime()


func setup(new_item: ItemDataScript, qty: int = 1) -> void:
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
		if is_instance_valid(_interact_prompt):
			_interact_prompt.enabled = false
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
	var beam_h: float = 34.0 if is_protected else RarityConfigScript.get_loot_beam_height(int(item.rarity))
	if _beam_rect != null:
		if beam_h > 0.0:
			_beam_rect.visible = true
			_beam_rect.size = Vector2(4.0 if beam_h >= 28.0 else 2.0, beam_h)
			_beam_rect.position = Vector2(-_beam_rect.size.x * 0.5, -beam_h + 2.0)
			_beam_rect.color = Color(col.r, col.g, col.b, 0.36)
		else:
			_beam_rect.visible = false

	if _glow_rect != null:
		_glow_rect.visible = (beam_h > 0.0 or int(item.rarity) >= int(ItemDataScript.Rarity.UNCOMMON))
		_glow_rect.color = Color(col.r, col.g, col.b, 0.34)

	_refresh_prompt()


func _refresh_prompt() -> void:
	if not is_instance_valid(_interact_prompt) or item == null:
		return
	var col: Color = item.get_display_color()
	_interact_prompt.color_variant = InteractPromptComponentScript.ColorVariant.CUSTOM
	_interact_prompt.custom_bg_color = Color(0.05, 0.07, 0.12, 0.94)
	_interact_prompt.custom_border_color = col
	_interact_prompt.custom_text_color = col.lerp(Color.WHITE, 0.25)
	_interact_prompt.prompt_verb = ("%s x%d" % [item.display_name, quantity]) if quantity > 1 else item.display_name


func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	if _elapsed >= pickup_delay and is_instance_valid(_interact_prompt) and not _interact_prompt.enabled:
		_interact_prompt.enabled = (item != null)

	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 4.5 + _bob_offset)
	if _sprite != null:
		_sprite.position.y = sin(_elapsed * 4.0 + _bob_offset) * 1.5
	if _beam_rect != null and _beam_rect.visible:
		_beam_rect.modulate.a = 0.65 + pulse * 0.35
	if _glow_rect != null and _glow_rect.visible:
		_glow_rect.modulate.a = 0.55 + pulse * 0.45


func _on_interacted() -> void:
	if _collected or _elapsed < pickup_delay or item == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var player: Node = tree.get_first_node_in_group("player")
	if not is_instance_valid(player):
		return
	if player.has_method("is_dead") and bool(player.call("is_dead")):
		return
	_collect(player)


func _collect(player: Node) -> void:
	if _collected or item == null:
		return
	var inv: Variant = player.get("inventory")
	if not is_instance_valid(inv) or not inv.has_method("add_item"):
		return

	var prev_qty: int = maxi(1, quantity)
	var leftover: int = int(inv.call("add_item", item, prev_qty))
	if leftover >= prev_qty:
		var am_err := get_node_or_null("/root/AudioManager")
		if is_instance_valid(am_err) and am_err.has_method("play_sfx"):
			am_err.play_sfx(&"altar_error")
		var msg: String = "Too Heavy!" if _would_exceed_weight(inv) else "Bag Full!"
		_spawn_floating_text(msg, Color(1.0, 0.45, 0.40))
		return

	var taken_qty: int = prev_qty - leftover
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(RarityConfigScript.get_loot_drop_sfx(int(item.rarity)))

	var label_txt: String = ("%s x%d" % [item.display_name, taken_qty]) if taken_qty > 1 else item.display_name
	_spawn_floating_text(label_txt, item.get_display_color())

	if leftover > 0:
		quantity = leftover
		_refresh_prompt()
		return

	_collected = true
	if is_instance_valid(_interact_prompt):
		_interact_prompt.enabled = false
	queue_free()


func _would_exceed_weight(inv: Variant) -> bool:
	if not is_instance_valid(inv) or item == null or item.is_protected_item():
		return false
	if not inv.has_method("get_total_weight") or not inv.has_method("get_max_weight"):
		return false
	return float(inv.call("get_total_weight")) + item.weight > float(inv.call("get_max_weight"))


func _play_drop_chime() -> void:
	if item == null:
		return
	if not item.is_protected_item() and int(item.rarity) < int(ItemDataScript.Rarity.RARE):
		return
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(RarityConfigScript.get_loot_drop_sfx(int(item.rarity)))


func _play_spawn_hop() -> void:
	var scatter := Vector2(randf_range(-16.0, 16.0), randf_range(-10.0, 12.0))
	var target_pos: Vector2 = _resolve_safe_landing_pos(position, position + scatter)
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		_sprite.position.y = -10.0
		tw.parallel().tween_property(_sprite, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _resolve_safe_landing_pos(origin_pos: Vector2, candidate_pos: Vector2) -> Vector2:
	var space := get_world_2d().direct_space_state if get_world_2d() != null else null
	if space == null:
		return candidate_pos
	for t in [1.0, 0.65, 0.35]:
		var probe: Vector2 = origin_pos.lerp(candidate_pos, t)
		var q := PhysicsPointQueryParameters2D.new()
		q.position = probe
		q.collision_mask = 1
		q.collide_with_bodies = true
		q.collide_with_areas = false
		if space.intersect_point(q, 1).is_empty():
			return probe
	return origin_pos


func _spawn_floating_text(msg: String, color: Color) -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var lbl := Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", color)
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
