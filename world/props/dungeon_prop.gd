extends Node2D
class_name DungeonProp
## Reusable dungeon prop node configured from zone JSON prop definitions.
## Supports sprite regions, optional foot StaticBody2D collision, per-layer
## Z/Y-sorting overrides, and destructible prop damage, debris, SFX, and drops.

const HitFeedbackScript = preload("res://components/hit_feedback.gd")
const DamagePacketScript = preload("res://combat/damage_packet.gd")
const GOLD_DROP_SCENE_PATH := "res://items/gold_drop.tscn"

@onready var sprite: Sprite2D = $Sprite2D
@onready var static_body: StaticBody2D = $StaticBody2D
@onready var collision_shape: CollisionShape2D = $StaticBody2D/CollisionShape2D

@export var prop_id: String = ""
@export var placement_layer: String = "floor"
@export var destructible: bool = false
@export var max_hp: int = 0
@export var current_hp: int = 0
@export var loot_table_id: String = ""
@export var break_sfx: String = ""
@export var hit_sfx: String = ""

var _base_offset: Vector2 = Vector2(0, -5)
var _is_broken: bool = false


func _ready() -> void:
	add_to_group("dungeon_props")
	if destructible and not _is_broken:
		add_to_group("destructible_props")


## Configures this prop instance from a parsed ZoneConfig prop item dictionary.
func configure_prop(item_cfg: Dictionary) -> void:
	if not is_instance_valid(sprite):
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(static_body):
		static_body = get_node_or_null("StaticBody2D") as StaticBody2D
	if not is_instance_valid(collision_shape):
		collision_shape = get_node_or_null("StaticBody2D/CollisionShape2D") as CollisionShape2D

	prop_id = String(item_cfg.get("id", ""))
	placement_layer = String(item_cfg.get("placement", "floor"))
	destructible = bool(item_cfg.get("destructible", false))
	max_hp = maxi(0, int(item_cfg.get("max_hp", 0)))
	current_hp = max_hp
	_is_broken = false
	loot_table_id = String(item_cfg.get("loot_table_id", ""))
	break_sfx = String(item_cfg.get("break_sfx", ""))
	hit_sfx = String(item_cfg.get("hit_sfx", ""))

	var y_sorted: bool = bool(item_cfg.get("y_sorted", true))
	var target_z: int = int(item_cfg.get("z_index", 0))
	if y_sorted:
		z_as_relative = true
		z_index = target_z
	else:
		# Detach from parent Props Y-sort when rendering on walls or flat in water.
		z_as_relative = false
		z_index = target_z
		y_sort_enabled = false

	_base_offset = item_cfg.get("sprite_offset", Vector2(0, -5)) as Vector2
	var tex_path: String = String(item_cfg.get("texture", ""))
	if is_instance_valid(sprite) and not tex_path.is_empty():
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var region: Rect2 = item_cfg.get("region", Rect2()) as Rect2
			if region.size.x > 0.0 and region.size.y > 0.0:
				sprite.region_enabled = true
				sprite.region_rect = region
			else:
				sprite.region_enabled = false
			sprite.offset = _base_offset

	var collides: bool = bool(item_cfg.get("collides", false))
	if is_instance_valid(collision_shape):
		collision_shape.disabled = not collides
		if collides:
			var col_size: Vector2 = item_cfg.get("collision_size", Vector2(10, 6)) as Vector2
			var rect := RectangleShape2D.new()
			rect.size = Vector2(maxf(2.0, col_size.x), maxf(2.0, col_size.y))
			collision_shape.shape = rect
			collision_shape.position = item_cfg.get("collision_offset", Vector2(0, 1)) as Vector2
	if is_instance_valid(static_body):
		static_body.collision_layer = 1 if collides else 0
		static_body.collision_mask = 0

	if destructible and not _is_broken:
		add_to_group("destructible_props")
	elif is_in_group("destructible_props"):
		remove_from_group("destructible_props")


func is_destructible_alive() -> bool:
	return destructible and not _is_broken and current_hp > 0


## Applies damage to this prop if destructible, playing hit flash/SFX or breaking it.
func apply_prop_damage(amount: int) -> bool:
	if not is_destructible_alive() or amount <= 0:
		return false
	current_hp = maxi(0, current_hp - amount)
	if current_hp > 0:
		_play_hit_feedback()
		return false
	_break_prop()
	return true


func take_damage(amount: int, _hit_dir: Vector2 = Vector2.ZERO, _kb_mult: float = 1.0) -> void:
	apply_prop_damage(maxi(1, amount))


func take_damage_packet(packet: DamagePacketScript) -> void:
	if packet == null:
		return
	var total: int = packet.physical_damage
	for elem_dmg in packet.elemental_damage.values():
		total += int(elem_dmg)
	apply_prop_damage(maxi(1, total))


