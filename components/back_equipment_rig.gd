extends Node2D
class_name BackEquipmentRig
## Dynamic 4-directional back-equipment rig with fake 3D side-thickness for shields
## and diagonal shoulder-peek fan-out for single-weapon and dual-wield side profiles.

@export_group("Side Profile (Fake 3D Shield)")
@export var side_scale_x: float = 0.28
@export var edge_offset_x: float = 1.5
@export var edge_tint: Color = Color(0.35, 0.35, 0.40, 1.0)
@export var side_tilt_deg: float = 8.0

@export_group("Shield Scale & Anchors")
@export var shield_base_scale: Vector2 = Vector2(1.25, 1.25)
@export var anchor_right: Vector2 = Vector2(-5.0, 3.0)
@export var anchor_left: Vector2 = Vector2(5.0, 3.0)
@export var anchor_up: Vector2 = Vector2(0.0, 4.0)
@export var anchor_down: Vector2 = Vector2(0.0, 2.0)

@export_group("Block Pose")
@export var block_scale: Vector2 = Vector2(1.30, 1.30)
@export var block_side_scale_x: float = 0.38
@export var block_pos_down: Vector2 = Vector2(0.0, 7.0)
@export var block_pos_up: Vector2 = Vector2(0.0, -2.0)
@export var block_pos_right: Vector2 = Vector2(10.0, 4.0)
@export var block_pos_left: Vector2 = Vector2(-10.0, 4.0)

@export_group("Weapon Scale & Colors")
@export var sword_base_scale: Vector2 = Vector2(0.3, 0.3)
@export var off_side_tint: Color = Color(0.70, 0.70, 0.75, 1.0)

@export_group("Single Weapon Placement")
@export var main_pos_up: Vector2 = Vector2(0.0, -1.0)
@export var main_pos_down: Vector2 = Vector2(2.0, -4.0)
@export var main_pos_right: Vector2 = Vector2(-5.0, -3.0)
@export var main_pos_left: Vector2 = Vector2(5.0, -3.0)
@export var main_rot_up_deg: float = 45.0
@export var main_rot_down_deg: float = -45.0
@export var main_rot_right_deg: float = -55.0
@export var main_rot_left_deg: float = 55.0

@export_group("Dual Wield Placement")
@export var dw_main_pos_right: Vector2 = Vector2(-5.0, -3.0)
@export var dw_main_rot_right_deg: float = -50.0
@export var dw_off_pos_right: Vector2 = Vector2(-7.0, -2.0)
@export var dw_off_rot_right_deg: float = -68.0
@export var dw_main_pos_left: Vector2 = Vector2(5.0, -3.0)
@export var dw_main_rot_left_deg: float = 50.0
@export var dw_off_pos_left: Vector2 = Vector2(7.0, -2.0)
@export var dw_off_rot_left_deg: float = 68.0
@export var dw_off_pos_up: Vector2 = Vector2(0.0, -1.0)
@export var dw_off_rot_up_deg: float = -45.0
@export var dw_off_pos_down: Vector2 = Vector2(-2.0, -4.0)
@export var dw_off_rot_down_deg: float = 45.0

var shield_edge: Sprite2D = null
var shield_front: Sprite2D = null
var main_weapon_sprite: Sprite2D = null
var off_weapon_sprite: Sprite2D = null

var _shield_tex: Texture2D = null
var _sword_tex: Texture2D = null
var _off_weapon_tex: Texture2D = null
var _show_shield: bool = true
var _show_sword: bool = false
var _show_off_weapon: bool = false
var _is_blocking: bool = false
var _flash_tween: Tween = null
var _last_dir: Vector2 = Vector2.DOWN


func _ready() -> void:
	_ensure_sprites()
	update_facing(_last_dir)


