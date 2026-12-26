extends Node2D
class_name SkillDimensionSever
## Dimension Sever: Slows nearby enemies & dims the arena, blinks through targets etching dimensional tear lines, then detonates all cuts simultaneously.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

var player_id: int = 0
var rank: int = 1
var atk: int = 10
var intl: int = 0
var crit_chance: float = 0.0
var facing_dir: Vector2 = Vector2.RIGHT
var weapon_elem: ElementType.Element = ElementType.Element.PHYSICAL

var _target_ids: Array[int] = []
var _slash_records: Array[Dictionary] = []
var _slash_lines: Array[Line2D] = []
var _dim_layer: CanvasLayer = null
var _dim_rect: ColorRect = null

var _slash_interval: float = 0.055
var _hold_after_slashes: float = 0.24
var _current_slash_idx: int = 0
var _step_timer: float = 0.0
var _holding_climax: bool = false
var _climax_timer: float = 0.0
var _last_blink_pos: Vector2 = Vector2.ZERO
var _detonated: bool = false


func setup(
	p_player: Node2D,
	p_rank: int,
	p_atk: int,
	p_intl: int,
	p_crit: float,
	p_dir: Vector2,
	p_weapon_elem: ElementType.Element
) -> void:
	player_id = p_player.get_instance_id() if is_instance_valid(p_player) else 0
	rank = clampi(p_rank, 1, 3)
	atk = p_atk
	intl = p_intl
	crit_chance = p_crit
	facing_dir = p_dir.normalized() if p_dir != Vector2.ZERO else Vector2.RIGHT
	weapon_elem = p_weapon_elem


func _ready() -> void:
	z_index = 9
	var player := instance_from_id(player_id) as Node2D
	if not is_instance_valid(player):
		queue_free()
		return

	_last_blink_pos = player.global_position + Vector2(0.0, -10.0)
	var max_targets: int = 4 if rank == 1 else (6 if rank == 2 else 9)
	var search_radius: float = 140.0 if rank == 1 else (155.0 if rank == 2 else 175.0)

	var candidates: Array[Dictionary] = []
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.has_method("is_dead") and node.is_dead():
				continue
			var d: float = (node as Node2D).global_position.distance_to(player.global_position)
			if d <= search_radius:
				candidates.append({"id": node.get_instance_id(), "dist": d})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))

	for i in range(mini(max_targets, candidates.size())):
		_target_ids.append(int(candidates[i]["id"]))

	var slash_count: int = maxi(3, _target_ids.size())
	var total_dur: float = float(slash_count) * _slash_interval + _hold_after_slashes

	# Local enemy slow-mo across the arena (keeps player & slash animation smooth)
	if tree != null:
		for node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if (node as Node2D).global_position.distance_to(player.global_position) <= search_radius + 45.0:
				if node.has_method("set_local_time_scale"):
					node.set_local_time_scale(0.12, total_dur + 0.12)

	var combat = player.get("_combat")
	if combat != null and combat.has_method("enter_skill_state"):
		combat.enter_skill_state(total_dur + 0.08, true)
	if player.get("_invincibility_timer") != null:
		player.set("_invincibility_timer", maxf(float(player.get("_invincibility_timer")), total_dur + 0.10))

	var sp := player.get_node_or_null("CharacterSprite") as CanvasItem
	if is_instance_valid(sp):
		sp.modulate.a = 0.35

	_create_dim_overlay()
	_step_timer = 0.01


func _exit_tree() -> void:
	if is_instance_valid(_dim_layer):
		_dim_layer.queue_free()
	var player := instance_from_id(player_id) as Node2D
	if is_instance_valid(player):
		var sp := player.get_node_or_null("CharacterSprite") as CanvasItem
		if is_instance_valid(sp):
			sp.modulate.a = 1.0


