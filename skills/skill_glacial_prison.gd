extends Node2D
class_name SkillGlacialPrison
## Glacial Prison: Erupts jagged ice spires that Freeze foes; shattering frozen foes fires 6 piercing ice shards.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const SkillChainReactions = preload("res://skills/skill_chain_reactions.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

const SPIRE_TEX_PATH := "res://assets/art/skills/ice_spire.png"

var source_node: Node = null
var rank: int = 1
var aoe_radius: float = 72.0
var freeze_duration: float = 2.0
var burst_damage: int = 33
var intl: int = 0
var crit_chance: float = 0.0

var _elapsed: float = 0.0
var _spire_tex: Texture2D = null
var _enemy_spires: Array[Dictionary] = []
var _ring_spires: Array[Sprite2D] = []
var _prop_hit_ids: Array[int] = []


func setup(p_source: Node, p_rank: int, p_aoe_radius: float, p_intl: int, p_crit: float) -> void:
	source_node = p_source
	rank = clampi(p_rank, 1, 3)
	aoe_radius = maxf(40.0, p_aoe_radius)
	freeze_duration = 2.0 + float(rank - 1) * 0.5
	intl = p_intl
	burst_damage = 22 + rank * 11 + intl * 3
	crit_chance = p_crit


func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spire_tex = _load_texture(SPIRE_TEX_PATH)

	_spawn_perimeter_spires()
	_freeze_enemies_in_area()

	var ring := SkillAoeRing.new()
	ring.global_position = global_position
	ring.setup(0, aoe_radius, 0.32, Color(0.45, 0.92, 1.0, 1.0), 0.0)
	var parent_node := get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(ring)

	AudioManager.play_sfx(&"skill_ice_shatter", {"pitch_min": 0.85, "pitch_max": 0.95})
	queue_redraw()


func _spawn_perimeter_spires() -> void:
	for i in range(6):
		var ang: float = float(i) * (TAU / 6.0) + randf_range(-0.15, 0.15)
		var dist: float = aoe_radius * randf_range(0.58, 0.88)
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture = _spire_tex
		sp.position = Vector2(cos(ang), sin(ang)) * dist
		sp.offset = Vector2(0.0, -10.0)
		sp.scale = Vector2(0.2, 0.2)
		sp.modulate = Color(0.88, 0.98, 1.0, 0.92)
		add_child(sp)
		_ring_spires.append(sp)
		var tw := create_tween()
		tw.tween_property(sp, "scale", Vector2(1.05, 1.05), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _freeze_enemies_in_area() -> void:
	var tree := get_tree()
	if tree == null:
		return

	var src_id: int = source_node.get_instance_id() if is_instance_valid(source_node) else 0
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var enemy_node := node as Node2D
		var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
		var to_enemy: Vector2 = enemy_node.global_position - global_position
		if to_enemy.length() <= aoe_radius + reach_bonus:
			var push_dir: Vector2 = to_enemy.normalized() if to_enemy.length_squared() > 0.001 else Vector2.RIGHT
			if enemy_node.has_method("take_damage_packet"):
				var pkt := DamagePacket.create_elemental(ElementType.Element.ICE, burst_damage, push_dir, 0.25, source_node, true)
				pkt.crit_chance = crit_chance
				pkt.trigger_hit_stop = false
				pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.FREEZE, 1.0, 0.5, freeze_duration))
				enemy_node.take_damage_packet(pkt)
			elif enemy_node.has_method("take_damage"):
				enemy_node.take_damage(burst_damage, push_dir, 0.25)

			if is_instance_valid(enemy_node):
				enemy_node.set_meta(&"glacial_prison_shatter", {
					"rank": rank,
					"intl": intl,
					"crit": crit_chance,
					"source_id": src_id,
				})
				enemy_node.set_meta(&"glacial_shattered", false)
				if enemy_node.has_method("is_dead") and enemy_node.is_dead():
					SkillChainReactions.shatter_frozen_enemy(enemy_node)
				else:
					var encase := Sprite2D.new()
					encase.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					encase.texture = _spire_tex
					encase.offset = Vector2(0.0, -10.0)
					encase.scale = Vector2(1.25, 1.25)
					encase.modulate = Color(0.85, 0.98, 1.0, 0.85)
					encase.z_index = 4
					var parent_node := get_parent() if is_instance_valid(get_parent()) else self
					parent_node.add_child(encase)
					encase.global_position = enemy_node.global_position
					_enemy_spires.append({
						"enemy_id": enemy_node.get_instance_id(),
						"sprite": encase,
					})

	DungeonPropHelper.hit_destructibles_in_area(tree, global_position, aoe_radius, burst_damage, Vector2.ZERO, -1.0, _prop_hit_ids)
	var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
	HitFeedback.shake_camera_rumble(tree, cam, 2.2, 0.16, 4)


func _process(delta: float) -> void:
	_elapsed += delta
	var remaining_ratio: float = clampf(1.0 - (_elapsed / freeze_duration), 0.0, 1.0)

	for sp in _ring_spires:
		if is_instance_valid(sp):
			sp.modulate.a = clampf(remaining_ratio * 2.2, 0.0, 0.92)

	var alive_spires: Array[Dictionary] = []
	for entry in _enemy_spires:
		var e_id: int = int(entry.get("enemy_id", 0))
		var sp := entry.get("sprite", null) as Sprite2D
		var enemy_node := instance_from_id(e_id) as Node2D
		if not is_instance_valid(enemy_node) or (enemy_node.has_method("is_dead") and enemy_node.is_dead()) or bool(enemy_node.get_meta(&"glacial_shattered", false)):
			if is_instance_valid(sp):
				sp.queue_free()
			continue
		if is_instance_valid(sp):
			sp.global_position = enemy_node.global_position
			sp.modulate.a = clampf(remaining_ratio * 2.2, 0.35, 0.85)
		alive_spires.append(entry)
	_enemy_spires = alive_spires

	queue_redraw()

	if _elapsed >= freeze_duration:
		# Auto-shatter any remaining encased targets when prison expires
		for entry in _enemy_spires:
			var e_id: int = int(entry.get("enemy_id", 0))
			var sp := entry.get("sprite", null) as Sprite2D
			if is_instance_valid(sp):
				sp.queue_free()
			var enemy_node := instance_from_id(e_id) as Node2D
			if is_instance_valid(enemy_node) and not (enemy_node.has_method("is_dead") and enemy_node.is_dead()):
				SkillChainReactions.shatter_frozen_enemy(enemy_node)
		_enemy_spires.clear()
		queue_free()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(0.1, freeze_duration), 0.0, 1.0)
	var alpha: float = clampf((1.0 - t) * 1.4, 0.0, 0.55)
	draw_circle(Vector2.ZERO, aoe_radius, Color(0.32, 0.85, 1.0, alpha * 0.22))
	draw_arc(Vector2.ZERO, aoe_radius, 0.0, TAU, 40, Color(0.55, 0.94, 1.0, alpha * 0.9), 1.5)


func _load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var gp := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(gp):
		var img := Image.load_from_file(gp)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