func _play_hit_feedback() -> void:
	var sfx_id: StringName = StringName(hit_sfx) if not hit_sfx.is_empty() else &"sword_enemy_hit"
	_play_sfx_safe(sfx_id, {"pitch_min": 0.90, "pitch_max": 1.12})
	if is_instance_valid(sprite):
		var tree := get_tree()
		if tree != null:
			HitFeedbackScript.flash_node(tree, sprite, Color(1.6, 1.4, 1.4, 1.0), Color.WHITE, 0.08)
		sprite.offset = _base_offset + Vector2(randf_range(-1.5, 1.5), -1.0)
		var sprite_id: int = sprite.get_instance_id()
		var base_off: Vector2 = _base_offset
		if tree != null:
			tree.create_timer(0.07, true, false, true).timeout.connect(func() -> void:
				var sp := instance_from_id(sprite_id) as Sprite2D
				if is_instance_valid(sp):
					sp.offset = base_off
			)


func _break_prop() -> void:
	if _is_broken:
		return
	_is_broken = true
	if is_in_group("destructible_props"):
		remove_from_group("destructible_props")
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", true)
	if is_instance_valid(static_body):
		static_body.set_deferred("collision_layer", 0)

	var sfx_id: StringName = StringName(break_sfx) if not break_sfx.is_empty() else &"sword_enemy_hit"
	_play_sfx_safe(sfx_id)

	_spawn_debris_burst()
	_spawn_break_drops()
	queue_free()


func _play_sfx_safe(sfx_id: StringName, overrides: Dictionary = {}) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_id, overrides)


func _spawn_debris_burst() -> void:
	var parent_node := get_parent()
	if not is_instance_valid(parent_node):
		return
	var debris := CPUParticles2D.new()
	debris.position = position + Vector2(0, -4)
	debris.amount = 10
	debris.lifetime = 0.35
	debris.one_shot = true
	debris.explosiveness = 0.95
	debris.direction = Vector2(0, -1)
	debris.spread = 160.0
	debris.initial_velocity_min = 24.0
	debris.initial_velocity_max = 58.0
	debris.gravity = Vector2(0, 140)
	debris.scale_amount_min = 1.5
	debris.scale_amount_max = 2.8
	debris.color = Color(0.83, 0.43, 0.27, 1.0) if "pot" in prop_id else Color(0.76, 0.53, 0.34, 1.0)
	debris.emitting = true
	parent_node.add_child(debris)

	var tree := get_tree()
	var debris_id: int = debris.get_instance_id()
	if tree != null:
		tree.create_timer(0.55, true, false, true).timeout.connect(func() -> void:
			var node := instance_from_id(debris_id) as Node
			if is_instance_valid(node):
				node.queue_free()
		)


func _spawn_break_drops() -> void:
	if loot_table_id.is_empty():
		return
	var parent_node := get_parent()
	if not is_instance_valid(parent_node):
		return

	var gold_chance: float = 0.55
	var max_coins: int = 3
	var item_mult: float = 0.25
	if loot_table_id == "crate_basic":
		gold_chance = 0.75
		max_coins = 5
		item_mult = 0.35

	if randf() < gold_chance:
		var coin_total: int = randi_range(1, max_coins)
		var gold_scene := load(GOLD_DROP_SCENE_PATH) as PackedScene
		var drop := gold_scene.instantiate() as Node2D if gold_scene != null else null
		if drop != null:
			drop.set("gold_amount", coin_total)
			drop.position = position + Vector2(randf_range(-4.0, 4.0), randf_range(-2.0, 4.0))
			parent_node.call_deferred("add_child", drop)

	var lm := get_node_or_null("/root/LootManager")
	if is_instance_valid(lm) and lm.has_method("spawn_loot_for_enemy") and randf() < (0.14 if loot_table_id == "pot_basic" else 0.20):
		lm.spawn_loot_for_enemy(parent_node, position, 0, null, [], item_mult)


## Shared hit detector for melee swings, AoEs, dashes, and projectiles.
## Tracks hit instance IDs inside `already_hit_ids` (`Array`) when provided.
static func hit_destructibles_in_area(
	tree: SceneTree,
	origin: Vector2,
	radius: float,
	damage: int,
	facing: Vector2 = Vector2.ZERO,
	cos_threshold: float = -1.0,
	already_hit_ids: Array = []
) -> int:
	if tree == null or radius <= 0.0:
		return 0
	var hit_count: int = 0
	var dmg: int = maxi(1, damage)
	for node in tree.get_nodes_in_group("destructible_props"):
		if not is_instance_valid(node) or not (node is DungeonProp):
			continue
		var prop := node as DungeonProp
		if not prop.is_destructible_alive():
			continue
		var pid: int = prop.get_instance_id()
		if already_hit_ids.has(pid):
			continue
		var to_prop: Vector2 = prop.global_position - origin
		var dist: float = to_prop.length()
		if dist > radius + 4.0:
			continue
		if cos_threshold > -0.99 and dist > 6.0 and facing.length_squared() > 0.01:
			var dir_to_prop: Vector2 = to_prop / dist
			if facing.normalized().dot(dir_to_prop) < cos_threshold:
				continue
		already_hit_ids.append(pid)
		prop.apply_prop_damage(dmg)
		hit_count += 1
	return hit_count
