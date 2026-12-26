extends Node2D
class_name SkillMeteorStorm
## Starfall Cataclysm: Calls down staggered space meteors onto shrinking ground shadows, leaving burning magma pools.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

const METEOR_TEX_PATH := "res://assets/art/skills/meteor_rock.png"
const MAGMA_TEX_PATH := "res://assets/art/skills/magma_pool.png"

class FallingMeteor:
	var target_offset: Vector2
	var start_delay: float
	var fall_duration: float
	var elapsed: float = 0.0
	var started: bool = false
	var landed: bool = false
	var start_sky_offset: Vector2
	var sprite: Sprite2D = null

class MagmaPool:
	var offset: Vector2
	var remaining: float
	var max_duration: float
	var tick_accum: float = 0.0
	var radius: float = 28.0
	var sprite: Sprite2D = null

var source_node: Node = null
var rank: int = 1
var zone_radius: float = 78.0
var impact_radius: float = 42.0
var impact_damage: int = 38
var magma_damage: int = 9
var magma_duration: float = 4.0
var crit_chance: float = 0.0

var _meteors: Array[FallingMeteor] = []
var _pools: Array[MagmaPool] = []
var _total_elapsed: float = 0.0
var _meteor_tex: Texture2D = null
var _magma_tex: Texture2D = null
var _prop_hit_ids: Array[int] = []


func setup(p_source: Node, p_rank: int, p_zone_radius: float, p_intl: int, p_crit: float) -> void:
	source_node = p_source
	rank = clampi(p_rank, 1, 3)
	zone_radius = maxf(40.0, p_zone_radius)
	impact_radius = 40.0 + float(rank - 1) * 4.0
	impact_damage = 26 + rank * 12 + p_intl * 3
	magma_damage = 6 + rank * 3 + int(roundf(float(p_intl) * 0.8))
	magma_duration = 3.5 + float(rank - 1) * 0.75
	crit_chance = p_crit


func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_meteor_tex = _load_texture(METEOR_TEX_PATH)
	_magma_tex = _load_texture(MAGMA_TEX_PATH)

	var count: int = 3 if rank == 1 else (5 if rank == 2 else 7)
	var step_delay: float = 0.24 if rank == 1 else (0.20 if rank == 2 else 0.17)
	var spread_max: float = maxf(12.0, zone_radius - 22.0)

	for i in range(count):
		var m := FallingMeteor.new()
		if i == 0:
			m.target_offset = Vector2.ZERO
		else:
			var ang: float = float(i - 1) * (TAU / float(maxi(1, count - 1))) + randf_range(-0.35, 0.35)
			var dist: float = randf_range(spread_max * 0.42, spread_max)
			m.target_offset = Vector2(cos(ang), sin(ang)) * dist
		m.start_delay = float(i) * step_delay
		m.fall_duration = 0.40
		m.start_sky_offset = Vector2(68.0, -195.0)
		m.sprite = Sprite2D.new()
		m.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.sprite.texture = _meteor_tex
		m.sprite.visible = false
		m.sprite.z_index = 6
		add_child(m.sprite)
		_meteors.append(m)

	queue_redraw()


func _process(delta: float) -> void:
	_total_elapsed += delta

	var active_meteors: int = 0
	for m in _meteors:
		if m.landed:
			continue
		active_meteors += 1
		if _total_elapsed < m.start_delay:
			continue
		if not m.started:
			m.started = true
			if is_instance_valid(m.sprite):
				m.sprite.visible = true
		m.elapsed += delta
		var t: float = clampf(m.elapsed / m.fall_duration, 0.0, 1.0)
		var fall_t: float = t * t # Accelerate downward due to gravity
		if is_instance_valid(m.sprite):
			m.sprite.position = m.target_offset + m.start_sky_offset.lerp(Vector2(0.0, -6.0), fall_t)
			m.sprite.rotation = lerpf(-0.2, 0.15, t)
			var s: float = lerpf(0.75, 1.35, fall_t)
			m.sprite.scale = Vector2(s, s)
		if t >= 1.0:
			_detonate_meteor(m)

	var remaining_pools: Array[MagmaPool] = []
	for p in _pools:
		p.remaining -= delta
		p.tick_accum += delta
		if p.tick_accum >= 0.55:
			p.tick_accum -= 0.55
			_tick_magma_pool(p)
		if is_instance_valid(p.sprite):
			var fade: float = clampf(p.remaining / 0.6, 0.0, 1.0)
			var flicker: float = 0.92 + 0.08 * sin(_total_elapsed * 12.0 + p.offset.x)
			p.sprite.modulate = Color(1.0, flicker, flicker, fade * 0.9)
		if p.remaining > 0.0:
			remaining_pools.append(p)
		elif is_instance_valid(p.sprite):
			p.sprite.queue_free()
	_pools = remaining_pools

	queue_redraw()

	if active_meteors == 0 and _pools.is_empty():
		queue_free()