func _create_dim_overlay() -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	_dim_layer = CanvasLayer.new()
	_dim_layer.layer = 4
	_dim_rect = ColorRect.new()
	_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_rect.color = Color(0.02, 0.03, 0.09, 0.0)
	_dim_layer.add_child(_dim_rect)
	tree.current_scene.add_child(_dim_layer)
	var tw := _dim_rect.create_tween()
	tw.tween_property(_dim_rect, "color:a", 0.42, 0.10)


func _process(delta: float) -> void:
	if _detonated:
		return

	if not _holding_climax:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_perform_next_slash()
			_current_slash_idx += 1
			var total_slashes: int = maxi(3, _target_ids.size())
			if _current_slash_idx >= total_slashes:
				_holding_climax = true
				_climax_timer = _hold_after_slashes
			else:
				_step_timer = _slash_interval
	else:
		_climax_timer -= delta
		if _climax_timer <= 0.0:
			_detonate_all_cuts()


func _perform_next_slash() -> void:
	var player := instance_from_id(player_id) as Node2D
	if not is_instance_valid(player):
		_detonate_all_cuts()
		return

	var slash_pos: Vector2
	var target_id: int = 0
	if _current_slash_idx < _target_ids.size():
		target_id = _target_ids[_current_slash_idx]
		var target := instance_from_id(target_id) as Node2D
		if is_instance_valid(target):
			var e_z: float = float(target.call("get_elevation_z")) if target.has_method("get_elevation_z") else 0.0
			slash_pos = target.global_position + Vector2(0.0, -10.0 - e_z)
		else:
			slash_pos = _last_blink_pos + facing_dir * 28.0
			target_id = 0
	else:
		var spread: float = float(_current_slash_idx - 1) * 18.0
		slash_pos = player.global_position + Vector2(0.0, -10.0) + facing_dir * (38.0 + float(_current_slash_idx) * 14.0) + facing_dir.orthogonal() * spread

	# Blink trail line from previous position
	_spawn_fade_trail(_last_blink_pos, slash_pos, Color(0.45, 0.90, 1.0, 0.55), 1.5, 0.16)
	_last_blink_pos = slash_pos

	# Etch persistent dimensional tear line across target
	var slash_angle: float = randf_range(-1.2, 1.2) + float(_current_slash_idx % 2) * 1.1
	var half_vec := Vector2(cos(slash_angle), sin(slash_angle)) * 22.0
	var tear := Line2D.new()
	tear.width = 2.6
	tear.default_color = Color(0.75, 0.97, 1.0, 0.98)
	tear.z_index = 10
	var local_slash: Vector2 = to_local(slash_pos)
	tear.add_point(local_slash - half_vec)
	tear.add_point(local_slash + half_vec)
	add_child(tear)
	_slash_lines.append(tear)

	_slash_records.append({
		"target_id": target_id,
		"pos": slash_pos,
	})

	# Initial light slash tick + Arcane Mark primer
	if target_id != 0:
		var target_node := instance_from_id(target_id) as Node2D
		if is_instance_valid(target_node) and not (target_node.has_method("is_dead") and target_node.is_dead()):
			var tick_dmg: int = maxi(4, int(roundf(float(atk) * (0.40 + 0.10 * float(rank)))))
			if target_node.has_method("take_damage_packet"):
				var pkt := DamagePacket.create_physical(tick_dmg, Vector2.ZERO, 0.0, player)
				pkt.primary_element = weapon_elem
				pkt.trigger_hit_stop = false
				pkt.is_skill = false
				pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.ARCANE_MARK, 0.65, float(8 + rank * 3), 3.0))
				target_node.take_damage_packet(pkt)

	AudioManager.play_sfx(&"skill_dimension_slash")


func _spawn_fade_trail(from_pos: Vector2, to_pos: Vector2, col: Color, width_val: float, dur: float) -> void:
	var line := Line2D.new()
	line.width = width_val
	line.default_color = col
	line.z_index = 8
	line.add_point(to_local(from_pos))
	line.add_point(to_local(to_pos))
	add_child(line)
	var line_id: int = line.get_instance_id()
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, dur)
	tw.tween_callback(func() -> void:
		var l := instance_from_id(line_id) as Node
		if is_instance_valid(l):
			l.queue_free()
	)


