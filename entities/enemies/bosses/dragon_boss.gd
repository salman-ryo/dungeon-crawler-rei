extends "res://entities/enemies/enemy.gd"

const DragonProjectileScene = preload("res://entities/enemies/bosses/dragon_projectile.tscn")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var body_visual: Node2D = $EnemyVisual
@onready var east_visual: Node2D = $EnemyVisual/EastVisual
@onready var south_visual: Node2D = $EnemyVisual/SouthVisual

var _facing_dir: String = "east"
var _boss_pattern_index: int = 0
var _pending_meteor_positions: Array[Vector2] = []
var _pending_meteor_telegraphs: Array[AttackTelegraph] = []
var _charge_trail_timer: float = 0.0
var _charge_hit_player: bool = false


func _ready() -> void:
	attack_mode = AttackMode.RANGED
	ranged_attack_range = 165.0
	preferred_min_range = 52.0
	projectile_speed = 245.0
	projectile_damage = 14
	contact_damage = 16
	windup_duration = 0.52
	attack_cooldown = 0.90
	stagger_on_hit = false
	is_calamity = true
	boss_title = "Pyreclaw"
	boss_epithet = "The Ash-Wing Sovereign"
	phase_thresholds = PackedFloat32Array([0.66, 0.33])
	if elemental_profile == null:
		elemental_profile = load("res://data/combat/profiles/dragon_boss_profile.tres")
	add_to_group("bosses")
	super._ready()
	attack_range = 42.0
	attack_lunge_speed = 0.0
	attack_hit_radius = 28.0
	_apply_facing("east")
	if animation_player and animation_player.has_animation("idle_east"):
		animation_player.play("idle_east")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead or animation_player == null:
		return

	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		_update_facing_from_vector(_attack_dir * 10.0)
	else:
		_update_facing_from_vector(velocity)

	var action := "idle"
	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		action = "attack"
	elif velocity.length() > 5.0:
		action = "move"

	var target_anim := "%s_%s" % [action, _facing_dir]
	if animation_player.has_animation(target_anim) and animation_player.current_animation != target_anim:
		animation_player.play(target_anim)


func _update_facing_from_vector(vec: Vector2) -> void:
	if vec.length_squared() < 1.0 or body_visual == null:
		return

	if absf(vec.y) > absf(vec.x) and vec.y > 0.0:
		if _facing_dir != "south":
			_apply_facing("south")
		body_visual.scale.x = 1.0
	else:
		if _facing_dir != "east":
			_apply_facing("east")
		if absf(vec.x) > 1.0:
			body_visual.scale.x = -1.0 if vec.x < 0.0 else 1.0


func _apply_facing(dir_name: String) -> void:
	_facing_dir = dir_name
	if east_visual != null:
		east_visual.visible = (dir_name == "east")
	if south_visual != null:
		south_visual.visible = (dir_name == "south")


func _try_start_special_attack(dist: float, to_target: Vector2, has_los: bool, _effective_attack_range: float) -> bool:
	if _special_cooldown > 0.0:
		return false
	var dir: Vector2 = to_target.normalized() if to_target != Vector2.ZERO else Vector2.RIGHT

	# Close-range safety reaction: telegraphed Wing Shockwave Slam
	if dist <= 62.0:
		_pending_ranged = false
		_special_action = &"dragon_wing_slam"
		_enter_windup(dir, 0.82)
		return true

	# Cycle through signature boss mechanics: Breath Cone -> Skyfall Meteors -> Blazing Dive Charge
	var chosen: int = _boss_pattern_index % 3
	_boss_pattern_index += 1

	if chosen == 0 and dist <= 145.0 and has_los:
		_pending_ranged = false
		_special_action = &"dragon_breath"
		_enter_windup(dir, 0.85)
		return true
	if chosen == 1 and dist <= 190.0:
		_pending_ranged = false
		_special_action = &"dragon_meteors"
		_prepare_meteor_targets()
		_enter_windup(dir, 1.05)
		return true
	if dist >= 65.0 and dist <= 160.0 and has_los:
		_pending_ranged = false
		_special_action = &"dragon_charge"
		_enter_windup(dir, 0.88)
		return true

	# Fallback to Meteors if line-of-sight is blocked for cone/charge
	if dist <= 190.0:
		_pending_ranged = false
		_special_action = &"dragon_meteors"
		_prepare_meteor_targets()
		_enter_windup(dir, 1.05)
		return true
	return false


