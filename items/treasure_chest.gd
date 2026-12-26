extends Node2D
class_name TreasureChest
## Physical rarity-tiered treasure chest dropped on monster defeat.
## Step 1: Drops closed on the ground; player interacts to open and reveal the item inside.
## Step 2: Player interacts again to take the revealed item; emptied chest slowly fades away.

const ItemDataScript = preload("res://items/item_data.gd")
const RarityConfigScript = preload("res://items/rarity_config.gd")
const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")

const MAX_CHEST_ITEM_PX: float = 13.0
const CHEST_SPRITE_BASE_POS := Vector2(0.0, -9.0)
const ITEM_REVEAL_BASE_POS := Vector2(0.0, -11.0)

enum State {
	CLOSED,
	OPEN,
	FADING,
}

@export var chest_rarity: int = 0
@export var item: ItemDataScript = null
@export var quantity: int = 1
@export var interact_delay: float = 0.25

@onready var chest_sprite: Sprite2D = $ChestSprite
@onready var rarity_glow: ColorRect = $RarityGlow
@onready var rarity_beam: ColorRect = $RarityBeam
@onready var item_reveal: Node2D = $ItemReveal
@onready var item_glow: ColorRect = $ItemReveal/ItemGlow
@onready var item_sprite: Sprite2D = $ItemReveal/ItemSprite
@onready var qty_label: Label = $ItemReveal/QtyLabel
@onready var body_collision: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var interact_prompt: InteractPromptComponentScript = $InteractPromptComponent

var _state: State = State.CLOSED
var _elapsed: float = 0.0
var _bob_offset: float = 0.0
var _custom_scatter_offset: Vector2 = Vector2.ZERO
var _has_custom_scatter: bool = false
var _closed_tex: Texture2D = null
var _open_tex: Texture2D = null


func _ready() -> void:
	_bob_offset = randf() * TAU
	if is_instance_valid(interact_prompt):
		interact_prompt.interacted.connect(_on_interacted)
		interact_prompt.enabled = false

	_apply_chest_visuals()
	_play_spawn_hop()
	_play_drop_sfx()


## Configures the chest tier, contained item, quantity, and optional scatter offset before add_child().
func setup(p_chest_rarity: int, p_item: ItemDataScript, p_qty: int = 1, p_scatter_offset: Vector2 = Vector2.INF) -> void:
	chest_rarity = clampi(p_chest_rarity, int(ItemDataScript.Rarity.COMMON), int(ItemDataScript.Rarity.LEGENDARY))
	item = p_item
	quantity = maxi(1, p_qty)
	if p_scatter_offset != Vector2.INF:
		_custom_scatter_offset = p_scatter_offset
		_has_custom_scatter = true
	if is_inside_tree():
		_apply_chest_visuals()


func is_chest_open() -> bool:
	return _state == State.OPEN


func get_chest_state() -> State:
	return _state


func _process(delta: float) -> void:
	if _state == State.FADING:
		return

	_elapsed += delta
	if _state == State.CLOSED and _elapsed >= interact_delay and is_instance_valid(interact_prompt) and not interact_prompt.enabled:
		interact_prompt.enabled = true

	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 4.2 + _bob_offset)
	if _state == State.CLOSED:
		if is_instance_valid(rarity_beam) and rarity_beam.visible:
			rarity_beam.modulate.a = 0.60 + pulse * 0.40
		if is_instance_valid(rarity_glow) and rarity_glow.visible:
			rarity_glow.modulate.a = 0.50 + pulse * 0.45
	elif _state == State.OPEN:
		if is_instance_valid(item_reveal) and item_reveal.visible:
			item_reveal.position.y = ITEM_REVEAL_BASE_POS.y + sin(_elapsed * 3.8 + _bob_offset) * 1.0
		if is_instance_valid(item_glow) and item_glow.visible:
			item_glow.modulate.a = 0.55 + pulse * 0.40


func _apply_chest_visuals() -> void:
	var closed_path: String = RarityConfigScript.get_chest_closed_texture_path(chest_rarity)
	var open_path: String = RarityConfigScript.get_chest_open_texture_path(chest_rarity)
	_closed_tex = _load_texture_safe(closed_path)
	_open_tex = _load_texture_safe(open_path)

	if is_instance_valid(chest_sprite):
		chest_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chest_sprite.position = CHEST_SPRITE_BASE_POS
		chest_sprite.texture = _open_tex if _state == State.OPEN and _open_tex != null else _closed_tex

	var tier_col: Color = RarityConfigScript.get_rarity_color(chest_rarity)
	var beam_h: float = RarityConfigScript.get_chest_beam_height(chest_rarity)
	if is_instance_valid(rarity_beam):
		if _state == State.CLOSED and beam_h > 0.0:
			rarity_beam.visible = true
			rarity_beam.size = Vector2(4.0 if beam_h >= 30.0 else 2.0, beam_h)
			rarity_beam.position = Vector2(-rarity_beam.size.x * 0.5, -beam_h - 4.0)
			rarity_beam.color = Color(tier_col.r, tier_col.g, tier_col.b, 0.34)
		else:
			rarity_beam.visible = false

	if is_instance_valid(rarity_glow):
		rarity_glow.visible = (_state == State.CLOSED) and (beam_h > 0.0)
		rarity_glow.color = Color(tier_col.r, tier_col.g, tier_col.b, 0.32)

	if _state == State.OPEN:
		_refresh_revealed_item_visuals()
	elif is_instance_valid(item_reveal):
		item_reveal.visible = false

	_refresh_prompt()