func _detonate_meteor(m: FallingMeteor) -> void:
	m.landed = true
	if is_instance_valid(m.sprite):
		m.sprite.queue_free()

	var world_pos: Vector2 = global_position + m.target_offset
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.has_method("is_dead") and node.is_dead():
				continue
			var enemy_node := node as Node2D
			var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
			var to_enemy: Vector2 = enemy_node.global_position - world_pos
			if to_enemy.length() <= impact_radius + reach_bonus:
				var push_dir: Vector2 = to_enemy.normalized() if to_enemy.length_squared() > 0.001 else Vector2.RIGHT
				if enemy_node.has_method("take_damage_packet"):
					var pkt := DamagePacket.create_elemental(ElementType.Element.FIRE, impact_damage, push_dir, 1.6, source_node, true)
					pkt.crit_chance = crit_chance
					pkt.armor_damage_mult = 1.8 if rank < 3 else 2.4
					pkt.stun_duration = 0.25
					pkt.hit_stop_duration = 0.035
					pkt.screen_shake_intensity = 2.8
					pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.BURN, 0.75, float(5 + rank * 3), 3.5))
					enemy_node.take_damage_packet(pkt)
				elif enemy_node.has_method("take_damage"):
					enemy_node.take_damage(impact_damage, push_dir, 1.6)

		DungeonPropHelper.hit_destructibles_in_area(tree, world_pos, impact_radius, impact_damage, Vector2.ZERO, -1.0, _prop_hit_ids)
		var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
		HitFeedback.shake_camera_rumble(tree, cam, 2.8, 0.18, 5)

	var ring := SkillAoeRing.new()
	ring.global_position = world_pos
	ring.setup(1, impact_radius, 0.26, Color(1.0, 0.45, 0.15, 1.0), 0.0)
	ring.damage = 0
	var parent_node := get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(ring)

	AudioManager.play_sfx(&"skill_meteor_impact")

	# Spawn lingering scorched magma pool
	var pool := MagmaPool.new()
	pool.offset = m.target_offset
	pool.remaining = magma_duration
	pool.max_duration = magma_duration
	pool.radius = 28.0
	pool.sprite = Sprite2D.new()
	pool.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pool.sprite.texture = _magma_tex
	pool.sprite.position = m.target_offset
	pool.sprite.z_index = -1
	pool.sprite.scale = Vector2(1.4, 1.4)
	add_child(pool.sprite)
	_pools.append(pool)


func _tick_magma_pool(p: MagmaPool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var world_pos: Vector2 = global_position + p.offset
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var enemy_node := node as Node2D
		var reach_bonus: float = float(enemy_node.call("get_reach_bonus")) if enemy_node.has_method("get_reach_bonus") else 0.0
		if enemy_node.global_position.distance_to(world_pos) <= p.radius + reach_bonus:
			if enemy_node.has_method("take_damage_packet"):
				var pkt := DamagePacket.create_elemental(ElementType.Element.FIRE, magma_damage, Vector2.ZERO, 0.0, source_node, true)
				pkt.trigger_hit_stop = false
				pkt.armor_damage_mult = 1.5 if rank >= 3 else 1.0
				pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.BURN, 0.45, float(4 + rank * 2), 2.5))
				enemy_node.take_damage_packet(pkt)
			elif enemy_node.has_method("take_damage"):
				enemy_node.take_damage(magma_damage, Vector2.ZERO, 0.0)


func _draw() -> void:
	# Outer zone outline while meteors are incoming
	var any_pending: bool = false
	for m in _meteors:
		if not m.landed:
			any_pending = true
			if m.started:
				var t: float = clampf(m.elapsed / m.fall_duration, 0.0, 1.0)
				# Ground shadow & impact warning ring
				var shadow_r: float = lerpf(6.0, impact_radius * 0.42, t)
				draw_circle(m.target_offset, shadow_r, Color(0.05, 0.01, 0.01, 0.48))
				draw_arc(m.target_offset, impact_radius * lerpf(1.0, 0.85, t), 0.0, TAU, 24, Color(1.0, 0.42, 0.12, 0.72), 1.5)
				# Sky flame trail behind meteor
				var cur_pos: Vector2 = m.target_offset + m.start_sky_offset.lerp(Vector2(0.0, -6.0), t * t)
				var tail_pos: Vector2 = cur_pos + Vector2(18.0, -48.0)
				draw_line(cur_pos, tail_pos, Color(1.0, 0.45, 0.1, 0.75), 5.0)
				draw_line(cur_pos, cur_pos + Vector2(10.0, -26.0), Color(1.0, 0.92, 0.55, 0.9), 2.5)

	if any_pending:
		draw_arc(Vector2.ZERO, zone_radius, 0.0, TAU, 40, Color(1.0, 0.38, 0.14, 0.32), 1.0)


func _load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var gp := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(gp):
		var img := Image.load_from_file(gp)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
