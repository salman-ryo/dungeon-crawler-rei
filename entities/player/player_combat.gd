## Manages player melee attacks, combo cadence, hitbox detection, slash effect, and back-sheathed weapon pose.

const WeaponDataScript = preload("res://items/weapon_data.gd")
const AttackStep = preload("res://items/attack_step_data.gd")
const ElementType = preload("res://combat/element_type.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const WeaponElementVfx = preload("res://combat/vfx/weapon_element_vfx.gd")

const ATTACK_BUFFER_WINDOW: float = 0.14
const CHARGE_THRESHOLD: float = 0.42

var _owner: Node2D
var _sprite: AnimatedSprite2D
var _melee_pivot: Node2D
var _melee_hitbox: Area2D
var _melee_shape: CollisionShape2D
var _melee_visual: AnimatedSprite2D
var _weapon_marker: Marker2D
var _weapon_sprite: Sprite2D
var _weapon_element_vfx: WeaponElementVfx = null
var _default_weapon_texture: Texture2D
var _default_region_enabled: bool = false
var _default_region_rect: Rect2 = Rect2()
var _default_weapon_scale: Vector2 = Vector2(0.3, 0.3)
var _default_weapon_pos: Vector2 = Vector2(10.0, 0.0)
var _default_weapon_rot: float = 0.7853982
var _default_hitbox_x: float = 20.0
var _default_sprite_y: float = -14.0
var _default_pivot_y: float = -14.0

var _current_weapon: WeaponDataScript = null
var _unarmed_combo: Array[AttackStep] = []

var _is_attacking: bool = false
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _attack_duration: float = 0.16
var _attack_damage: int = 1
var _swing_arc: float = 2.7
var _attack_facing: Vector2 = Vector2.RIGHT
var _hit_targets: Array[Node] = []

var _combo_index: int = 0
var _combo_reset_timer: float = 0.0
var _attack_buffer_timer: float = 0.0
var _active_motion: AttackStep.MotionType = AttackStep.MotionType.SLASH_CW
var _active_thrust_distance: float = 14.0
var _active_knockback_mult: float = 1.0
var _lunge_velocity: Vector2 = Vector2.ZERO
var _lunge_timer: float = 0.0

var _is_charging: bool = false
var _charge_time: float = 0.0
var _charge_ready: bool = false
var _active_armor_shred: float = 0.0
var _active_bonus_crit: float = 0.0
var _active_jump_height: float = 24.0
var _active_slam_radius: float = 52.0
var _slam_impacted: bool = false
var _rod_hidden_for_fishing: bool = false


func setup(
	owner_node: Node2D,
	sprite: AnimatedSprite2D,
	melee_pivot: Node2D,
	melee_hitbox: Area2D,
	melee_shape: CollisionShape2D,
	melee_visual: AnimatedSprite2D,
	weapon_marker: Marker2D,
	weapon_sprite: Sprite2D
) -> void:
	_owner = owner_node
	_sprite = sprite
	_melee_pivot = melee_pivot
	_melee_hitbox = melee_hitbox
	_melee_shape = melee_shape
	_melee_visual = melee_visual
	_weapon_marker = weapon_marker
	_weapon_sprite = weapon_sprite
	_default_weapon_texture = _weapon_sprite.texture
	_default_region_enabled = _weapon_sprite.region_enabled
	_default_region_rect = _weapon_sprite.region_rect
	_default_weapon_scale = _weapon_sprite.scale
	_default_weapon_pos = _weapon_sprite.position
	_default_weapon_rot = _weapon_sprite.rotation
	_default_hitbox_x = _melee_hitbox.position.x
	_default_sprite_y = _sprite.position.y
	_default_pivot_y = _melee_pivot.position.y
	_unarmed_combo = WeaponDataScript.build_unarmed_combo()

	_melee_hitbox.monitoring = false
	_melee_shape.disabled = true
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = false
	_weapon_element_vfx = WeaponElementVfx.new()
	_weapon_element_vfx.name = "WeaponElementVfx"
	_weapon_sprite.add_child(_weapon_element_vfx)
	_weapon_element_vfx.bind_weapon_sprite(_weapon_sprite)
	_melee_hitbox.body_entered.connect(_on_hitbox_body_entered)
	_melee_hitbox.area_entered.connect(_on_hitbox_area_entered)


func set_weapon(weapon: WeaponDataScript) -> void:
	_current_weapon = weapon
	reset_combo()
	if is_instance_valid(_melee_hitbox):
		_melee_hitbox.position.x = 13.0 if _is_unarmed() else _default_hitbox_x
	if _weapon_sprite == null:
		return
	if _is_unarmed():
		_weapon_sprite.visible = false
		if is_instance_valid(_weapon_element_vfx):
			_weapon_element_vfx.configure(ElementType.Element.PHYSICAL, 0)
		return

	_weapon_sprite.visible = true
	if weapon.weapon_type == WeaponDataScript.WeaponType.FISHING_ROD:
		var rod_icon := weapon.get_display_icon()
		_weapon_sprite.texture = rod_icon
		_weapon_sprite.region_enabled = false
		_weapon_sprite.scale = Vector2(1.0, 1.0)
		_weapon_sprite.position = Vector2.ZERO
		_weapon_sprite.rotation = 0.0
		_weapon_sprite.visible = (rod_icon != null and not _rod_hidden_for_fishing)
		if is_instance_valid(_weapon_element_vfx):
			_weapon_element_vfx.configure(ElementType.Element.PHYSICAL, 0)
		return
	_weapon_sprite.scale = _default_weapon_scale
	_weapon_sprite.position = _default_weapon_pos
	_weapon_sprite.rotation = _default_weapon_rot
	_weapon_sprite.flip_h = false
	if weapon.weapon_texture != null:
		_weapon_sprite.texture = weapon.weapon_texture
		if weapon.weapon_region_rect.size != Vector2.ZERO:
			_weapon_sprite.region_enabled = true
			_weapon_sprite.region_rect = weapon.weapon_region_rect
		else:
			_weapon_sprite.region_enabled = false
	else:
		_weapon_sprite.texture = _default_weapon_texture
		_weapon_sprite.region_enabled = _default_region_enabled
		_weapon_sprite.region_rect = _default_region_rect
	if is_instance_valid(_weapon_element_vfx):
		_weapon_element_vfx.configure(weapon.get_display_element(), weapon.get_vfx_tier())


func can_attack() -> bool:
	return not _is_attacking and _attack_cooldown_timer <= 0.0


func is_attacking() -> bool:
	return _is_attacking


func is_lunging() -> bool:
	return _lunge_timer > 0.0


func get_lunge_velocity() -> Vector2:
	return _lunge_velocity if _lunge_timer > 0.0 else Vector2.ZERO


func reset_combo() -> void:
	_combo_index = 0
	_combo_reset_timer = 0.0
	_attack_buffer_timer = 0.0


func begin_charge() -> void:
	_is_charging = true
	_charge_time = 0.0
	_charge_ready = false


func update_charge(delta: float) -> void:
	if not _is_charging:
		return
	if can_attack():
		_charge_time += delta
		if not _charge_ready and _charge_time >= CHARGE_THRESHOLD:
			_charge_ready = true
			if is_instance_valid(_sprite):
				_sprite.modulate = Color(1.6, 1.45, 0.75, 1.0)
			AudioManager.play_sfx(&"level_up", {"pitch_min": 1.35, "pitch_max": 1.45, "volume_db": -10.0})


func release_charge(facing_dir: Vector2, base_damage: int, attack_speed: float = 1.0) -> void:
	if not _is_charging:
		return
	var was_ready: bool = _charge_ready
	_is_charging = false
	_charge_time = 0.0
	_charge_ready = false
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE

	if was_ready and can_attack():
		_execute_charge_slash(facing_dir, base_damage, attack_speed)
	else:
		request_attack(facing_dir, base_damage, attack_speed)


func _execute_charge_slash(facing_dir: Vector2, base_damage: int, attack_speed: float) -> void:
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	var rank: int = skills.get_rank(&"charge_slash") if is_instance_valid(skills) else 1
	var mult: float = 1.8 if rank <= 1 else 2.4
	var shred: float = 0.40 if rank <= 1 else 0.70
	var dmg: int = maxi(2, int(roundf(float(base_damage) * mult)))

	_active_motion = AttackStep.MotionType.SLASH_CW
	_active_knockback_mult = 2.0
	_active_armor_shred = shred
	_active_bonus_crit = 0.15 * float(rank)
	_lunge_velocity = facing_dir.normalized() * 140.0
	_lunge_timer = 0.10
	var speed_mult: float = maxf(0.1, attack_speed)
	_begin_strike(facing_dir, 0.24 / speed_mult, 0.34 / speed_mult, dmg, 3.1)
	AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.72, "pitch_max": 0.82})