func _refresh_revealed_item_visuals() -> void:
	if not is_instance_valid(item_reveal):
		return
	if item == null or _state != State.OPEN:
		item_reveal.visible = false
		return

	item_reveal.visible = true
	var item_col: Color = item.get_display_color()
	if is_instance_valid(item_sprite):
		var tex: Texture2D = item.get_display_icon()
		item_sprite.texture = tex if tex != null else _create_fallback_item_icon(item_col)
		item_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if item_sprite.texture != null:
			var sz: Vector2 = item_sprite.texture.get_size()
			var max_dim: float = maxf(sz.x, sz.y)
			if max_dim > MAX_CHEST_ITEM_PX:
				item_sprite.scale = Vector2.ONE * (MAX_CHEST_ITEM_PX / max_dim)
			else:
				item_sprite.scale = Vector2.ONE

	if is_instance_valid(item_glow):
		item_glow.visible = true
		item_glow.color = Color(item_col.r, item_col.g, item_col.b, 0.38)

	if is_instance_valid(qty_label):
		if quantity > 1:
			qty_label.visible = true
			qty_label.text = "x%d" % quantity
		else:
			qty_label.visible = false


func _refresh_prompt() -> void:
	if not is_instance_valid(interact_prompt):
		return
	if _state == State.CLOSED:
		var tier_col: Color = RarityConfigScript.get_rarity_color(chest_rarity)
		interact_prompt.color_variant = InteractPromptComponentScript.ColorVariant.CUSTOM
		interact_prompt.custom_bg_color = Color(0.06, 0.06, 0.11, 0.94)
		interact_prompt.custom_border_color = tier_col
		interact_prompt.custom_text_color = tier_col.lerp(Color.WHITE, 0.35)
		interact_prompt.prompt_verb = RarityConfigScript.get_chest_name(chest_rarity)
	elif _state == State.OPEN:
		var item_col: Color = item.get_display_color() if item != null else Color.WHITE
		interact_prompt.color_variant = InteractPromptComponentScript.ColorVariant.CUSTOM
		interact_prompt.custom_bg_color = Color(0.05, 0.07, 0.12, 0.95)
		interact_prompt.custom_border_color = item_col
		interact_prompt.custom_text_color = item_col.lerp(Color.WHITE, 0.25)
		if item != null:
			var qty_suffix: String = (" x%d" % quantity) if quantity > 1 else ""
			interact_prompt.prompt_verb = "%s%s" % [item.display_name, qty_suffix]
		else:
			interact_prompt.prompt_verb = "Empty"
	else:
		interact_prompt.enabled = false


func _on_interacted() -> void:
	if _state == State.CLOSED:
		if _elapsed < interact_delay:
			return
		_open_chest()
	elif _state == State.OPEN:
		_try_take_item()