func _setup_windup_telegraph(dur: float) -> void:
	if not is_instance_valid(_telegraph):
		return
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.FIRE
	match _special_action:
		&"dragon_breath":
			_telegraph.show_cone(_attack_dir, 134.0, 0.58, dur, elem)
		&"dragon_wing_slam":
			_telegraph.show_aoe(74.0, dur, elem)
		&"dragon_charge":
			_telegraph.show_charge_lane(_attack_dir, 142.0, 18.0, dur, elem)
		&"dragon_meteors":
			# Ground target circles were spawned at target positions via _prepare_meteor_targets().
			_telegraph.hide_telegraph()
		_:
			# Normal basic fireball has no floor line in real gameplay (F9 dev toggle only).
			_telegraph.show_line(_attack_dir, ranged_attack_range * 0.82, dur, elem, true)


func _enter_attack() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	_state = AttackState.ATTACK
	_has_hit_player = false
	_ranged_fired = false
	_charge_hit_player = false
	_charge_trail_timer = 0.0

	match _special_action:
		&"dragon_breath":
			_state_timer = 0.24
			_fire_breath_cone()
			_shake_boss_camera(1.8, 0.18)
		&"dragon_meteors":
			_state_timer = 0.22
			_detonate_meteors()
			_shake_boss_camera(2.5, 0.22)
		&"dragon_wing_slam":
			_state_timer = 0.20
			_trigger_elemental_burst(74.0, maxi(16, int(roundf(float(projectile_damage) * 1.65))))
			_shake_boss_camera(2.4, 0.22)
		&"dragon_charge":
			_state_timer = 0.48
		_:
			var v_count: int = int(_rarity_profile.get("volley_count", 1))
			_state_timer = 0.10 + float(maxi(0, v_count - 1)) * 0.14

	if is_instance_valid(visual):
		visual.modulate = _base_color


func _step_attack(delta: float) -> Vector2:
	if _special_action == &"dragon_charge":
		_charge_trail_timer -= delta
		if _charge_trail_timer <= 0.0:
			_charge_trail_timer = 0.06
			_spawn_charge_ember()
		if not _charge_hit_player and _has_living_target():
			if global_position.distance_to(_target.global_position) <= 28.0:
				_charge_hit_player = true
				var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.FIRE
				var push_dir: Vector2 = (_target.global_position - global_position).normalized()
				var packet := DamagePacket.create_elemental(elem, maxi(14, int(roundf(float(projectile_damage) * 1.5))), push_dir, 1.5, self)
				if elemental_profile != null and elemental_profile.innate_proc != null:
					packet.add_proc(elemental_profile.innate_proc)
				if _target.has_method("take_damage_packet"):
					_target.take_damage_packet(packet)
				_shake_boss_camera(2.0, 0.16)
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_attack_state()
		return _attack_dir * 265.0

	if _special_action != &"":
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_attack_state()
		return Vector2.ZERO

	return super._step_attack(delta)


func _finish_attack_state() -> void:
	match _special_action:
		&"dragon_breath":
			_special_cooldown = 3.6
			_special_action = &""
			_enter_cooldown(1.05)
		&"dragon_meteors":
			_clear_meteor_zones()
			_special_cooldown = 4.2
			_special_action = &""
			_enter_cooldown(1.10)
		&"dragon_wing_slam":
			_special_cooldown = 4.0
			_special_action = &""
			_enter_cooldown(1.15)
		&"dragon_charge":
			_special_cooldown = 4.2
			_special_action = &""
			_enter_cooldown(1.20)
		_:
			super._finish_attack_state()


func _fire_ranged_attack(base_dir: Vector2 = Vector2.ZERO) -> void:
	var dir: Vector2 = base_dir if base_dir != Vector2.ZERO else _attack_dir
	if _has_living_target() and dir == Vector2.ZERO:
		dir = EnemyArchetypeAI.compute_aim_direction(global_position, _target, projectile_speed, 0.45)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	_spawn_dragon_fireball(dir, projectile_speed, projectile_damage)