func _ensure_sprites() -> void:
	shield_edge = get_node_or_null("ShieldEdge") as Sprite2D
	if shield_edge == null:
		shield_edge = Sprite2D.new()
		shield_edge.name = "ShieldEdge"
		add_child(shield_edge)
	shield_edge.centered = true
	shield_edge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shield_edge.modulate = edge_tint
	shield_edge.z_index = 0

	shield_front = get_node_or_null("ShieldFront") as Sprite2D
	if shield_front == null:
		shield_front = Sprite2D.new()
		shield_front.name = "ShieldFront"
		add_child(shield_front)
	shield_front.centered = true
	shield_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shield_front.z_index = 0

	main_weapon_sprite = get_node_or_null("MainWeaponSprite") as Sprite2D
	if main_weapon_sprite == null:
		main_weapon_sprite = get_node_or_null("SwordSprite") as Sprite2D
	if main_weapon_sprite == null:
		main_weapon_sprite = Sprite2D.new()
		main_weapon_sprite.name = "MainWeaponSprite"
		add_child(main_weapon_sprite)
	main_weapon_sprite.centered = true
	main_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	main_weapon_sprite.z_index = 0

	off_weapon_sprite = get_node_or_null("OffWeaponSprite") as Sprite2D
	if off_weapon_sprite == null:
		off_weapon_sprite = Sprite2D.new()
		off_weapon_sprite.name = "OffWeaponSprite"
		add_child(off_weapon_sprite)
	off_weapon_sprite.centered = true
	off_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	off_weapon_sprite.z_index = 0

	# Deterministic sibling draw order: ShieldEdge -> ShieldFront -> OffWeaponSprite -> MainWeaponSprite.
	move_child(shield_edge, 0)
	move_child(shield_front, 1)
	move_child(off_weapon_sprite, 2)
	move_child(main_weapon_sprite, 3)


func set_shield_texture(tex: Texture2D) -> void:
	_ensure_sprites()
	_shield_tex = tex
	shield_front.texture = tex
	shield_edge.texture = tex
	shield_front.region_enabled = false
	shield_edge.region_enabled = false
	shield_edge.modulate = edge_tint
	update_facing(_last_dir)


func set_sword_texture(tex: Texture2D, region_rect: Rect2 = Rect2()) -> void:
	_ensure_sprites()
	_sword_tex = tex
	main_weapon_sprite.texture = tex
	if tex != null and region_rect.size != Vector2.ZERO:
		main_weapon_sprite.region_enabled = true
		main_weapon_sprite.region_rect = region_rect
	else:
		main_weapon_sprite.region_enabled = false
	update_facing(_last_dir)


func set_off_weapon_texture(tex: Texture2D, region_rect: Rect2 = Rect2()) -> void:
	_ensure_sprites()
	_off_weapon_tex = tex
	off_weapon_sprite.texture = tex
	if tex != null and region_rect.size != Vector2.ZERO:
		off_weapon_sprite.region_enabled = true
		off_weapon_sprite.region_rect = region_rect
	else:
		off_weapon_sprite.region_enabled = false
	update_facing(_last_dir)


func set_shield_visible(enabled: bool) -> void:
	_show_shield = enabled
	update_facing(_last_dir)


func set_sword_visible(enabled: bool) -> void:
	_show_sword = enabled
	update_facing(_last_dir)


func set_off_weapon_visible(enabled: bool) -> void:
	_show_off_weapon = enabled
	update_facing(_last_dir)


func set_blocking(active: bool) -> void:
	_is_blocking = active
	update_facing(_last_dir)