func trigger_final_blow_chain(skill_id: StringName, facing_dir: Vector2, base_damage: int, attack_speed: float = 1.0) -> void:
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	var rank: int = skills.get_rank(skill_id) if is_instance_valid(skills) else 0
	if rank <= 0:
		return
	var mult: float = 1.6 + float(rank - 1) * 0.35
	var dmg: int = maxi(2, int(roundf(float(base_damage) * mult)))
	_active_motion = AttackStep.MotionType.THRUST if skill_id == &"sword_final_blow" else AttackStep.MotionType.SLASH_CW
	_active_thrust_distance = 18.0
	_active_knockback_mult = 1.6
	_active_armor_shred = 0.25
	_active_bonus_crit = 0.10 * float(rank)
	_lunge_velocity = facing_dir.normalized() * 180.0
	_lunge_timer = 0.10
	var speed_mult: float = maxf(0.1, attack_speed)
	_begin_strike(facing_dir, 0.18 / speed_mult, 0.22 / speed_mult, dmg, 2.8)


func request_attack(facing_dir: Vector2, base_damage: int, attack_speed: float = 1.0) -> void:
	if can_attack():
		_attack_buffer_timer = 0.0
		_start_next_step(facing_dir, base_damage, attack_speed)
	else:
		_attack_buffer_timer = ATTACK_BUFFER_WINDOW


