extends Node2D
class_name BackEquipmentRig
## Dynamic 4-directional back-equipment rig with fake Y-axis squish and 3D edge thickness.
## Uses a single front-facing Texture2D for shields and automatically generates a darker rim edge on side views.

@export_group("Side Profile (Fake 3D)")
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

@export_group("Sword Placement")
@export var sword_base_scale: Vector2 = Vector2(0.3, 0.3)
@export var sword_pos_right: Vector2 = Vector2(-2.0, -3.0)
@export var sword_pos_left: Vector2 = Vector2(2.0, -3.0)
@export var sword_pos_up: Vector2 = Vector2(0.0, 0.0)
@export var sword_pos_down: Vector2 = Vector2(2.0, -2.0)
@export var sword_rot_right_deg: float = 35.0
@export var sword_rot_left_deg: float = -35.0
@export var sword_rot_up_deg: float = 45.0
@export var sword_rot_down_deg: float = -45.0

var shield_edge: Sprite2D = null
var shield_front: Sprite2D = null
var sword_sprite: Sprite2D = null

var _shield_tex: Texture2D = null
var _sword_tex: Texture2D = null
var _show_shield: bool = true
var _show_sword: bool = false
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

	sword_sprite = get_node_or_null("SwordSprite") as Sprite2D
	if sword_sprite == null:
		sword_sprite = Sprite2D.new()
		sword_sprite.name = "SwordSprite"
		add_child(sword_sprite)
	sword_sprite.centered = true
	sword_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sword_sprite.z_index = 0

	# Keep deterministic sibling order: ShieldEdge -> ShieldFront -> SwordSprite.
	move_child(shield_edge, 0)
	move_child(shield_front, 1)
	move_child(sword_sprite, 2)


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
	sword_sprite.texture = tex
	if tex != null and region_rect.size != Vector2.ZERO:
		sword_sprite.region_enabled = true
		sword_sprite.region_rect = region_rect
	else:
		sword_sprite.region_enabled = false
	update_facing(_last_dir)


func set_shield_visible(enabled: bool) -> void:
	_show_shield = enabled
	update_facing(_last_dir)


func set_sword_visible(enabled: bool) -> void:
	_show_sword = enabled
	update_facing(_last_dir)


func update_facing(dir: Vector2) -> void:
	_ensure_sprites()
	var d: Vector2 = dir if dir.length_squared() > 0.0001 else _last_dir
	_last_dir = d

	var has_shield: bool = _show_shield and _shield_tex != null
	var has_sword: bool = _show_sword and _sword_tex != null

	shield_front.visible = has_shield
	sword_sprite.visible = has_sword
	shield_edge.modulate = edge_tint

	var horizontal: bool = absf(d.x) >= absf(d.y)
	if horizontal:
		var facing_right: bool = d.x > 0.0
		var back_side: float = -1.0 if facing_right else 1.0
		z_index = -1
		shield_front.position = anchor_right if facing_right else anchor_left
		shield_front.scale = Vector2(shield_base_scale.x * side_scale_x, shield_base_scale.y)
		shield_front.rotation_degrees = side_tilt_deg * back_side

		shield_edge.visible = has_shield
		shield_edge.position = shield_front.position + Vector2(edge_offset_x * back_side, 0.0)
		shield_edge.scale = shield_front.scale
		shield_edge.rotation_degrees = shield_front.rotation_degrees

		sword_sprite.position = sword_pos_right if facing_right else sword_pos_left
		sword_sprite.rotation_degrees = sword_rot_right_deg if facing_right else sword_rot_left_deg
		sword_sprite.scale = sword_base_scale
	elif d.y < 0.0:
		# Facing Up (back to camera)
		z_index = 1
		shield_front.position = anchor_up
		shield_front.scale = shield_base_scale
		shield_front.rotation_degrees = 0.0
		shield_edge.visible = false

		sword_sprite.position = sword_pos_up
		sword_sprite.rotation_degrees = sword_rot_up_deg
		sword_sprite.scale = sword_base_scale
	else:
		# Facing Down (front to camera)
		z_index = -1
		shield_front.position = anchor_down
		shield_front.scale = shield_base_scale
		shield_front.rotation_degrees = 0.0
		shield_edge.visible = false

		sword_sprite.position = sword_pos_down
		sword_sprite.rotation_degrees = sword_rot_down_deg
		sword_sprite.scale = sword_base_scale