func _fire_breath_cone() -> void:
	var base_dir: Vector2 = _attack_dir if _attack_dir != Vector2.ZERO else Vector2.RIGHT
	var fan_angles: Array[float] = [-0.46, -0.23, 0.0, 0.23, 0.46]
	for ang in fan_angles:
		_spawn_dragon_fireball(base_dir.rotated(ang), projectile_speed * 0.92, maxi(10, int(roundf(float(projectile_damage) * 0.95))))


func _spawn_dragon_fireball(dir: Vector2, spd: float, dmg: int) -> void:
	var proj := DragonProjectileScene.instantiate()
	var spawn_offset := Vector2(0.0, 4.0) if _facing_dir == "south" else Vector2(14.0 * body_visual.scale.x, -6.0)
	proj.global_position = global_position + spawn_offset
	proj.direction = dir.normalized()
	proj.speed = spd
	proj.damage = dmg
	var parent := get_parent()
	if is_instance_valid(parent):
		parent.add_child(proj)
	elif get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(proj)


func _prepare_meteor_targets() -> void:
	_clear_meteor_zones()
	if not _has_living_target():
		return
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.FIRE
	var p_pos: Vector2 = _target.global_position
	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(44.0, -18.0).rotated(randf() * TAU),
		Vector2(-46.0, 22.0).rotated(randf() * 0.8),
	]
	for off in offsets:
		var drop_pos: Vector2 = p_pos + off
		if _nav_grid != null and _nav_grid.has_method("is_local_pos_walkable"):
			var origin: Vector2 = _get_room_origin()
			if not bool(_nav_grid.call("is_local_pos_walkable", drop_pos - origin, true)):
				drop_pos = p_pos
		_pending_meteor_positions.append(drop_pos)
		var zone := AttackTelegraph.spawn_ground_target(parent_node, drop_pos, 32.0, 1.05, elem)
		if is_instance_valid(zone):
			_pending_meteor_telegraphs.append(zone)


func _detonate_meteors() -> void:
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.FIRE
	var col: Color = ElementType.get_color(elem)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var meteor_dmg: int = maxi(14, int(roundf(float(projectile_damage) * 1.45)))
	var hit_player_this_volley: bool = false

	for pos in _pending_meteor_positions:
		var blast := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(18):
			var a: float = (float(i) / 18.0) * TAU
			pts.append(Vector2(cos(a) * 32.0, sin(a) * 32.0))
		blast.polygon = pts
		blast.color = Color(col.r, col.g, col.b, 0.55)
		blast.global_position = pos
		blast.scale = Vector2(0.25, 0.25)
		parent_node.add_child(blast)
		var bid: int = blast.get_instance_id()
		var tw := blast.create_tween()
		tw.tween_property(blast, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(blast, "modulate:a", 0.0, 0.28)
		tw.tween_callback(func() -> void:
			var n := instance_from_id(bid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)

		if not hit_player_this_volley and _has_living_target() and pos.distance_to(_target.global_position) <= 34.0:
			hit_player_this_volley = true
			var push_dir: Vector2 = (_target.global_position - pos).normalized()
			if push_dir == Vector2.ZERO:
				push_dir = _attack_dir
			var packet := DamagePacket.create_elemental(elem, meteor_dmg, push_dir, 1.35, self)
			if elemental_profile != null and elemental_profile.innate_proc != null:
				packet.add_proc(elemental_profile.innate_proc)
			if _target.has_method("take_damage_packet"):
				_target.take_damage_packet(packet)

	_clear_meteor_zones()


func _spawn_charge_ember() -> void:
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var puff := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU
		pts.append(Vector2(cos(a) * 8.0, sin(a) * 8.0))
	puff.polygon = pts
	puff.color = Color(1.0, 0.45, 0.16, 0.6)
	puff.global_position = global_position
	parent_node.add_child(puff)
	var pid: int = puff.get_instance_id()
	var tw := puff.create_tween()
	tw.tween_property(puff, "scale", Vector2(1.4, 1.4), 0.22)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.24)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(pid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _clear_meteor_zones() -> void:
	for tele in _pending_meteor_telegraphs:
		if is_instance_valid(tele):
			tele.queue_free()
	_pending_meteor_telegraphs.clear()
	_pending_meteor_positions.clear()


func _exit_combat_to_return() -> void:
	_clear_meteor_zones()
	super._exit_combat_to_return()


func _handle_death() -> void:
	_clear_meteor_zones()
	super._handle_death()