func _open_chest() -> void:
	if _state != State.CLOSED:
		return
	if item == null:
		_start_fade_out()
		return

	_state = State.OPEN
	if is_instance_valid(chest_sprite) and _open_tex != null:
		chest_sprite.texture = _open_tex
		chest_sprite.scale = Vector2(1.18, 0.84)
		var chest_id: int = chest_sprite.get_instance_id()
		var tw := create_tween()
		tw.tween_property(chest_sprite, "scale", Vector2(0.94, 1.08), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(chest_sprite, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			var sp := instance_from_id(chest_id) as Sprite2D
			if is_instance_valid(sp):
				sp.scale = Vector2.ONE
		)

	if is_instance_valid(rarity_beam):
		rarity_beam.visible = false
	if is_instance_valid(rarity_glow):
		rarity_glow.visible = false

	_refresh_revealed_item_visuals()
	if is_instance_valid(item_reveal):
		item_reveal.position = Vector2(0.0, -5.0)
		item_reveal.scale = Vector2(0.45, 0.45)
		var rev_tw := create_tween()
		rev_tw.tween_property(item_reveal, "position", ITEM_REVEAL_BASE_POS, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rev_tw.parallel().tween_property(item_reveal, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_refresh_prompt()
	_spawn_open_sparkles()

	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(&"chest_open")
		if int(item.rarity) >= int(ItemDataScript.Rarity.RARE) or item.is_protected_item():
			am.play_sfx(RarityConfigScript.get_loot_drop_sfx(int(item.rarity)))


func _try_take_item() -> void:
	if _state != State.OPEN or item == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var player: Node = tree.get_first_node_in_group("player")
	if not is_instance_valid(player):
		return
	if player.has_method("is_dead") and bool(player.call("is_dead")):
		return
	var inv: Variant = player.get("inventory")
	if not is_instance_valid(inv) or not inv.has_method("add_item"):
		return

	var prev_qty: int = quantity
	var leftover: int = int(inv.call("add_item", item, maxi(1, quantity)))
	if leftover >= prev_qty:
		var am_err := get_node_or_null("/root/AudioManager")
		if is_instance_valid(am_err) and am_err.has_method("play_sfx"):
			am_err.play_sfx(&"altar_error")
		var msg: String = "Too Heavy!" if _would_exceed_weight(player) else "Bag Full!"
		_spawn_floating_text(msg, Color(1.0, 0.45, 0.40))
		return

	var taken_qty: int = prev_qty - leftover
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.play_sfx(RarityConfigScript.get_loot_drop_sfx(int(item.rarity)))

	var pickup_label: String = ("%s x%d" % [item.display_name, taken_qty]) if taken_qty > 1 else item.display_name
	_spawn_floating_text(pickup_label, item.get_display_color())

	if leftover > 0:
		quantity = leftover
		_refresh_revealed_item_visuals()
		_refresh_prompt()
		return

	_start_fade_out()


func _would_exceed_weight(player: Node) -> bool:
	if not is_instance_valid(player) or item == null:
		return false
	var inv: Variant = player.get("inventory")
	if not is_instance_valid(inv):
		return false
	if item.is_protected_item():
		return false
	if not inv.has_method("get_total_weight") or not inv.has_method("get_max_weight"):
		return false
	return float(inv.call("get_total_weight")) + item.weight > float(inv.call("get_max_weight"))


func _start_fade_out() -> void:
	if _state == State.FADING:
		return
	_state = State.FADING
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", true)
	if is_instance_valid(interact_prompt):
		interact_prompt.enabled = false
	if is_instance_valid(item_reveal):
		item_reveal.visible = false
	if is_instance_valid(rarity_beam):
		rarity_beam.visible = false
	if is_instance_valid(rarity_glow):
		rarity_glow.visible = false

	var self_id: int = get_instance_id()
	var tw := create_tween()
	tw.tween_interval(0.18)
	tw.tween_property(self, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(self_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _play_drop_sfx() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if not is_instance_valid(am) or not am.has_method("play_sfx"):
		return
	am.play_sfx(&"chest_drop")
	if chest_rarity >= int(ItemDataScript.Rarity.RARE):
		am.play_sfx(RarityConfigScript.get_loot_drop_sfx(chest_rarity))


func _play_spawn_hop() -> void:
	var raw_offset: Vector2 = _custom_scatter_offset if _has_custom_scatter else Vector2(randf_range(-16.0, 16.0), randf_range(-10.0, 12.0))
	var target_pos: Vector2 = _resolve_safe_landing_pos(position, position + raw_offset)
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(chest_sprite):
		chest_sprite.position.y = CHEST_SPRITE_BASE_POS.y - 12.0
		tw.parallel().tween_property(chest_sprite, "position:y", CHEST_SPRITE_BASE_POS.y, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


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


func _spawn_open_sparkles() -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var col: Color = RarityConfigScript.get_rarity_color(chest_rarity)
	var fx := CPUParticles2D.new()
	fx.position = position + Vector2(0.0, -10.0)
	fx.amount = 10 + chest_rarity * 4
	fx.lifetime = 0.42
	fx.one_shot = true
	fx.explosiveness = 0.92
	fx.direction = Vector2(0.0, -1.0)
	fx.spread = 110.0
	fx.initial_velocity_min = 18.0
	fx.initial_velocity_max = 46.0
	fx.gravity = Vector2(0.0, 85.0)
	fx.scale_amount_min = 1.2
	fx.scale_amount_max = 2.4
	fx.color = col.lerp(Color.WHITE, 0.3)
	fx.emitting = true
	parent_node.add_child(fx)

	var fx_id: int = fx.get_instance_id()
	var tree := get_tree()
	if tree != null:
		tree.create_timer(0.60, true, false, true).timeout.connect(func() -> void:
			var n := instance_from_id(fx_id) as Node
			if is_instance_valid(n):
				n.queue_free()
		)


func _spawn_floating_text(msg: String, color: Color) -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var lbl := Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.global_position = global_position + Vector2(-28.0, -24.0)
	lbl.z_index = 20
	parent_node.add_child(lbl)

	var lbl_id: int = lbl.get_instance_id()
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 16.0, 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.70)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(lbl_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


static func _load_texture_safe(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var tex := load(res_path) as Texture2D
		if tex != null:
			return tex
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var img := Image.load_from_file(abs_path)
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


static func _create_fallback_item_icon(col: Color) -> ImageTexture:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 8):
		for x in range(2, 8):
			img.set_pixel(x, y, Color(0.12, 0.12, 0.16, 1.0) if (x == 2 or x == 7 or y == 2 or y == 7) else col)
	return ImageTexture.create_from_image(img)