func _detonate_all_cuts() -> void:
	if _detonated:
		return
	_detonated = true

	var player := instance_from_id(player_id) as Node2D
	if is_instance_valid(player):
		var sp := player.get_node_or_null("CharacterSprite") as CanvasItem
		if is_instance_valid(sp):
			sp.modulate.a = 1.0

	# Screen flash on simultaneous shatter
	if is_instance_valid(_dim_rect):
		_dim_rect.color = Color(0.75, 0.96, 1.0, 0.55)
		var layer_id: int = _dim_layer.get_instance_id() if is_instance_valid(_dim_layer) else 0
		var tw := _dim_rect.create_tween()
		tw.tween_property(_dim_rect, "color:a", 0.0, 0.18)
		tw.tween_callback(func() -> void:
			var dl := instance_from_id(layer_id) as Node
			if is_instance_valid(dl):
				dl.queue_free()
		)
		_dim_layer = null
		_dim_rect = null

	var burst_dmg: int = maxi(18, int(roundf(float(atk) * (1.35 + 0.35 * float(rank)))) + intl * 2)
	var crit_bonus: float = 0.20 if rank == 1 else (0.30 if rank == 2 else 0.45)
	var final_crit: float = clampf(crit_chance + crit_bonus, 0.0, 1.0)
	var prop_hit_ids: Array[int] = []
	var tree := get_tree()
	var parent_node := get_parent() if is_instance_valid(get_parent()) else self

	for rec in _slash_records:
		var t_id: int = int(rec.get("target_id", 0))
		var pos: Vector2 = rec.get("pos", Vector2.ZERO) as Vector2

		var ring := SkillAoeRing.new()
		ring.global_position = pos
		ring.setup(0, 34.0, 0.24, Color(0.55, 0.92, 1.0, 1.0), 0.0)
		parent_node.add_child(ring)

		if t_id != 0:
			var target := instance_from_id(t_id) as Node2D
			if is_instance_valid(target) and not (target.has_method("is_dead") and target.is_dead()):
				var kb_dir: Vector2 = (target.global_position - (player.global_position if is_instance_valid(player) else pos)).normalized()
				if target.has_method("take_damage_packet"):
					var pkt := DamagePacket.create_physical(int(roundf(float(burst_dmg) * 0.55)), kb_dir, 1.6, player)
					pkt.add_elemental(ElementType.Element.ARCANE, int(roundf(float(burst_dmg) * 0.45)))
					pkt.primary_element = ElementType.Element.ARCANE
					pkt.is_skill = true
					pkt.crit_chance = final_crit
					pkt.armor_damage_mult = 2.0
					pkt.stun_duration = 0.35
					pkt.trigger_hit_stop = false
					target.take_damage_packet(pkt)
				elif target.has_method("take_damage"):
					target.take_damage(burst_dmg, kb_dir, 1.6)

		if tree != null:
			DungeonPropHelper.hit_destructibles_in_area(tree, pos, 32.0, burst_dmg, Vector2.ZERO, -1.0, prop_hit_ids)

	for tear in _slash_lines:
		if is_instance_valid(tear):
			tear.width = 5.5
			var tw_t := tear.create_tween()
			tw_t.tween_property(tear, "modulate:a", 0.0, 0.18)

	if tree != null:
		HitFeedback.trigger_hit_stop(tree, 0.05, 0.070)
		var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
		HitFeedback.shake_camera_rumble(tree, cam, 3.6, 0.24, 6)

	AudioManager.play_sfx(&"skill_dimension_shatter")

	var self_id: int = get_instance_id()
	if tree != null:
		tree.create_timer(0.22, true, false, true).timeout.connect(func() -> void:
			var s := instance_from_id(self_id) as Node
			if is_instance_valid(s):
				s.queue_free()
		)
	else:
		queue_free()