func update(delta: float, facing_dir: Vector2, base_damage: int = 1, attack_speed: float = 1.0) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)

	if _attack_buffer_timer > 0.0:
		_attack_buffer_timer = maxf(0.0, _attack_buffer_timer - delta)

	if _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - delta)
		if _lunge_timer <= 0.0:
			_lunge_velocity = Vector2.ZERO

	if _is_attacking:
		_attack_timer -= delta
		var t: float = clampf(1.0 - (_attack_timer / maxf(_attack_duration, 0.001)), 0.0, 1.0)
		var eased_t: float = 1.0 - pow(1.0 - t, 3.0)
		if _active_motion == AttackStep.MotionType.JUMP_SLAM:
			var jump_arc: float = sin(t * PI)
			_sprite.position.y = _default_sprite_y - _active_jump_height * jump_arc
			_melee_pivot.position.y = _default_pivot_y - _active_jump_height * jump_arc
			_weapon_marker.position = Vector2(6.0, 0.0)
			_weapon_marker.rotation = lerpf(-PI * 0.85, PI * 0.28, eased_t)
			if t >= 0.85 and not _slam_impacted:
				_trigger_slam_impact()
		elif _active_motion == AttackStep.MotionType.THRUST:
			var poke_t: float = sin(t * PI)
			_weapon_marker.position = Vector2(6.0 + _active_thrust_distance * poke_t, 0.0)
			_weapon_marker.rotation = 0.0
		else:
			var half_arc: float = _swing_arc * 0.5
			if _active_motion == AttackStep.MotionType.SLASH_CCW:
				_weapon_marker.rotation = lerpf(half_arc, -half_arc, eased_t)
			else:
				_weapon_marker.rotation = lerpf(-half_arc, half_arc, eased_t)

		if _attack_timer <= 0.0:
			_end_attack(facing_dir)
	else:
		if _combo_reset_timer > 0.0:
			_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
			if _combo_reset_timer <= 0.0:
				_combo_index = 0

		sheathe(facing_dir)
		if _attack_buffer_timer > 0.0 and can_attack():
			_attack_buffer_timer = 0.0
			_start_next_step(facing_dir, base_damage, attack_speed)