func trigger_block_flash() -> void:
	_ensure_sprites()
	if not is_instance_valid(shield_front):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	shield_front.modulate = Color(1.5, 1.8, 2.2, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(shield_front, "modulate", Color.WHITE, 0.12)


func update_facing(dir: Vector2) -> void:
	_ensure_sprites()
	var d: Vector2 = dir if dir.length_squared() > 0.0001 else _last_dir
	_last_dir = d

	var has_shield: bool = _show_shield and _shield_tex != null
	var has_main: bool = _show_sword and _sword_tex != null
	var has_off: bool = _show_off_weapon and _off_weapon_tex != null
	var is_dual: bool = has_main and has_off and not has_shield

	shield_front.visible = has_shield
	shield_edge.modulate = edge_tint
	main_weapon_sprite.visible = has_main
	off_weapon_sprite.visible = is_dual
	main_weapon_sprite.scale = sword_base_scale
	off_weapon_sprite.scale = sword_base_scale
	main_weapon_sprite.modulate = Color.WHITE
	off_weapon_sprite.modulate = Color.WHITE

	var horizontal: bool = absf(d.x) >= absf(d.y)
	if _is_blocking and has_shield:
		main_weapon_sprite.visible = false
		off_weapon_sprite.visible = false
		shield_front.visible = true
		shield_front.rotation_degrees = 0.0
		if horizontal:
			var facing_right: bool = d.x > 0.0
			_set_in_front(true)
			shield_front.position = block_pos_right if facing_right else block_pos_left
			shield_front.scale = Vector2(block_side_scale_x * shield_base_scale.x, block_scale.y * shield_base_scale.y)
			shield_edge.visible = true
			shield_edge.position = shield_front.position + Vector2(-edge_offset_x if facing_right else edge_offset_x, 0.0)
			shield_edge.scale = shield_front.scale
			shield_edge.rotation_degrees = 0.0
		elif d.y < 0.0:
			_set_in_front(false)
			shield_front.position = block_pos_up
			shield_front.scale = Vector2(block_scale.x * shield_base_scale.x, block_scale.y * shield_base_scale.y)
			shield_edge.visible = false
		else:
			_set_in_front(true)
			shield_front.position = block_pos_down
			shield_front.scale = Vector2(block_scale.x * shield_base_scale.x, block_scale.y * shield_base_scale.y)
			shield_edge.visible = false
		return

	if horizontal:
		var facing_right: bool = d.x > 0.0
		var back_side: float = -1.0 if facing_right else 1.0
		_set_in_front(false)

		if has_shield:
			shield_front.position = anchor_right if facing_right else anchor_left
			shield_front.scale = Vector2(shield_base_scale.x * side_scale_x, shield_base_scale.y)
			shield_front.rotation_degrees = side_tilt_deg * back_side
			shield_edge.visible = true
			shield_edge.position = shield_front.position + Vector2(edge_offset_x * back_side, 0.0)
			shield_edge.scale = shield_front.scale
			shield_edge.rotation_degrees = shield_front.rotation_degrees
		else:
			shield_edge.visible = false

		if is_dual:
			main_weapon_sprite.position = dw_main_pos_right if facing_right else dw_main_pos_left
			main_weapon_sprite.rotation_degrees = dw_main_rot_right_deg if facing_right else dw_main_rot_left_deg
			main_weapon_sprite.flip_h = not facing_right
			off_weapon_sprite.position = dw_off_pos_right if facing_right else dw_off_pos_left
			off_weapon_sprite.rotation_degrees = dw_off_rot_right_deg if facing_right else dw_off_rot_left_deg
			off_weapon_sprite.flip_h = not facing_right
			off_weapon_sprite.modulate = off_side_tint
		else:
			main_weapon_sprite.position = main_pos_right if facing_right else main_pos_left
			main_weapon_sprite.rotation_degrees = main_rot_right_deg if facing_right else main_rot_left_deg
			main_weapon_sprite.flip_h = not facing_right
	elif d.y < 0.0:
		# Facing Up (North)
		_set_in_front(true)
		shield_front.position = anchor_up
		shield_front.scale = shield_base_scale
		shield_front.rotation_degrees = 0.0
		shield_edge.visible = false

		main_weapon_sprite.position = main_pos_up
		main_weapon_sprite.rotation_degrees = main_rot_up_deg
		main_weapon_sprite.flip_h = false
		off_weapon_sprite.position = dw_off_pos_up
		off_weapon_sprite.rotation_degrees = dw_off_rot_up_deg
		off_weapon_sprite.flip_h = false
	else:
		# Facing Down (South)
		_set_in_front(false)
		shield_front.position = anchor_down
		shield_front.scale = shield_base_scale
		shield_front.rotation_degrees = 0.0
		shield_edge.visible = false

		main_weapon_sprite.position = main_pos_down
		main_weapon_sprite.rotation_degrees = main_rot_down_deg
		main_weapon_sprite.flip_h = false
		off_weapon_sprite.position = dw_off_pos_down
		off_weapon_sprite.rotation_degrees = dw_off_rot_down_deg
		off_weapon_sprite.flip_h = false


func _set_in_front(in_front: bool) -> void:
	z_index = 0
	var p := get_parent()
	if not is_instance_valid(p):
		return
	var char_sprite := p.get_node_or_null("CharacterSprite")
	if not is_instance_valid(char_sprite):
		return
	if in_front and get_index() < char_sprite.get_index():
		if p.is_node_ready():
			p.move_child(self, char_sprite.get_index())
		else:
			p.call_deferred("move_child", self, char_sprite.get_index())
	elif not in_front and get_index() > char_sprite.get_index():
		if p.is_node_ready():
			p.move_child(self, char_sprite.get_index())
		else:
			p.call_deferred("move_child", self, char_sprite.get_index())