func _start_next_step(facing_dir: Vector2, base_damage: int, attack_speed: float) -> void:
	var steps: Array[AttackStep] = _get_active_combo_steps()
	if _combo_index >= steps.size():
		_combo_index = 0

	var step: AttackStep = steps[_combo_index]
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	var prof_dmg_mult: float = 1.0
	var prof_aspd_bonus: float = 0.0
	var final_blow_mult: float = 1.0

	if is_instance_valid(skills) and _current_weapon != null:
		match _current_weapon.weapon_type:
			WeaponDataScript.WeaponType.SWORD, WeaponDataScript.WeaponType.GREATSWORD:
				var sw_rank: int = skills.get_rank(&"sword_proficiency")
				if sw_rank > 0:
					prof_dmg_mult += [0.0, 0.10, 0.20, 0.32][mini(sw_rank, 3)]
					prof_aspd_bonus += 0.06 * float(sw_rank)
				var sw_fb: int = skills.get_rank(&"sword_final_blow")
				if sw_fb > 0 and randf() < (0.06 + 0.09 * float(sw_fb)):
					final_blow_mult = 1.45 + 0.35 * float(sw_fb)
			WeaponDataScript.WeaponType.AXE:
				var ax_rank: int = skills.get_rank(&"axe_proficiency")
				if ax_rank > 0:
					prof_dmg_mult += [0.0, 0.12, 0.24, 0.38][mini(ax_rank, 3)]
					prof_aspd_bonus += 0.05 * float(ax_rank)
				var ax_fb: int = skills.get_rank(&"axe_final_blow")
				if ax_fb > 0 and randf() < (0.06 + 0.09 * float(ax_fb)):
					final_blow_mult = 1.60 + 0.40 * float(ax_fb)
			WeaponDataScript.WeaponType.FALCHION:
				var fl_rank: int = skills.get_rank(&"falchion_proficiency")
				if fl_rank > 0:
					prof_dmg_mult += [0.0, 0.10, 0.20, 0.30][mini(fl_rank, 3)]
					prof_aspd_bonus += 0.08 * float(fl_rank)
				var fl_fb: int = skills.get_rank(&"falchion_final_blow")
				if fl_fb > 0 and randf() < (0.08 + 0.10 * float(fl_fb)):
					final_blow_mult = 1.50 + 0.30 * float(fl_fb)

		if skills.is_weapon_requirement_met(&"cross_slash"):
			var cs_rank: int = skills.get_rank(&"cross_slash")
			if cs_rank > 0 and randf() < (0.10 + 0.10 * float(cs_rank)):
				final_blow_mult = maxf(final_blow_mult, 1.2 + 0.4 * float(cs_rank))

	var speed_mult: float = maxf(0.1, attack_speed + prof_aspd_bonus)
	var step_duration: float = step.duration / speed_mult
	var step_recovery: float = step.recovery_delay / speed_mult

	_active_motion = step.motion_type
	_active_thrust_distance = step.thrust_distance
	_active_knockback_mult = step.knockback_multiplier
	_active_jump_height = step.jump_height
	_active_slam_radius = step.slam_radius
	_active_armor_shred = 0.0
	_active_bonus_crit = 0.0

	var step_damage: int = maxi(1, int(roundf(float(base_damage) * step.damage_multiplier * prof_dmg_mult * final_blow_mult)))
	_combo_reset_timer = step_duration + step_recovery + step.combo_window
	_combo_index = (_combo_index + 1) % steps.size()

	if step.lunge_speed > 0.0 and step.lunge_duration > 0.0:
		_lunge_velocity = facing_dir.normalized() * step.lunge_speed
		_lunge_timer = step.lunge_duration
	else:
		_lunge_velocity = Vector2.ZERO
		_lunge_timer = 0.0

	_begin_strike(facing_dir, step_duration, step_duration + step_recovery, step_damage, step.swing_arc)


func _is_unarmed() -> bool:
	return _current_weapon == null or _current_weapon.weapon_type == WeaponDataScript.WeaponType.UNARMED


func _get_active_combo_steps() -> Array[AttackStep]:
	if _current_weapon != null:
		return _current_weapon.get_combo_steps()
	return _unarmed_combo


func _begin_strike(facing_dir: Vector2, duration: float, cooldown: float, damage: int, swing_arc: float) -> void:
	_is_attacking = true
	_attack_duration = duration
	_attack_timer = duration
	_attack_cooldown_timer = cooldown
	_attack_damage = damage
	_swing_arc = swing_arc
	_attack_facing = facing_dir
	_slam_impacted = false
	_hit_targets.clear()

	_melee_pivot.rotation = facing_dir.angle()
	if _active_motion == AttackStep.MotionType.JUMP_SLAM:
		_weapon_marker.position = Vector2(6.0, 0.0)
		_weapon_marker.rotation = -PI * 0.85
	elif _active_motion == AttackStep.MotionType.THRUST:
		_weapon_marker.position = Vector2(6.0, 0.0)
		_weapon_marker.rotation = 0.0
	else:
		_weapon_marker.position = Vector2(6.0, -3.0 if absf(_melee_pivot.rotation) > PI * 0.5 else 3.0)
		var half_arc: float = _swing_arc * 0.5
		_weapon_marker.rotation = half_arc if _active_motion == AttackStep.MotionType.SLASH_CCW else -half_arc
	_update_melee_order(facing_dir)

	var is_jump_slam: bool = (_active_motion == AttackStep.MotionType.JUMP_SLAM)
	_melee_shape.disabled = is_jump_slam
	_melee_hitbox.monitoring = not is_jump_slam
	var unarmed: bool = _is_unarmed()
	_weapon_sprite.visible = not unarmed
	if unarmed:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.3, "pitch_max": 1.45, "volume_db": -6.0})
		_melee_visual.visible = false
		_melee_visual.stop()
		_spawn_fist_vfx(facing_dir)
	elif is_jump_slam:
		AudioManager.play_sfx(&"player_dash", {"pitch_min": 1.15, "pitch_max": 1.28, "volume_db": -6.0})
		_melee_visual.visible = false
		_melee_visual.stop()
	elif _active_motion == AttackStep.MotionType.THRUST:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.85, "pitch_max": 0.95})
		_melee_visual.visible = false
		_melee_visual.stop()
	else:
		AudioManager.play_sfx(&"sword_swing")
		_melee_visual.flip_v = (_active_motion == AttackStep.MotionType.SLASH_CCW)
		_melee_visual.modulate = _weapon_element_vfx.get_slash_tint() if is_instance_valid(_weapon_element_vfx) else Color.WHITE
		_melee_visual.visible = true
		if _melee_visual.sprite_frames != null and _melee_visual.sprite_frames.has_animation(&"sword_attack_effect"):
			var frame_count: int = _melee_visual.sprite_frames.get_frame_count(&"sword_attack_effect")
			var fps: float = _melee_visual.sprite_frames.get_animation_speed(&"sword_attack_effect")
			if frame_count > 0 and fps > 0.0 and _attack_duration > 0.0:
				_melee_visual.speed_scale = float(frame_count) / (fps * _attack_duration)
			else:
				_melee_visual.speed_scale = 1.0
			_melee_visual.frame = 0
			_melee_visual.play(&"sword_attack_effect")


func set_rod_hidden_for_fishing(hidden_flag: bool) -> void:
	_rod_hidden_for_fishing = hidden_flag
	if is_instance_valid(_weapon_sprite) and _current_weapon != null and _current_weapon.weapon_type == WeaponDataScript.WeaponType.FISHING_ROD:
		_weapon_sprite.visible = (not hidden_flag and _current_weapon.get_display_icon() != null)


func sheathe(facing_dir: Vector2) -> void:
	_melee_pivot.rotation = 0.0
	if _current_weapon != null and _current_weapon.weapon_type == WeaponDataScript.WeaponType.FISHING_ROD:
		_weapon_sprite.visible = (not _rod_hidden_for_fishing and _current_weapon.get_display_icon() != null)
		_weapon_sprite.scale = Vector2(1.0, 1.0)
		_weapon_sprite.position = Vector2.ZERO
		_weapon_sprite.rotation = 0.0
		if facing_dir.x < -0.1:
			_weapon_sprite.flip_h = true
			_weapon_marker.position = Vector2(-6.0, -4.0)
			_weapon_marker.rotation = 0.0
		else:
			_weapon_sprite.flip_h = false
			_weapon_marker.position = Vector2(6.0, -4.0)
			_weapon_marker.rotation = 0.0
		_update_melee_order(facing_dir)
		return

	if is_instance_valid(_weapon_sprite):
		_weapon_sprite.flip_h = false
	if facing_dir.x < -0.1:
		_weapon_marker.position = Vector2(-7.0, -7.0)
		_weapon_marker.rotation = PI * 0.25
	else:
		_weapon_marker.position = Vector2(7.0, -7.0)
		_weapon_marker.rotation = PI * 0.75
	_update_melee_order(facing_dir)


func cancel_attack(facing_dir: Vector2) -> void:
	_is_attacking = false
	_attack_timer = 0.0
	_lunge_timer = 0.0
	_lunge_velocity = Vector2.ZERO
	_slam_impacted = false
	_restore_jump_offsets()
	reset_combo()
	_hit_targets.clear()
	_melee_hitbox.set_deferred("monitoring", false)
	_melee_shape.set_deferred("disabled", true)
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = not _is_unarmed()
	sheathe(facing_dir)


func on_death() -> void:
	_is_attacking = false
	_lunge_timer = 0.0
	_lunge_velocity = Vector2.ZERO
	_slam_impacted = false
	_restore_jump_offsets()
	reset_combo()
	_melee_hitbox.set_deferred("monitoring", false)
	_melee_shape.set_deferred("disabled", true)
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = false


func _end_attack(facing_dir: Vector2) -> void:
	if _active_motion == AttackStep.MotionType.JUMP_SLAM and not _slam_impacted:
		_trigger_slam_impact()
	_restore_jump_offsets()
	_is_attacking = false
	_melee_hitbox.monitoring = false
	_melee_shape.disabled = true
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = not _is_unarmed()
	sheathe(facing_dir)
	_hit_targets.clear()


func _restore_jump_offsets() -> void:
	if is_instance_valid(_sprite):
		_sprite.position.y = _default_sprite_y
	if is_instance_valid(_melee_pivot):
		_melee_pivot.position.y = _default_pivot_y


func _trigger_slam_impact() -> void:
	_slam_impacted = true
	_restore_jump_offsets()
	if not is_instance_valid(_owner):
		return

	var base_packet := _build_melee_packet(Vector2.RIGHT, null)
	var ring := SkillAoeRing.new()
	ring.global_position = _owner.global_position
	ring.source_node = _owner
	ring.crit_chance = base_packet.crit_chance
	var ring_dmg: int = _attack_damage
	if _current_weapon != null:
		ring.element = _current_weapon.attack_element
		ring.status_procs = _current_weapon.on_hit_procs.duplicate()
		if _current_weapon.attack_element != ElementType.Element.PHYSICAL:
			ring_dmg += _current_weapon.elemental_bonus_damage
	ring.setup(ring_dmg, _active_slam_radius, 0.26, Color(1.0, 0.72, 0.30, 1.0), _active_knockback_mult)

	var parent_node := _owner.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(ring)
	else:
		_owner.add_child(ring)

	AudioManager.play_sfx(&"sword_enemy_hit", {"pitch_min": 0.62, "pitch_max": 0.74, "volume_db": -10.0})
	var camera := _owner.get_viewport().get_camera_2d() if _owner.get_viewport() != null else null
	if camera != null:
		HitFeedback.shake_camera_rumble(_owner.get_tree(), camera, 3.0, 0.18, 4)


func _spawn_fist_vfx(facing_dir: Vector2) -> void:
	if not is_instance_valid(_owner):
		return
	var dir: Vector2 = facing_dir.normalized() if facing_dir != Vector2.ZERO else Vector2.RIGHT
	var puff := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(10):
		var a: float = (float(i) / 10.0) * TAU
		pts.append(Vector2(cos(a) * 5.0, sin(a) * 4.0))
	puff.polygon = pts
	puff.color = Color(1.0, 0.94, 0.82, 0.85)
	puff.z_index = 2
	puff.global_position = _owner.global_position + Vector2(0, -12) + dir * 13.0
	puff.rotation = dir.angle()
	var parent_node := _owner.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(puff)
	else:
		_owner.add_child(puff)
	var puff_id: int = puff.get_instance_id()
	var tween := puff.create_tween()
	tween.tween_property(puff, "scale", Vector2(1.5, 1.5), 0.11)
	tween.parallel().tween_property(puff, "modulate:a", 0.0, 0.11)
	tween.tween_callback(func() -> void:
		var node := instance_from_id(puff_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


func _update_melee_order(facing_dir: Vector2) -> void:
	var melee_behind: bool
	if _is_attacking:
		melee_behind = facing_dir.y < 0.0
	else:
		var facing_up: bool = absf(facing_dir.y) > absf(facing_dir.x) and facing_dir.y < 0.0
		melee_behind = not facing_up

	if melee_behind:
		if _melee_pivot.get_index() > _sprite.get_index():
			_owner.move_child(_melee_pivot, _sprite.get_index())
	else:
		if _sprite.get_index() > _melee_pivot.get_index():
			_owner.move_child(_sprite, _melee_pivot.get_index())


func _on_hitbox_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _on_hitbox_area_entered(area: Area2D) -> void:
	_try_hit_target(area)


func _try_hit_target(target: Node) -> void:
	var damage_target: Node = target if target.has_method("take_damage") else target.get_parent()
	if damage_target == null or damage_target == _owner or damage_target in _hit_targets:
		return
	if damage_target.has_method("take_damage"):
		_hit_targets.append(damage_target)
		AudioManager.play_sfx(&"sword_enemy_hit")
		var knockback_dir: Vector2 = _attack_facing
		if damage_target is Node2D:
			var delta_pos: Vector2 = (damage_target as Node2D).global_position - _owner.global_position
			if delta_pos != Vector2.ZERO:
				knockback_dir = delta_pos.normalized()
		if damage_target.has_method("take_damage_packet"):
			var packet := _build_melee_packet(knockback_dir, damage_target)
			damage_target.take_damage_packet(packet)
		elif _active_knockback_mult != 1.0:
			damage_target.take_damage(_attack_damage, knockback_dir, _active_knockback_mult)
		else:
			damage_target.take_damage(_attack_damage, knockback_dir)

		var skills = _owner.get("skills") if is_instance_valid(_owner) else null
		if is_instance_valid(skills):
			var bf_rank: int = skills.get_rank(&"battle_frenzy")
			if bf_rank > 0 and randf() < (0.06 + 0.12 * float(bf_rank)):
				skills.apply_buff(&"battle_frenzy", 3.0 + float(bf_rank), {
					"aspd_pct": 0.10 + 0.10 * float(bf_rank),
					"atk_pct": 0.05 + 0.10 * float(bf_rank),
				})


func _build_melee_packet(knockback_dir: Vector2, target_node: Node = null) -> DamagePacket:
	var dmg: int = _attack_damage
	var bonus_crit: float = _active_bonus_crit
	var shred: float = _active_armor_shred

	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	if is_instance_valid(skills):
		var asn_rank: int = skills.get_rank(&"assassin")
		if asn_rank > 0 and is_instance_valid(target_node):
			var t_facing = target_node.get("facing_dir")
			if t_facing is Vector2 and (t_facing as Vector2) != Vector2.ZERO:
				if _attack_facing.dot((t_facing as Vector2).normalized()) > 0.25:
					dmg = int(roundf(float(dmg) * (1.0 + [0.0, 0.35, 0.60, 0.90][mini(asn_rank, 3)])))
					bonus_crit += 0.10 * float(asn_rank)

		if skills.has_buff(&"divine_blessing"):
			var db_data: Dictionary = skills.get_buff_data(&"divine_blessing")
			bonus_crit = 1.0
			shred = maxf(shred, float(db_data.get("armor_shred", 0.30)))

	var packet := DamagePacket.create_physical(dmg, knockback_dir, _active_knockback_mult, _owner)
	packet.armor_shred_pct = shred
	if is_instance_valid(_owner) and _owner.get("stats") != null:
		var owner_stats = _owner.get("stats")
		packet.crit_chance = clampf(owner_stats.get_crit_chance() + bonus_crit, 0.0, 1.0)
		for elem in ElementType.ELEMENTAL_ONLY:
			var bonus_dmg: int = owner_stats.get_elemental_damage(elem)
			if bonus_dmg > 0:
				packet.add_elemental(elem, bonus_dmg)

	if _current_weapon != null:
		if _current_weapon.attack_element != ElementType.Element.PHYSICAL and _current_weapon.elemental_bonus_damage > 0:
			packet.add_elemental(_current_weapon.attack_element, _current_weapon.elemental_bonus_damage)
			packet.primary_element = _current_weapon.attack_element
		for proc in _current_weapon.on_hit_procs:
			packet.add_proc(proc)
	return packet
