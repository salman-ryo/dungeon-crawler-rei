## Manages player melee combat via an Arcuz 2 style Finite State Machine (FSM):
## States: IDLE, MOVE, ATTACK_1, ATTACK_2, ATTACK_3, BLOCK, SKILL, HITSTUN, DEAD.
## Attack sub-phases: STARTUP -> ACTIVE -> RECOVERY with 40% active / recovery input buffering,
## recovery canceling, pure geometric arc/radius hit checks, Shield Block/Parry, and Dual Wield Cross Slash.

const WeaponDataScript = preload("res://items/weapon_data.gd")
const ShieldDataScript = preload("res://items/shield_data.gd")
const AttackStep = preload("res://items/attack_step_data.gd")
const ElementType = preload("res://combat/element_type.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")
const WeaponElementVfx = preload("res://combat/vfx/weapon_element_vfx.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const BackEquipmentRigScript = preload("res://components/back_equipment_rig.gd")
const ElevationComponent = preload("res://components/elevation_component.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")

enum CombatState {
	IDLE,
	MOVE,
	ATTACK_1,
	ATTACK_2,
	ATTACK_3,
	ATTACK_4,
	ATTACK_5,
	BLOCK,
	SKILL,
	HITSTUN,
	DEAD,
}

enum AttackPhase {
	NONE,
	STARTUP,
	ACTIVE,
	RECOVERY,
}

const CHARGE_THRESHOLD: float = 0.42
const DUAL_WIELD_ASPD_MULT: float = 1.25
const DEFAULT_PARRY_WINDOW_SEC: float = 0.150
const DEFAULT_BLOCK_ANGLE_DEG: float = 65.0
const DEFAULT_BLOCK_REDUCTION: float = 0.70

var state: CombatState = CombatState.IDLE
var attack_phase: AttackPhase = AttackPhase.NONE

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
var _default_sprite_scale: Vector2 = Vector2(0.8, 0.8)
var _default_pivot_y: float = -14.0
var _default_visual_pos: Vector2 = Vector2(28.0, 0.0)
var _default_visual_rot: float = 0.0
var _default_visual_scale: Vector2 = Vector2.ONE

var _current_weapon: WeaponDataScript = null
var _unarmed_combo: Array[AttackStep] = []

# Active attack / FSM timers
var _phase_timer: float = 0.0
var _startup_dur: float = 0.10
var _active_dur: float = 0.12
var _recovery_dur: float = 0.16
var _attack_facing: Vector2 = Vector2.RIGHT
var _active_step: AttackStep = null
var _active_weapon_used: WeaponDataScript = null
var _attack_base_dmg: int = 1
var _attack_dmg_mult: float = 1.0
var _attack_armor_mult: float = 1.0
var _attack_kb_mult: float = 1.0
var _attack_arc_deg: float = 110.0
var _attack_radius: float = 52.0
var _attack_hit_stop: float = 0.04
var _attack_shake: float = 0.0
var _attack_stun: float = 0.0
var _attack_bonus_crit: float = 0.0
var _attack_bonus_armor_pen: float = 0.0
var _active_motion: AttackStep.MotionType = AttackStep.MotionType.SLASH_CW
var _swing_arc_rad: float = 2.5

# Multi-hit (Blade Final Blow) tracking
var _multi_hit_remaining: int = 0
var _multi_hit_timer: float = 0.0
var _multi_hit_interval: float = 0.055
var _hit_targets: Array[Node] = []
var _hit_prop_ids: Array[int] = []

# Combo & buffer
var _combo_index: int = 0
var _attack_buffered: bool = false
var _dual_wield_toggle: bool = false

# Lunge / movement override
var _lunge_velocity: Vector2 = Vector2.ZERO
var _lunge_timer: float = 0.0
var _pending_lunge_velocity: Vector2 = Vector2.ZERO
var _pending_lunge_dur: float = 0.0
var _recovery_start_marker_pos: Vector2 = Vector2(6.0, 0.0)
var _recovery_start_marker_rot: float = 0.0

# Block / Parry
var _block_elapsed: float = 0.0
var _shield_visual: Polygon2D = null
var _back_rig: BackEquipmentRigScript = null
var _back_shield_sprite: Sprite2D = null
var _back_offhand_marker: Marker2D = null
var _back_offhand_sprite: Sprite2D = null

# Skill / Hitstun / Super-armor
var _skill_timer: float = 0.0
var _hitstun_timer: float = 0.0
var _super_armor_active: bool = false

# Charge attack
var _is_charging: bool = false
var _charge_time: float = 0.0
var _charge_ready: bool = false

# Slash arc debug/feedback visuals
var _rod_hidden_for_fishing: bool = false
var _slam_impacted: bool = false
var _air_attack_stall_used: bool = false
var _jump_slam_arc_z: float = 0.0
var _pass_through_bodies: Array[PhysicsBody2D] = []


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
	_default_sprite_scale = _sprite.scale
	_default_pivot_y = _melee_pivot.position.y
	_default_visual_pos = _melee_visual.position
	_default_visual_rot = _melee_visual.rotation
	_default_visual_scale = _melee_visual.scale
	_unarmed_combo = WeaponDataScript.build_unarmed_combo()

	# Disable legacy Area2D hitbox; geometric arc/radius checks handle hits cleanly.
	_melee_hitbox.monitoring = false
	_melee_shape.disabled = true
	_melee_visual.visible = false
	_melee_visual.stop()
	_weapon_sprite.visible = false

	_weapon_element_vfx = WeaponElementVfx.new()
	_weapon_element_vfx.name = "WeaponElementVfx"
	_weapon_sprite.add_child(_weapon_element_vfx)
	_weapon_element_vfx.bind_weapon_sprite(_weapon_sprite)

	_create_shield_visual()
	_create_back_offhand_visuals()


func _create_back_offhand_visuals() -> void:
	if not is_instance_valid(_melee_pivot):
		return
	if is_instance_valid(_owner):
		_back_rig = _owner.get_node_or_null("BackEquipmentRig") as BackEquipmentRigScript
		if is_instance_valid(_back_rig):
			_back_rig.set_sword_visible(false) # Active/sheathed sword stays on _melee_pivot for swinging & dual-wield X.
	var insert_idx: int = _weapon_marker.get_index() if is_instance_valid(_weapon_marker) else 0
	if not is_instance_valid(_back_rig) and not is_instance_valid(_back_shield_sprite) and is_instance_valid(_owner):
		var sh := Sprite2D.new()
		sh.name = "BackShieldSprite"
		sh.visible = false
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh.scale = Vector2(1.25, 1.25)
		sh.position = Vector2(0.0, _default_pivot_y + 2.0)
		sh.z_index = 0
		_owner.add_child(sh)
		_back_shield_sprite = sh
	if not is_instance_valid(_back_offhand_marker):
		var mk := Marker2D.new()
		mk.name = "BackOffhandMarker"
		mk.visible = false
		mk.z_index = 0
		_melee_pivot.add_child(mk)
		_melee_pivot.move_child(mk, insert_idx)
		_back_offhand_marker = mk
		var ow := Sprite2D.new()
		ow.name = "BackOffhandWeaponSprite"
		ow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ow.position = _default_weapon_pos
		ow.rotation = _default_weapon_rot
		ow.scale = _default_weapon_scale
		mk.add_child(ow)
		_back_offhand_sprite = ow


func _update_back_offhand_visuals(facing_dir: Vector2) -> void:
	var is_fishing: bool = (_current_weapon != null and _current_weapon.weapon_type == WeaponDataScript.WeaponType.FISHING_ROD)
	var show_shield_back: bool = (state != CombatState.BLOCK and state != CombatState.DEAD) and not is_fishing
	var show_offhand_back: bool = (state == CombatState.IDLE or state == CombatState.MOVE) and not is_fishing

	if _has_shield_equipped() and show_shield_back:
		if is_instance_valid(_back_offhand_marker):
			_back_offhand_marker.visible = false
		var sh_data := _get_equipped_shield()
		var sh_tex: Texture2D = sh_data.get_display_icon() if sh_data != null else null
		if is_instance_valid(_back_rig):
			_back_rig.set_shield_texture(sh_tex)
			_back_rig.set_shield_visible(sh_tex != null)
			_back_rig.update_facing(facing_dir)
		elif is_instance_valid(_back_shield_sprite):
			if sh_tex != null:
				_back_shield_sprite.texture = sh_tex
				_back_shield_sprite.region_enabled = false
				_back_shield_sprite.position = Vector2(0.0, _default_pivot_y + 2.0)
				_back_shield_sprite.rotation = 0.0
				_back_shield_sprite.scale = Vector2(1.25, 1.25)
				var facing_up: bool = absf(facing_dir.y) > absf(facing_dir.x) and facing_dir.y < 0.0
				_back_shield_sprite.z_index = 1 if facing_up else -1
				_back_shield_sprite.visible = true
			else:
				_back_shield_sprite.visible = false
	elif _is_dual_wielding() and show_offhand_back:
		if is_instance_valid(_back_rig):
			_back_rig.set_shield_texture(null)
			_back_rig.set_shield_visible(false)
		if is_instance_valid(_back_shield_sprite):
			_back_shield_sprite.visible = false
		if is_instance_valid(_back_offhand_marker) and is_instance_valid(_back_offhand_sprite):
			var off_w := _get_offhand_weapon()
			if off_w != null:
				_back_offhand_sprite.texture = off_w.weapon_texture if off_w.weapon_texture != null else _default_weapon_texture
				if off_w.weapon_texture != null and off_w.weapon_region_rect.size != Vector2.ZERO:
					_back_offhand_sprite.region_enabled = true
					_back_offhand_sprite.region_rect = off_w.weapon_region_rect
				else:
					_back_offhand_sprite.region_enabled = false
				_back_offhand_sprite.position = _default_weapon_pos
				_back_offhand_sprite.rotation = _default_weapon_rot
				_back_offhand_sprite.scale = _default_weapon_scale
				# Exact mirrored Marker2D opposite to main-hand weapon so both form a symmetric X on the back.
				if facing_dir.x < -0.1:
					_back_offhand_marker.position = Vector2(7.0, -7.0)
					_back_offhand_marker.rotation = PI * 0.75
				else:
					_back_offhand_marker.position = Vector2(-7.0, -7.0)
					_back_offhand_marker.rotation = PI * 0.25
				_back_offhand_marker.visible = true
			else:
				_back_offhand_marker.visible = false
	else:
		if is_instance_valid(_back_rig):
			_back_rig.set_shield_visible(false)
		if is_instance_valid(_back_shield_sprite):
			_back_shield_sprite.visible = false
		if is_instance_valid(_back_offhand_marker):
			_back_offhand_marker.visible = false


func _create_shield_visual() -> void:
	if not is_instance_valid(_owner) or is_instance_valid(_shield_visual):
		return
	var poly := Polygon2D.new()
	poly.name = "ShieldBlockVisual"
	# Body-width frontal shield silhouette (~20px tall, ~8px thick).
	poly.polygon = PackedVector2Array([
		Vector2(8, -11), Vector2(16, -8), Vector2(17, 0), Vector2(16, 8), Vector2(8, 11), Vector2(5, 0)
	])
	poly.color = Color(0.68, 0.78, 0.94, 0.92)
	poly.visible = false
	poly.z_index = 4
	_owner.add_child(poly)
	_shield_visual = poly


func set_weapon(weapon: WeaponDataScript) -> void:
	_current_weapon = weapon
	reset_combo()
	_apply_weapon_visual(weapon)


func _apply_weapon_visual(weapon: WeaponDataScript) -> void:
	if _weapon_sprite == null:
		return
	if weapon == null or weapon.weapon_type == WeaponDataScript.WeaponType.UNARMED:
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
	return state == CombatState.IDLE or state == CombatState.MOVE


func is_attacking() -> bool:
	return (
		state == CombatState.ATTACK_1
		or state == CombatState.ATTACK_2
		or state == CombatState.ATTACK_3
		or state == CombatState.ATTACK_4
		or state == CombatState.ATTACK_5
	)


func is_in_recovery() -> bool:
	return is_attacking() and attack_phase == AttackPhase.RECOVERY


func get_attack_facing() -> Vector2:
	return _attack_facing


func get_attack_phase() -> int:
	return int(attack_phase)


func get_attack_phase_progress() -> float:
	match attack_phase:
		AttackPhase.STARTUP:
			return clampf(1.0 - (_phase_timer / maxf(_startup_dur, 0.001)), 0.0, 1.0)
		AttackPhase.ACTIVE:
			return clampf(1.0 - (_phase_timer / maxf(_active_dur, 0.001)), 0.0, 1.0)
		AttackPhase.RECOVERY:
			return clampf(1.0 - (_phase_timer / maxf(_recovery_dur, 0.001)), 0.0, 1.0)
	return 0.0


func get_extra_visual_z() -> float:
	return _jump_slam_arc_z


func on_landed() -> void:
	_air_attack_stall_used = false


func is_blocking() -> bool:
	return state == CombatState.BLOCK


func is_in_hitstun() -> bool:
	return state == CombatState.HITSTUN


func is_in_skill() -> bool:
	return state == CombatState.SKILL


func has_super_armor() -> bool:
	return _super_armor_active


func set_super_armor(enabled: bool) -> void:
	_super_armor_active = enabled


func can_cancel_action() -> bool:
	return can_attack() or is_in_recovery()


func can_cancel_to_dash() -> bool:
	return can_attack() or is_in_recovery()


func can_cancel_to_block() -> bool:
	if not _has_shield_equipped():
		return false
	return can_attack() or is_in_recovery() or state == CombatState.BLOCK


func is_lunging() -> bool:
	return _lunge_timer > 0.0


func get_lunge_velocity() -> Vector2:
	return _lunge_velocity if _lunge_timer > 0.0 else Vector2.ZERO


func get_state_name() -> StringName:
	match state:
		CombatState.IDLE: return &"IDLE"
		CombatState.MOVE: return &"MOVE"
		CombatState.ATTACK_1: return &"ATTACK_1"
		CombatState.ATTACK_2: return &"ATTACK_2"
		CombatState.ATTACK_3: return &"ATTACK_3"
		CombatState.ATTACK_4: return &"ATTACK_4"
		CombatState.ATTACK_5: return &"ATTACK_5"
		CombatState.BLOCK: return &"BLOCK"
		CombatState.SKILL: return &"SKILL"
		CombatState.HITSTUN: return &"HITSTUN"
		CombatState.DEAD: return &"DEAD"
	return &"IDLE"


func reset_combo() -> void:
	_combo_index = 0
	_attack_buffered = false
	_dual_wield_toggle = false


func enter_skill_state(duration: float, with_super_armor: bool = false) -> void:
	if state == CombatState.DEAD:
		return
	if is_attacking():
		_cleanup_attack_visuals()
	_stop_block_visual()
	state = CombatState.SKILL
	attack_phase = AttackPhase.NONE
	_skill_timer = maxf(0.05, duration)
	_super_armor_active = with_super_armor


func enter_hitstun(duration: float) -> bool:
	if state == CombatState.DEAD or _super_armor_active:
		return false
	if is_attacking():
		_cleanup_attack_visuals()
	_stop_block_visual()
	state = CombatState.HITSTUN
	attack_phase = AttackPhase.NONE
	_hitstun_timer = maxf(0.05, duration)
	reset_combo()
	return true


func update_block_input(block_held: bool, facing_dir: Vector2) -> void:
	if state == CombatState.DEAD or state == CombatState.HITSTUN or state == CombatState.SKILL:
		return
	if not _has_shield_equipped():
		if state == CombatState.BLOCK:
			_exit_block(facing_dir)
		return

	if block_held:
		if state != CombatState.BLOCK and can_cancel_to_block():
			if is_attacking():
				_cleanup_attack_visuals()
			reset_combo()
			state = CombatState.BLOCK
			attack_phase = AttackPhase.NONE
			_block_elapsed = 0.0
			_lunge_timer = 0.0
			_lunge_velocity = Vector2.ZERO
			if is_instance_valid(_back_rig):
				_back_rig.set_shield_visible(true)
				_back_rig.set_blocking(true)
				_back_rig.trigger_block_flash()
			_update_shield_visual(facing_dir)
	elif state == CombatState.BLOCK:
		_exit_block(facing_dir)


func _exit_block(facing_dir: Vector2) -> void:
	state = CombatState.IDLE
	_block_elapsed = 0.0
	if is_instance_valid(_back_rig):
		_back_rig.set_blocking(false)
	_stop_block_visual()
	_apply_weapon_visual(_current_weapon)
	sheathe(facing_dir)


func _update_shield_visual(facing_dir: Vector2) -> void:
	# During active block, show ONLY the actual equipped shield raised in front (hide weapon & placeholder).
	if is_instance_valid(_weapon_sprite):
		_weapon_sprite.visible = false
	if is_instance_valid(_shield_visual):
		_shield_visual.visible = false
	if is_instance_valid(_back_rig):
		_back_rig.set_shield_visible(true)
		_back_rig.set_blocking(true)
		_back_rig.update_facing(facing_dir)
		return
	if is_instance_valid(_back_shield_sprite):
		_back_shield_sprite.visible = false
	var dir: Vector2 = facing_dir.normalized() if facing_dir != Vector2.ZERO else Vector2.RIGHT
	_shield_visual.visible = true
	_shield_visual.position = Vector2(0, -10)
	_shield_visual.rotation = dir.angle()
	var shield := _get_equipped_shield()
	var parry_sec: float = (shield.parry_window_ms * 0.001) if shield != null else DEFAULT_PARRY_WINDOW_SEC
	if _block_elapsed <= parry_sec:
		_shield_visual.color = Color(1.0, 0.92, 0.45, 0.95) # Bright gold during Parry window
	else:
		_shield_visual.color = Color(0.55, 0.74, 0.98, 0.88)


func _stop_block_visual() -> void:
	if is_instance_valid(_shield_visual):
		_shield_visual.visible = false


func resolve_incoming_block(incoming_dir: Vector2, damage: int, attacker: Node) -> Dictionary:
	## Returns { "blocked": bool, "parried": bool, "damage": int, "negate_knockback": bool }
	if state != CombatState.BLOCK or not _has_shield_equipped():
		return {"blocked": false, "parried": false, "damage": damage, "negate_knockback": false}

	var shield := _get_equipped_shield()
	var max_angle_deg: float = shield.block_angle_deg if shield != null else DEFAULT_BLOCK_ANGLE_DEG
	var reduction: float = shield.block_damage_reduction if shield != null else DEFAULT_BLOCK_REDUCTION
	var parry_window_sec: float = (shield.parry_window_ms * 0.001) if shield != null else DEFAULT_PARRY_WINDOW_SEC

	var player_facing: Vector2 = Vector2.RIGHT
	if is_instance_valid(_owner) and _owner.get("facing_dir") is Vector2:
		var f: Vector2 = _owner.get("facing_dir")
		if f != Vector2.ZERO:
			player_facing = f.normalized()

	# incoming_dir points from attacker -> player, so negate it to point toward the attacker.
	var to_attacker: Vector2 = -incoming_dir.normalized() if incoming_dir != Vector2.ZERO else player_facing
	var cos_limit: float = cos(deg_to_rad(max_angle_deg))
	if player_facing.dot(to_attacker) < cos_limit:
		return {"blocked": false, "parried": false, "damage": damage, "negate_knockback": false}

	if _block_elapsed <= parry_window_sec:
		# Timed Parry: 100% damage negated, stagger attacker, heal player.
		if is_instance_valid(attacker) and attacker.has_method("stun"):
			var stagger_dur: float = shield.parry_stagger_duration if shield != null else 0.65
			attacker.stun(stagger_dur)
		elif is_instance_valid(attacker) and attacker.has_method("apply_slow"):
			attacker.apply_slow(0.25, 1.0)
		if is_instance_valid(_owner) and _owner.has_method("restore_hp"):
			var heal_amt: int = shield.get_parry_heal_amount(_owner.get_max_hp()) if shield != null else 3
			_owner.restore_hp(heal_amt)
		AudioManager.play_sfx(&"level_up", {"pitch_min": 1.35, "pitch_max": 1.5, "volume_db": -6.0})
		if is_instance_valid(_back_rig):
			_back_rig.trigger_block_flash()
		_spawn_parry_flash()
		return {"blocked": true, "parried": true, "damage": 0, "negate_knockback": true}

	# Standard frontal Block: reduce damage by 70% (shield value) and negate knockback.
	var reduced: int = maxi(1, int(roundf(float(damage) * (1.0 - clampf(reduction, 0.0, 1.0)))))
	if is_instance_valid(_back_rig):
		_back_rig.trigger_block_flash()
	AudioManager.play_sfx(&"sword_enemy_hit", {"pitch_min": 0.65, "pitch_max": 0.78, "volume_db": -10.0})
	return {"blocked": true, "parried": false, "damage": reduced, "negate_knockback": true}


func _spawn_parry_flash() -> void:
	if not is_instance_valid(_owner):
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(12):
		var a: float = (float(i) / 12.0) * TAU
		pts.append(Vector2(cos(a) * 14.0, sin(a) * 14.0))
	ring.polygon = pts
	ring.color = Color(1.0, 0.94, 0.45, 0.85)
	ring.global_position = _get_air_origin(Vector2(0.0, -10.0))
	ring.z_index = 6
	var p_parent := _owner.get_parent()
	if is_instance_valid(p_parent):
		p_parent.add_child(ring)
	else:
		_owner.add_child(ring)
	var rid: int = ring.get_instance_id()
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.8, 1.8), 0.16)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.16)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(rid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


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
	var step := AttackStep.create_arcuz_step(
		AttackStep.MotionType.SLASH_CW, 0.11, 0.14, 0.20, 150.0, 62.0,
		mult, 2.0 + float(rank) * 0.5, 2.0, 0.065, 2.0, 1, 0.0, 0.25, 14.0
	)
	_attack_bonus_crit = 0.15 * float(rank)
	_attack_bonus_armor_pen = 4.0 * float(rank)
	_start_step(step, _current_weapon, CombatState.ATTACK_3, facing_dir, base_damage, attack_speed, false)


func trigger_final_blow_chain(skill_id: StringName, facing_dir: Vector2, base_damage: int, attack_speed: float = 1.0) -> void:
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	var rank: int = skills.get_rank(skill_id) if is_instance_valid(skills) else 0
	if rank <= 0:
		return
	var mult: float = 1.35 + float(rank - 1) * 0.25
	var motion: AttackStep.MotionType = AttackStep.MotionType.OVERHEAD_SLAM if skill_id == &"axe_final_blow" else (AttackStep.MotionType.THRUST if skill_id == &"sword_final_blow" else AttackStep.MotionType.SLASH_CW)
	var step := AttackStep.create_arcuz_step(
		motion, 0.07, 0.13, 0.16, 130.0, 60.0, mult, 1.5, 1.6, 0.05, 1.4,
		2 if skill_id == &"falchion_final_blow" else 1, 0.055,
		0.35 if skill_id == &"axe_final_blow" else 0.0, 16.0
	)
	_attack_bonus_crit = 0.10 * float(rank)
	_start_step(step, _current_weapon, CombatState.ATTACK_3, facing_dir, base_damage, attack_speed, false)


func request_attack(facing_dir: Vector2, base_damage: int, attack_speed: float = 1.0) -> void:
	if state == CombatState.DEAD or state == CombatState.HITSTUN or state == CombatState.SKILL:
		return
	if can_attack():
		_attack_buffered = false
		_start_next_combo_step(facing_dir, base_damage, attack_speed)
	elif is_attacking():
		# Input buffering: allowed during last 40% of ACTIVE or anytime in RECOVERY.
		var in_buffer_window: bool = false
		if attack_phase == AttackPhase.RECOVERY:
			in_buffer_window = true
		elif attack_phase == AttackPhase.ACTIVE and _active_dur > 0.0:
			var active_progress: float = 1.0 - (_phase_timer / _active_dur)
			if active_progress >= 0.60:
				in_buffer_window = true
		if in_buffer_window:
			_attack_buffered = true


func update(delta: float, facing_dir: Vector2, base_damage: int = 1, attack_speed: float = 1.0, is_moving: bool = false) -> void:
	if state == CombatState.DEAD:
		return

	if _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - delta)
		if _lunge_timer <= 0.0:
			_lunge_velocity = Vector2.ZERO

	_update_air_hang_time()

	match state:
		CombatState.IDLE, CombatState.MOVE:
			state = CombatState.MOVE if is_moving else CombatState.IDLE
			sheathe(facing_dir)

		CombatState.BLOCK:
			_block_elapsed += delta
			_update_shield_visual(facing_dir)

		CombatState.SKILL:
			_skill_timer -= delta
			if _skill_timer <= 0.0:
				_super_armor_active = false
				state = CombatState.IDLE
				sheathe(facing_dir)

		CombatState.HITSTUN:
			_hitstun_timer -= delta
			if _hitstun_timer <= 0.0:
				state = CombatState.IDLE
				sheathe(facing_dir)

		CombatState.ATTACK_1, CombatState.ATTACK_2, CombatState.ATTACK_3, CombatState.ATTACK_4, CombatState.ATTACK_5:
			_update_attack_fsm(delta, facing_dir, base_damage, attack_speed)


func _update_attack_fsm(delta: float, facing_dir: Vector2, base_damage: int, attack_speed: float) -> void:
	_phase_timer -= delta

	match attack_phase:
		AttackPhase.STARTUP:
			var t: float = clampf(1.0 - (_phase_timer / maxf(_startup_dur, 0.001)), 0.0, 1.0)
			_update_weapon_windup_pose(t)
			if _phase_timer <= 0.0:
				_enter_active_phase()

		AttackPhase.ACTIVE:
			var t: float = clampf(1.0 - (_phase_timer / maxf(_active_dur, 0.001)), 0.0, 1.0)
			_update_weapon_swing_pose(t)
			if _active_motion == AttackStep.MotionType.JUMP_SLAM:
				var arc: float = sin(t * PI)
				_jump_slam_arc_z = 26.0 * arc if not _slam_impacted else 0.0
				if is_instance_valid(_sprite):
					# Purely visual 360° front-flip spin from jump takeoff (t=0) to landing/slam (t=0.85).
					if not _slam_impacted:
						var spin_t: float = clampf(t / 0.85, 0.0, 1.0)
						var spin_dir: float = -1.0 if _attack_facing.x < -0.1 else 1.0
						_sprite.rotation = spin_t * TAU * spin_dir
					else:
						_sprite.rotation = 0.0
				if t >= 0.85 and not _slam_impacted:
					_trigger_jump_slam_impact()
			else:
				_jump_slam_arc_z = 0.0
				if _active_motion == AttackStep.MotionType.OVERHEAD_SLAM and t >= 0.38 and not _slam_impacted:
					_trigger_overhead_slam_impact()
				_perform_geometric_hits()
				if _multi_hit_remaining > 0:
					_multi_hit_timer -= delta
					if _multi_hit_timer <= 0.0:
						_multi_hit_remaining -= 1
						_multi_hit_timer = _multi_hit_interval
						_hit_targets.clear()
						_hit_prop_ids.clear()
						_perform_geometric_hits()
			if _phase_timer <= 0.0:
				_jump_slam_arc_z = 0.0
				if _active_motion == AttackStep.MotionType.JUMP_SLAM and not _slam_impacted:
					_trigger_jump_slam_impact()
				elif _active_motion == AttackStep.MotionType.OVERHEAD_SLAM and not _slam_impacted:
					_trigger_overhead_slam_impact()
				_clear_pass_through_enemies()
				_super_armor_active = false
				_enter_recovery_phase()

		AttackPhase.RECOVERY:
			_jump_slam_arc_z = 0.0
			if _active_motion != AttackStep.MotionType.JUMP_SLAM:
				var rec_t: float = clampf(1.0 - (_phase_timer / maxf(_recovery_dur, 0.001)), 0.0, 1.0)
				_update_recovery_pose(rec_t)
			if _phase_timer <= 0.0:
				_cleanup_attack_visuals()
				if _attack_buffered:
					_attack_buffered = false
					_start_next_combo_step(facing_dir, base_damage, attack_speed)
				else:
					reset_combo()
					state = CombatState.IDLE
					sheathe(facing_dir)


func _get_max_combo_steps(used_wpn: WeaponDataScript, steps_size: int) -> int:
	if used_wpn == null or used_wpn.weapon_type == WeaponDataScript.WeaponType.UNARMED:
		return maxi(1, steps_size)
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	if not is_instance_valid(skills):
		return mini(3, steps_size)
	var max_len: int = 3
	match used_wpn.weapon_type:
		WeaponDataScript.WeaponType.SWORD:
			if skills.get_rank(&"sword_lunge") > 0:
				max_len = 4
			if skills.get_rank(&"sword_final_blow") > 0:
				max_len = 5
		WeaponDataScript.WeaponType.AXE:
			if skills.get_rank(&"axe_reaper") > 0:
				max_len = 4
			if skills.get_rank(&"axe_final_blow") > 0:
				max_len = 5
		WeaponDataScript.WeaponType.FALCHION:
			if skills.get_rank(&"falchion_flurry") > 0:
				max_len = 4
			if skills.get_rank(&"falchion_final_blow") > 0:
				max_len = 5
	return mini(max_len, maxi(1, steps_size))


func _start_next_combo_step(facing_dir: Vector2, base_damage: int, attack_speed: float) -> void:
	var is_dw: bool = _is_dual_wielding()
	var main_wpn: WeaponDataScript = _current_weapon
	var off_wpn: WeaponDataScript = _get_offhand_weapon()
	var used_wpn: WeaponDataScript = main_wpn

	var ref_steps: Array[AttackStep] = main_wpn.get_combo_steps() if main_wpn != null else _unarmed_combo
	var max_steps: int = _get_max_combo_steps(main_wpn, ref_steps.size())

	if is_dw and _combo_index < max_steps - 1:
		used_wpn = off_wpn if _dual_wield_toggle else main_wpn
		_dual_wield_toggle = not _dual_wield_toggle

	var steps: Array[AttackStep] = used_wpn.get_combo_steps() if used_wpn != null else _unarmed_combo
	if _combo_index >= max_steps or _combo_index >= steps.size():
		_combo_index = 0

	var current_step_idx: int = _combo_index
	var step: AttackStep = steps[current_step_idx]
	var next_state: CombatState = CombatState.ATTACK_1
	match current_step_idx:
		0: next_state = CombatState.ATTACK_1
		1: next_state = CombatState.ATTACK_2
		2: next_state = CombatState.ATTACK_3
		3: next_state = CombatState.ATTACK_4
		_: next_state = CombatState.ATTACK_5

	# Dual Wield final hit override: Cross Slash hits simultaneously with both weapons.
	if is_dw and current_step_idx == max_steps - 1:
		step = AttackStep.create_arcuz_step(
			AttackStep.MotionType.CROSS_SLASH,
			step.startup_duration * 0.9,
			step.active_duration,
			step.recovery_duration * 0.9,
			125.0,
			maxf(step.hit_radius, 52.0),
			maxf(step.damage_multiplier, 1.15),
			step.armor_damage_mult,
			1.45,
			0.045,
			1.4,
			1,
			0.0,
			0.0,
			12.0
		)

	_combo_index = (current_step_idx + 1) % max_steps
	_attack_bonus_crit = 0.0
	_attack_bonus_armor_pen = 0.0
	_start_step(step, used_wpn, next_state, facing_dir, base_damage, attack_speed, is_dw)


func _start_step(
	step: AttackStep,
	used_wpn: WeaponDataScript,
	target_state: CombatState,
	facing_dir: Vector2,
	base_damage: int,
	attack_speed: float,
	is_dw: bool
) -> void:
	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	var prof_dmg_mult: float = 1.0
	var prof_aspd_bonus: float = 0.0

	if is_instance_valid(skills) and used_wpn != null:
		match used_wpn.weapon_type:
			WeaponDataScript.WeaponType.SWORD, WeaponDataScript.WeaponType.GREATSWORD:
				var sw_rank: int = skills.get_rank(&"sword_proficiency")
				if sw_rank > 0:
					prof_dmg_mult += [0.0, 0.10, 0.20, 0.32][mini(sw_rank, 3)]
					prof_aspd_bonus += 0.06 * float(sw_rank)
			WeaponDataScript.WeaponType.AXE:
				var ax_rank: int = skills.get_rank(&"axe_proficiency")
				if ax_rank > 0:
					prof_dmg_mult += [0.0, 0.12, 0.24, 0.38][mini(ax_rank, 3)]
					prof_aspd_bonus += 0.05 * float(ax_rank)
			WeaponDataScript.WeaponType.FALCHION:
				var fl_rank: int = skills.get_rank(&"falchion_proficiency")
				if fl_rank > 0:
					prof_dmg_mult += [0.0, 0.10, 0.20, 0.30][mini(fl_rank, 3)]
					prof_aspd_bonus += 0.08 * float(fl_rank)

	var speed_mult: float = maxf(0.1, attack_speed + prof_aspd_bonus)
	if is_dw:
		speed_mult *= DUAL_WIELD_ASPD_MULT

	var bonus_dmg_add: float = 0.0
	var bonus_step: float = 0.0
	var bonus_reach: float = 0.0
	var bonus_armor: float = 0.0
	var multi_hits: int = step.multi_hit_count
	if is_instance_valid(skills) and used_wpn != null:
		if target_state == CombatState.ATTACK_4:
			match used_wpn.weapon_type:
				WeaponDataScript.WeaponType.SWORD:
					var r: int = skills.get_rank(&"sword_lunge")
					if r > 0:
						bonus_dmg_add = 0.10 + 0.15 * float(r - 1)
						bonus_step = 6.0 * float(r - 1)
				WeaponDataScript.WeaponType.AXE:
					var r: int = skills.get_rank(&"axe_reaper")
					if r > 0:
						bonus_dmg_add = 0.10 + 0.15 * float(r - 1)
						bonus_armor = 0.2 * float(r - 1)
				WeaponDataScript.WeaponType.FALCHION:
					var r: int = skills.get_rank(&"falchion_flurry")
					if r > 0:
						bonus_dmg_add = 0.10 + 0.15 * float(r - 1)
		elif target_state == CombatState.ATTACK_5:
			match used_wpn.weapon_type:
				WeaponDataScript.WeaponType.SWORD:
					var r: int = skills.get_rank(&"sword_final_blow")
					if r > 0:
						bonus_dmg_add = 0.30 * float(r - 1)
						bonus_step = 16.0 * float(r - 1)
				WeaponDataScript.WeaponType.AXE:
					var r: int = skills.get_rank(&"axe_final_blow")
					if r > 0:
						bonus_dmg_add = 0.35 * float(r - 1)
						bonus_reach = 8.0 * float(r - 1)
				WeaponDataScript.WeaponType.FALCHION:
					var r: int = skills.get_rank(&"falchion_final_blow")
					if r > 0:
						multi_hits = 1 + r # 2 / 3 / 4 rapid slashes

	state = target_state
	attack_phase = AttackPhase.STARTUP
	_active_step = step
	_active_weapon_used = used_wpn
	_attack_facing = facing_dir.normalized() if facing_dir != Vector2.ZERO else Vector2.RIGHT
	_slam_impacted = false
	_apply_air_attack_hop()

	_startup_dur = maxf(0.02, step.startup_duration / speed_mult)
	_active_dur = maxf(0.04, step.active_duration / speed_mult)
	_recovery_dur = maxf(0.04, step.recovery_duration / speed_mult)
	_phase_timer = _startup_dur

	_attack_base_dmg = base_damage
	_attack_dmg_mult = (step.damage_multiplier + bonus_dmg_add) * prof_dmg_mult
	_attack_armor_mult = step.armor_damage_mult + bonus_armor
	_attack_kb_mult = step.knockback_multiplier
	_attack_arc_deg = step.hit_arc_deg
	_attack_radius = step.hit_radius + bonus_reach
	_attack_hit_stop = step.hit_stop_duration
	_attack_shake = step.screen_shake_intensity
	_attack_stun = step.stun_duration
	_active_motion = step.motion_type
	_swing_arc_rad = deg_to_rad(clampf(step.hit_arc_deg, 45.0, 220.0))

	_multi_hit_remaining = maxi(0, multi_hits - 1)
	_multi_hit_interval = maxf(0.03, step.multi_hit_interval / speed_mult)
	_multi_hit_timer = _multi_hit_interval
	_hit_targets.clear()
	_hit_prop_ids.clear()

	_apply_weapon_visual(used_wpn)
	if is_instance_valid(_back_offhand_marker):
		_back_offhand_marker.visible = false
	_melee_pivot.rotation = _attack_facing.angle()
	_update_melee_order(_attack_facing)
	var total_step: float = step.forward_step_distance + bonus_step
	_pending_lunge_velocity = Vector2.ZERO
	_pending_lunge_dur = 0.0
	if (_is_sword_attack() and _active_motion != AttackStep.MotionType.CROSS_SLASH) or _active_motion == AttackStep.MotionType.OVERHEAD_SLAM or _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
		_lunge_velocity = Vector2.ZERO
		_lunge_timer = 0.0
		if total_step > 0.0 and _active_dur > 0.0:
			_pending_lunge_velocity = _attack_facing * (total_step / _active_dur)
			_pending_lunge_dur = _active_dur
	elif total_step > 0.0 and _active_dur > 0.0:
		_lunge_velocity = _attack_facing * (total_step / _active_dur)
		_lunge_timer = _active_dur
	elif step.lunge_speed > 0.0 and step.lunge_duration > 0.0:
		_lunge_velocity = _attack_facing * step.lunge_speed
		_lunge_timer = step.lunge_duration
	else:
		_lunge_velocity = Vector2.ZERO
		_lunge_timer = 0.0


func _is_sword_attack() -> bool:
	return _active_weapon_used != null and _active_weapon_used.weapon_type == WeaponDataScript.WeaponType.SWORD


func _enter_active_phase() -> void:
	attack_phase = AttackPhase.ACTIVE
	_phase_timer = _active_dur
	if _pending_lunge_dur > 0.0:
		_lunge_velocity = _pending_lunge_velocity
		_lunge_timer = _pending_lunge_dur
		_pending_lunge_velocity = Vector2.ZERO
		_pending_lunge_dur = 0.0
	var unarmed: bool = _active_weapon_used == null or _active_weapon_used.weapon_type == WeaponDataScript.WeaponType.UNARMED
	if unarmed:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.3, "pitch_max": 1.45, "volume_db": -6.0})
		_spawn_fist_vfx(_attack_facing)
	elif _active_motion == AttackStep.MotionType.CROSS_SLASH:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.05, "pitch_max": 1.25})
		_spawn_cross_slash_vfx()
	elif _active_motion == AttackStep.MotionType.OVERHEAD_SLAM:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.62, "pitch_max": 0.72, "volume_db": 1.5})
		_spawn_overhead_chop_vfx()
	elif _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.56, "pitch_max": 0.66, "volume_db": 2.0})
		if is_instance_valid(_owner) and _owner.get_viewport() != null:
			var cam := _owner.get_viewport().get_camera_2d()
			HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, 2.2, 0.16, 4)
		_spawn_spin_cleave_vfx()
	elif _active_motion == AttackStep.MotionType.JUMP_SLAM:
		_super_armor_active = true
		AudioManager.play_sfx(&"player_dash", {"pitch_min": 0.85, "pitch_max": 0.98})
	elif _active_motion == AttackStep.MotionType.SUPER_THRUST:
		if is_instance_valid(_owner) and _owner.has_method("enable_temp_pass_through"):
			_owner.enable_temp_pass_through(_active_dur)
		else:
			_apply_pass_through_enemies()
		if is_instance_valid(_owner) and _owner.get("_invincibility_timer") != null:
			_owner.set("_invincibility_timer", maxf(float(_owner.get("_invincibility_timer")), _active_dur + 0.05))
		AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.70, "pitch_max": 0.80, "volume_db": 2.5})
		if is_instance_valid(_owner) and _owner.get_viewport() != null:
			var cam := _owner.get_viewport().get_camera_2d()
			HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, 2.2, 0.16, 4)
		_spawn_thrust_vfx()
	elif _active_motion == AttackStep.MotionType.THRUST:
		if _is_sword_attack():
			AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.76, "pitch_max": 0.86, "volume_db": 2.0})
			if is_instance_valid(_owner) and _owner.get_viewport() != null:
				var cam := _owner.get_viewport().get_camera_2d()
				HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, 1.8, 0.14, 3)
		else:
			AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.85, "pitch_max": 0.96})
		_spawn_thrust_vfx()
	else:
		if _is_sword_attack():
			if state == CombatState.ATTACK_3:
				AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.84, "pitch_max": 0.92, "volume_db": 1.0})
				if is_instance_valid(_owner) and _owner.get_viewport() != null:
					var cam := _owner.get_viewport().get_camera_2d()
					HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, 1.3, 0.11, 3)
			elif _active_motion == AttackStep.MotionType.SLASH_CCW:
				AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.14, "pitch_max": 1.24})
			else:
				AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.96, "pitch_max": 1.04})
		else:
			AudioManager.play_sfx(&"sword_swing")
		var tint: Color = _weapon_element_vfx.get_slash_tint() if is_instance_valid(_weapon_element_vfx) else Color.WHITE
		_play_slash_visual(_active_motion == AttackStep.MotionType.SLASH_CCW, tint)


func _enter_recovery_phase() -> void:
	attack_phase = AttackPhase.RECOVERY
	_phase_timer = _recovery_dur
	if is_instance_valid(_weapon_marker):
		_recovery_start_marker_pos = _weapon_marker.position
		_recovery_start_marker_rot = _weapon_marker.rotation
	if is_instance_valid(_melee_visual):
		_melee_visual.visible = false
		_melee_visual.stop()
		_melee_visual.position = _default_visual_pos
		_melee_visual.rotation = _default_visual_rot
		_melee_visual.scale = _default_visual_scale


func _update_weapon_windup_pose(t: float) -> void:
	var half_arc: float = _swing_arc_rad * 0.5
	var is_sword: bool = _is_sword_attack() and _active_motion != AttackStep.MotionType.CROSS_SLASH
	if is_sword and is_instance_valid(_weapon_sprite):
		_weapon_sprite.flip_v = (_active_motion == AttackStep.MotionType.SLASH_CCW)

	if _active_motion == AttackStep.MotionType.OVERHEAD_SLAM:
		_weapon_marker.position = Vector2(lerpf(6.0, 2.0, t), lerpf(0.0, -7.0, t))
		_weapon_marker.rotation = lerpf(-0.4, -PI * 0.92, t)
	elif _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
		_weapon_marker.position = Vector2(lerpf(6.0, 4.0, t), lerpf(0.0, 4.0, t))
		_weapon_marker.rotation = lerpf(0.0, -PI * 0.80, t)
	elif _active_motion == AttackStep.MotionType.JUMP_SLAM:
		_weapon_marker.position = Vector2(4.0, -4.0)
		_weapon_marker.rotation = lerpf(-0.4, -PI * 0.85, t)
	elif _active_motion == AttackStep.MotionType.THRUST or _active_motion == AttackStep.MotionType.SUPER_THRUST:
		var coil_x: float = -5.0 if is_sword else 0.0
		var coil_y: float = 1.5 * t if is_sword else 0.0
		_weapon_marker.position = Vector2(lerpf(6.0, coil_x, t), coil_y)
		_weapon_marker.rotation = 0.0
	elif _active_motion == AttackStep.MotionType.SLASH_CCW:
		_weapon_marker.position = Vector2(lerpf(6.0, 4.5, t) if is_sword else 6.0, lerpf(0.0, -3.0, t) if is_sword else -2.0)
		_weapon_marker.rotation = lerpf(0.0, half_arc + (0.42 if is_sword else 0.3), t)
	else:
		_weapon_marker.position = Vector2(lerpf(6.0, 4.5, t) if is_sword else 6.0, lerpf(0.0, 3.0, t) if is_sword else 2.0)
		_weapon_marker.rotation = lerpf(0.0, -half_arc - (0.42 if is_sword else 0.3), t)

	if _active_motion != AttackStep.MotionType.JUMP_SLAM and is_instance_valid(_sprite):
		var airborne: bool = _is_owner_airborne()
		var horiz: bool = absf(_attack_facing.x) >= absf(_attack_facing.y)
		var lean_sign: float = (1.0 if _attack_facing.x >= 0.0 else -1.0) if absf(_attack_facing.x) >= 0.15 else 0.0
		if airborne:
			_sprite.position.x = -_attack_facing.x * 2.2 * t
			_sprite.rotation = -lean_sign * deg_to_rad(8.0) * t
			_sprite.scale = _default_sprite_scale * Vector2(lerpf(1.0, 0.90, t), lerpf(1.0, 1.12, t))
		elif _active_motion == AttackStep.MotionType.OVERHEAD_SLAM:
			_sprite.position.x = -_attack_facing.x * 3.0 * t
			_sprite.rotation = -lean_sign * 0.12 * t
			_sprite.scale = _default_sprite_scale * Vector2(1.0 - 0.08 * t, 1.0 + 0.10 * t)
		elif _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
			_sprite.position.x = -_attack_facing.x * 3.5 * t
			_sprite.rotation = -lean_sign * 0.12 * t
			_sprite.scale = _default_sprite_scale * Vector2(1.0 + 0.08 * t, 1.0 - 0.07 * t)
		elif _active_motion == AttackStep.MotionType.THRUST or _active_motion == AttackStep.MotionType.SUPER_THRUST:
			var pullback: float = 4.0 if is_sword else 2.2
			_sprite.position.x = -_attack_facing.x * pullback * t
			_sprite.rotation = -lean_sign * (0.11 if is_sword else 0.06) * t
			var windup_stretch: Vector2 = Vector2(1.0 + 0.06 * t, 1.0 - 0.05 * t) if horiz else Vector2(1.0 - 0.05 * t, 1.0 + 0.06 * t)
			_sprite.scale = _default_sprite_scale * windup_stretch
		else:
			_sprite.position.x = -_attack_facing.x * 2.0 * t
			_sprite.rotation = -lean_sign * 0.06 * t
			_sprite.scale = _default_sprite_scale


func _update_weapon_swing_pose(t: float) -> void:
	var eased_t: float = 1.0 - pow(1.0 - t, 3.0)
	var half_arc: float = _swing_arc_rad * 0.5
	var is_sword: bool = _is_sword_attack() and _active_motion != AttackStep.MotionType.CROSS_SLASH
	if _active_motion == AttackStep.MotionType.OVERHEAD_SLAM:
		var chop_t: float = 1.0 - pow(1.0 - clampf(t / 0.42, 0.0, 1.0), 3.0)
		_weapon_marker.position = Vector2(lerpf(3.0, 11.0, chop_t), lerpf(-7.0, 3.0, chop_t))
		_weapon_marker.rotation = lerpf(-PI * 0.92, PI * 0.34, chop_t)
	elif _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
		var spin_ease: float = 1.0 - pow(1.0 - t, 2.2)
		_weapon_marker.position = Vector2(10.0, 0.0)
		_weapon_marker.rotation = lerpf(-PI * 0.80, -PI * 0.80 + TAU, spin_ease)
	elif _active_motion == AttackStep.MotionType.THRUST or _active_motion == AttackStep.MotionType.SUPER_THRUST:
		var poke_t: float
		if is_sword:
			if t < 0.35:
				poke_t = 1.0 - pow(1.0 - (t / 0.35), 3.0)
			elif t < 0.65:
				poke_t = 1.0
			else:
				poke_t = cos(((t - 0.65) / 0.35) * PI * 0.5)
		else:
			poke_t = sin(t * PI)
		var dist: float = (_active_step.thrust_distance if (_active_step != null and _active_step.thrust_distance > 0.0) else (22.0 if _active_motion == AttackStep.MotionType.SUPER_THRUST else 18.0))
		_weapon_marker.position = Vector2(6.0 + dist * poke_t, 0.0)
		_weapon_marker.rotation = 0.0
	elif _active_motion == AttackStep.MotionType.JUMP_SLAM:
		_weapon_marker.position = Vector2(6.0, 0.0)
		_weapon_marker.rotation = lerpf(-PI * 0.85, PI * 0.30, eased_t)
	elif _active_motion == AttackStep.MotionType.SLASH_CCW:
		if is_sword:
			_weapon_marker.position = Vector2(lerpf(5.0, 8.0, sin(t * PI)), lerpf(-3.0, 1.0, eased_t))
		_weapon_marker.rotation = lerpf(half_arc, -half_arc, eased_t)
	else:
		if is_sword:
			_weapon_marker.position = Vector2(lerpf(5.0, 8.0, sin(t * PI)), lerpf(3.0, -1.0, eased_t))
		_weapon_marker.rotation = lerpf(-half_arc, half_arc, eased_t)

	if _active_motion != AttackStep.MotionType.JUMP_SLAM and is_instance_valid(_sprite):
		var airborne: bool = _is_owner_airborne()
		var lean_sign: float = (1.0 if _attack_facing.x >= 0.0 else -1.0) if absf(_attack_facing.x) >= 0.15 else 0.0
		var horiz: bool = absf(_attack_facing.x) >= absf(_attack_facing.y)
		if airborne:
			var air_tilt: float = deg_to_rad(10.0) * lean_sign * (1.0 - t * 0.25)
			_sprite.position.x = _attack_facing.x * 4.0 * (1.0 - t * 0.35)
			_sprite.rotation = air_tilt
			if t < 0.28:
				var p: float = t / 0.28
				_sprite.scale = _default_sprite_scale * Vector2(lerpf(0.90, 1.04, p), lerpf(1.12, 0.96, p))
			else:
				var settle: float = (t - 0.28) / 0.72
				_sprite.scale = _default_sprite_scale * Vector2(lerpf(1.04, 1.0, settle), lerpf(0.96, 1.0, settle))
		elif _active_motion == AttackStep.MotionType.OVERHEAD_SLAM:
			var slam_t: float = 1.0 - pow(1.0 - clampf(t / 0.42, 0.0, 1.0), 3.0)
			var impact_squash: float = sin(clampf((t - 0.30) / 0.55, 0.0, 1.0) * PI)
			_sprite.position.x = _attack_facing.x * 6.0 * slam_t * (1.0 - t * 0.25)
			_sprite.rotation = lean_sign * 0.16 * slam_t * (1.0 - t * 0.25)
			_sprite.scale = _default_sprite_scale * Vector2(1.0 + 0.16 * impact_squash, 1.0 - 0.15 * impact_squash)
		elif _active_motion == AttackStep.MotionType.SPIN_CLEAVE:
			var spin_pulse: float = sin(t * PI)
			_sprite.position.x = _attack_facing.x * 5.0 * spin_pulse
			_sprite.rotation = sin(t * TAU) * 0.14
			_sprite.scale = _default_sprite_scale * Vector2(1.0 + 0.12 * spin_pulse, 1.0 - 0.10 * spin_pulse)
		elif _active_motion == AttackStep.MotionType.THRUST or _active_motion == AttackStep.MotionType.SUPER_THRUST:
			var decay: float = 1.0 - t * 0.35
			var reach_x: float = 6.5 if is_sword else 3.8
			_sprite.position.x = _attack_facing.x * reach_x * decay
			_sprite.rotation = lean_sign * (0.15 if is_sword else 0.08) * decay
			var stretch: Vector2 = Vector2(1.0 + 0.10 * (1.0 - t), 1.0 - 0.08 * (1.0 - t)) if horiz else Vector2(1.0 - 0.08 * (1.0 - t), 1.0 + 0.10 * (1.0 - t))
			_sprite.scale = _default_sprite_scale * stretch
		else:
			var decay: float = 1.0 - t * 0.5
			var mult: float = 1.35 if state == CombatState.ATTACK_3 else 1.0
			_sprite.position.x = _attack_facing.x * 3.5 * mult * decay
			_sprite.rotation = lean_sign * 0.09 * mult * decay
			var stretch: Vector2 = Vector2(1.0 + 0.05 * mult * (1.0 - t), 1.0 - 0.04 * mult * (1.0 - t)) if horiz else Vector2(1.0 - 0.04 * mult * (1.0 - t), 1.0 + 0.05 * mult * (1.0 - t))
			_sprite.scale = _default_sprite_scale * stretch


func _update_recovery_pose(t: float) -> void:
	var ease_t: float = 1.0 - pow(1.0 - t, 2.0)
	if is_instance_valid(_weapon_marker):
		if _active_motion == AttackStep.MotionType.THRUST or _active_motion == AttackStep.MotionType.SUPER_THRUST:
			_weapon_marker.position = _recovery_start_marker_pos.lerp(Vector2(6.0, 0.0), ease_t)
			_weapon_marker.rotation = lerpf(_recovery_start_marker_rot, 0.0, ease_t)
		else:
			_weapon_marker.position = _recovery_start_marker_pos.lerp(Vector2(6.0, 0.0), ease_t * 0.5)
			_weapon_marker.rotation = lerpf(_recovery_start_marker_rot, _recovery_start_marker_rot * 0.65, ease_t)
	if is_instance_valid(_sprite):
		_sprite.position.x = lerpf(_sprite.position.x, 0.0, ease_t)
		_sprite.rotation = lerpf(_sprite.rotation, 0.0, ease_t)
		_sprite.scale = _sprite.scale.lerp(_default_sprite_scale, ease_t)


func _play_slash_visual(flip_v_flag: bool, tint: Color) -> void:
	if not is_instance_valid(_melee_visual):
		return
	var is_sword: bool = _is_sword_attack() and _active_motion != AttackStep.MotionType.CROSS_SLASH
	if is_sword:
		if state == CombatState.ATTACK_3:
			_melee_visual.position = Vector2(29.0, 0.0)
			_melee_visual.rotation = 0.0
			_melee_visual.scale = Vector2(1.26, 1.16)
			_melee_visual.modulate = tint * Color(1.22, 1.16, 1.02, 1.0)
			_spawn_finisher_slash_trail(tint)
		elif flip_v_flag:
			_melee_visual.position = Vector2(27.0, -3.0)
			_melee_visual.rotation = 0.24
			_melee_visual.scale = Vector2(1.14, 1.05)
			_melee_visual.modulate = tint * Color(1.15, 1.18, 1.25, 1.0)
			_spawn_backhand_trail(tint)
		else:
			_melee_visual.position = Vector2(26.0, 3.0)
			_melee_visual.rotation = -0.22
			_melee_visual.scale = Vector2(1.06, 0.96)
			_melee_visual.modulate = tint
	else:
		_melee_visual.position = _default_visual_pos
		_melee_visual.rotation = _default_visual_rot
		_melee_visual.scale = _default_visual_scale
		_melee_visual.modulate = tint
	if _is_owner_airborne():
		if absf(_attack_facing.x) >= absf(_attack_facing.y):
			var down_sign: float = -1.0 if _attack_facing.x < 0.0 else 1.0
			_melee_visual.position.y += 2.5 * down_sign
			_melee_visual.rotation += 0.18 * down_sign
		else:
			_melee_visual.position.x += 2.0
		_melee_visual.scale *= 1.14
		_melee_visual.modulate *= Color(1.08, 1.12, 1.18, 1.0)
	_melee_visual.flip_v = flip_v_flag
	_melee_visual.visible = true
	if _melee_visual.sprite_frames != null and _melee_visual.sprite_frames.has_animation(&"sword_attack_effect"):
		var frame_count: int = _melee_visual.sprite_frames.get_frame_count(&"sword_attack_effect")
		var fps: float = _melee_visual.sprite_frames.get_animation_speed(&"sword_attack_effect")
		if frame_count > 0 and fps > 0.0 and _active_dur > 0.0:
			_melee_visual.speed_scale = float(frame_count) / (fps * _active_dur)
		else:
			_melee_visual.speed_scale = 1.0
		_melee_visual.frame = 0
		_melee_visual.play(&"sword_attack_effect")


func _spawn_overhead_chop_vfx() -> void:
	if not is_instance_valid(_owner):
		return
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	var tint: Color = _weapon_element_vfx.get_slash_tint() if is_instance_valid(_weapon_element_vfx) else Color(1.0, 0.80, 0.44, 0.95)
	if tint == Color.WHITE:
		tint = Color(1.0, 0.80, 0.44, 0.95)

	# Heavy vertical-angled chop arc sweeping downward onto the impact point
	var origin: Vector2 = _get_air_origin(Vector2(0.0, -14.0))
	var impact_dir: Vector2 = _attack_facing
	var perp: Vector2 = Vector2(-impact_dir.y, impact_dir.x)
	var arc := Line2D.new()
	arc.width = 5.5
	arc.default_color = tint
	arc.z_index = 6
	var top_pt: Vector2 = origin - Vector2(0, 22.0) + impact_dir * 4.0
	var mid_pt: Vector2 = origin + Vector2(0, -10.0) + impact_dir * 26.0 + perp * 4.0
	var bot_pt: Vector2 = origin + Vector2(0, 8.0) + impact_dir * 32.0
	for i in range(9):
		var f: float = float(i) / 8.0
		var p: Vector2 = top_pt.lerp(mid_pt, f).lerp(mid_pt.lerp(bot_pt, f), f)
		arc.add_point(p)
	host.add_child(arc)
	var aid: int = arc.get_instance_id()
	var tw := arc.create_tween()
	tw.tween_property(arc, "width", 1.2, 0.14)
	tw.parallel().tween_property(arc, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(aid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _trigger_overhead_slam_impact() -> void:
	_slam_impacted = true
	if not is_instance_valid(_owner):
		return
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	var impact_pos: Vector2 = _owner.global_position + _attack_facing * 26.0 + Vector2(0, -4)
	_spawn_ground_cracks_and_dust(host, impact_pos, 0, 2)
	AudioManager.play_sfx(&"sword_enemy_hit", {"pitch_min": 0.56, "pitch_max": 0.66, "volume_db": -8.0})
	if _owner.get_viewport() != null:
		var cam := _owner.get_viewport().get_camera_2d()
		HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, 1.7, 0.13, 3)


func _spawn_ground_cracks_and_dust(host: Node, center: Vector2, crack_count: int, puff_count: int, radius_scale: float = 1.0) -> void:
	for i in range(crack_count):
		var a: float = (float(i) / float(maxi(1, crack_count))) * TAU + 0.25
		var dir := Vector2(cos(a), sin(a))
		var crack := Line2D.new()
		crack.width = 2.2
		crack.default_color = Color(1.0, 0.88, 0.62, 0.92)
		crack.z_index = 5
		crack.add_point(center + dir * (5.0 * radius_scale))
		crack.add_point(center + dir * (22.0 * radius_scale))
		host.add_child(crack)
		var cid: int = crack.get_instance_id()
		var ctw := crack.create_tween()
		ctw.tween_property(crack, "width", 0.4, 0.20)
		ctw.parallel().tween_property(crack, "modulate:a", 0.0, 0.20)
		ctw.tween_callback(func() -> void:
			var n := instance_from_id(cid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)

	for i in range(puff_count):
		var a: float = _attack_facing.angle() + (float(i) - float(puff_count - 1) * 0.5) * 0.65
		var dir := Vector2(cos(a), sin(a))
		var puff := Polygon2D.new()
		var pts := PackedVector2Array()
		for j in range(8):
			var pa: float = (float(j) / 8.0) * TAU
			pts.append(Vector2(cos(pa) * 3.5, sin(pa) * 2.5))
		puff.polygon = pts
		puff.color = Color(0.92, 0.84, 0.72, 0.78)
		puff.z_index = 5
		puff.global_position = center + dir * (5.0 * radius_scale)
		host.add_child(puff)
		var pid: int = puff.get_instance_id()
		var ptw := puff.create_tween()
		ptw.tween_property(puff, "global_position", center + dir * (18.0 * radius_scale), 0.17)
		ptw.parallel().tween_property(puff, "scale", Vector2(1.4, 1.4), 0.17)
		ptw.parallel().tween_property(puff, "modulate:a", 0.0, 0.17)
		ptw.tween_callback(func() -> void:
			var n := instance_from_id(pid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)


func _spawn_spin_cleave_vfx() -> void:
	if not is_instance_valid(_owner):
		return
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	var tint: Color = _weapon_element_vfx.get_slash_tint() if is_instance_valid(_weapon_element_vfx) else Color(1.0, 0.62, 0.28, 0.95)
	if tint == Color.WHITE:
		tint = Color(1.0, 0.62, 0.28, 0.95)
	var center: Vector2 = _get_air_origin(Vector2(0.0, -10.0))
	var outer_r: float = maxf(34.0, _attack_radius * 0.64)
	var inner_r: float = outer_r * 0.68

	# Full 360-degree tapered reaper slash band
	var band := Line2D.new()
	band.width = 9.0
	band.default_color = Color(tint.r, tint.g, tint.b, 0.88)
	band.z_index = 6
	var start_a: float = _attack_facing.angle() - PI * 0.8
	for i in range(21):
		var f: float = float(i) / 20.0
		var a: float = start_a + f * TAU * 0.95
		band.add_point(Vector2(cos(a), sin(a)) * ((outer_r + inner_r) * 0.5))
	band.global_position = center
	band.scale = Vector2(0.7, 0.7)
	host.add_child(band)
	var bid: int = band.get_instance_id()
	var btw := band.create_tween()
	btw.tween_property(band, "scale", Vector2(1.08, 1.08), 0.10)
	btw.parallel().tween_property(band, "rotation", 0.9, 0.18)
	btw.parallel().tween_property(band, "width", 1.2, 0.18)
	btw.parallel().tween_property(band, "modulate:a", 0.0, 0.18)
	btw.tween_callback(func() -> void:
		var n := instance_from_id(bid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	# Bright inner edge core streak
	var core := Line2D.new()
	core.width = 3.2
	core.default_color = Color(1.0, 0.95, 0.82, 0.95)
	core.z_index = 7
	for i in range(19):
		var f: float = float(i) / 18.0
		var a: float = start_a + f * TAU * 0.9
		core.add_point(Vector2(cos(a), sin(a)) * outer_r)
	core.global_position = center
	host.add_child(core)
	var cid: int = core.get_instance_id()
	var ctw := core.create_tween()
	ctw.tween_property(core, "rotation", 1.2, 0.16)
	ctw.parallel().tween_property(core, "width", 0.5, 0.16)
	ctw.parallel().tween_property(core, "modulate:a", 0.0, 0.16)
	ctw.tween_callback(func() -> void:
		var n := instance_from_id(cid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _spawn_finisher_slash_trail(tint: Color) -> void:
	if not is_instance_valid(_owner):
		return
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	var arc := Line2D.new()
	arc.width = 3.4
	var c: Color = tint * Color(1.25, 1.2, 1.05, 0.9)
	c.a = 0.88
	arc.default_color = c
	arc.z_index = 6
	var origin: Vector2 = _get_air_origin(Vector2(0.0, -10.0))
	var base_angle: float = _attack_facing.angle()
	var half_arc: float = _swing_arc_rad * 0.52
	var radius: float = maxf(28.0, _attack_radius * 0.62)
	for i in range(11):
		var frac: float = float(i) / 10.0
		var a: float = base_angle + lerpf(-half_arc, half_arc, frac)
		arc.add_point(origin + Vector2(cos(a), sin(a)) * radius)
	host.add_child(arc)
	var aid: int = arc.get_instance_id()
	var tw := arc.create_tween()
	tw.tween_property(arc, "width", 0.5, 0.13)
	tw.parallel().tween_property(arc, "modulate:a", 0.0, 0.13)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(aid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _spawn_backhand_trail(tint: Color) -> void:
	if not is_instance_valid(_owner):
		return
	var arc := Line2D.new()
	arc.width = 2.8
	var bright: Color = tint * Color(1.25, 1.3, 1.4, 0.9)
	bright.a = 0.85
	arc.default_color = bright
	arc.z_index = 6
	var origin: Vector2 = _get_air_origin(Vector2(0.0, -11.0))
	var base_angle: float = _attack_facing.angle()
	var half_arc: float = _swing_arc_rad * 0.48
	var radius: float = maxf(24.0, _attack_radius * 0.56)
	for i in range(9):
		var frac: float = float(i) / 8.0
		var a: float = base_angle + lerpf(half_arc, -half_arc, frac)
		arc.add_point(origin + Vector2(cos(a), sin(a)) * radius)
	var parent_node := _owner.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(arc)
	else:
		_owner.add_child(arc)
	var aid: int = arc.get_instance_id()
	var tw := arc.create_tween()
	tw.tween_property(arc, "width", 0.4, 0.11)
	tw.parallel().tween_property(arc, "modulate:a", 0.0, 0.11)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(aid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _perform_geometric_hits() -> void:
	if not is_instance_valid(_owner) or _owner.get_tree() == null:
		return
	var origin: Vector2 = _owner.global_position
	var half_angle_rad: float = deg_to_rad(_attack_arc_deg * 0.5)
	var cos_threshold: float = cos(half_angle_rad)

	var caster_z: float = float(_owner.call("get_elevation_z")) if _owner.has_method("get_elevation_z") else 0.0
	var hit_z_min: float = 0.0
	var hit_z_max: float = 22.0
	if _active_step != null:
		if _active_step.relative_to_caster_z:
			hit_z_min = caster_z + _active_step.hit_z_min
			hit_z_max = caster_z + _active_step.hit_z_max
		else:
			hit_z_min = _active_step.hit_z_min
			hit_z_max = _active_step.hit_z_max

	var enemies := _owner.get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e in _hit_targets:
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		if not e.has_method("take_damage"):
			continue

		var to_enemy: Vector2 = (e as Node2D).global_position - origin
		var dist: float = to_enemy.length()
		var reach_bonus: float = float(e.call("get_reach_bonus")) if e.has_method("get_reach_bonus") else 0.0
		if dist > _attack_radius + reach_bonus:
			continue
		if dist > maxf(6.0, 8.0 + reach_bonus):
			var dir_to_enemy: Vector2 = to_enemy / dist
			if _attack_facing.dot(dir_to_enemy) < cos_threshold:
				continue

		var e_z_min: float = float(e.call("get_z_min")) if e.has_method("get_z_min") else 0.0
		var e_z_max: float = float(e.call("get_z_max")) if e.has_method("get_z_max") else 18.0
		if not ElevationComponent.overlaps_band(hit_z_min, hit_z_max, e_z_min, e_z_max):
			continue

		_hit_targets.append(e)
		var kb_dir: Vector2 = to_enemy.normalized() if dist > 0.01 else _attack_facing
		AudioManager.play_sfx(&"sword_enemy_hit")

		if _active_motion == AttackStep.MotionType.CROSS_SLASH and _is_dual_wielding():
			# Cross Slash: hit simultaneously with BOTH Main-Hand and Off-Hand weapons & procs!
			var main_wpn := _current_weapon
			var off_wpn := _get_offhand_weapon()
			if e.has_method("take_damage_packet"):
				e.take_damage_packet(_build_packet_for_weapon(main_wpn, kb_dir, e))
				e.take_damage_packet(_build_packet_for_weapon(off_wpn, kb_dir, e))
			else:
				var raw_dmg: int = maxi(1, int(roundf(float(_attack_base_dmg) * _attack_dmg_mult)))
				e.take_damage(raw_dmg, kb_dir, _attack_kb_mult)
		elif e.has_method("take_damage_packet"):
			e.take_damage_packet(_build_packet_for_weapon(_active_weapon_used, kb_dir, e))
		else:
			var raw_dmg: int = maxi(1, int(roundf(float(_attack_base_dmg) * _attack_dmg_mult)))
			e.take_damage(raw_dmg, kb_dir, _attack_kb_mult)

		var skills = _owner.get("skills") if is_instance_valid(_owner) else null
		if is_instance_valid(skills):
			var bf_rank: int = skills.get_rank(&"battle_frenzy")
			if bf_rank > 0 and randf() < (0.06 + 0.12 * float(bf_rank)):
				skills.apply_buff(&"battle_frenzy", 3.0 + float(bf_rank), {
					"aspd_pct": 0.10 + 0.10 * float(bf_rank),
					"atk_pct": 0.05 + 0.10 * float(bf_rank),
				})

	if hit_z_min <= 14.0:
		var prop_dmg: int = maxi(1, int(roundf(float(_attack_base_dmg) * _attack_dmg_mult)))
		DungeonPropHelper.hit_destructibles_in_area(
			_owner.get_tree(),
			origin,
			_attack_radius,
			prop_dmg,
			_attack_facing,
			cos_threshold,
			_hit_prop_ids
		)


func _build_packet_for_weapon(wpn: WeaponDataScript, knockback_dir: Vector2, target_node: Node = null) -> DamagePacket:
	var wpn_dmg: int = wpn.weapon_damage if wpn != null else 0
	var dmg: float = float(_attack_base_dmg + wpn_dmg) * _attack_dmg_mult
	var bonus_crit: float = _attack_bonus_crit
	var armor_pen: float = _attack_bonus_armor_pen

	var skills = _owner.get("skills") if is_instance_valid(_owner) else null
	if is_instance_valid(skills):
		var asn_rank: int = skills.get_rank(&"assassin")
		if asn_rank > 0 and is_instance_valid(target_node):
			var t_facing = target_node.get("facing_dir")
			if t_facing is Vector2 and (t_facing as Vector2) != Vector2.ZERO:
				if _attack_facing.dot((t_facing as Vector2).normalized()) > 0.25:
					dmg *= (1.0 + [0.0, 0.35, 0.60, 0.90][mini(asn_rank, 3)])
					bonus_crit += 0.10 * float(asn_rank)

		if skills.has_buff(&"divine_blessing"):
			bonus_crit = 1.0
			armor_pen += 8.0

	var packet := DamagePacket.create_physical(maxi(1, int(roundf(dmg))), knockback_dir, _attack_kb_mult, _owner)
	packet.armor_damage_mult = _attack_armor_mult
	packet.stun_duration = _attack_stun
	packet.hit_stop_duration = _attack_hit_stop
	packet.screen_shake_intensity = _attack_shake

	if is_instance_valid(_owner) and _owner.get("stats") != null:
		var owner_stats = _owner.get("stats")
		packet.crit_chance = clampf(owner_stats.get_crit_chance() + bonus_crit, 0.0, 1.0)
		packet.armor_pen = owner_stats.get_armor_pen() + armor_pen
		for elem in ElementType.ELEMENTAL_ONLY:
			var bonus_dmg: int = owner_stats.get_elemental_damage(elem)
			if bonus_dmg > 0:
				packet.add_elemental(elem, bonus_dmg)
	else:
		packet.armor_pen = armor_pen

	if wpn != null:
		if wpn.attack_element != ElementType.Element.PHYSICAL and wpn.elemental_bonus_damage > 0:
			packet.add_elemental(wpn.attack_element, wpn.elemental_bonus_damage)
			packet.primary_element = wpn.attack_element
		for proc in wpn.on_hit_procs:
			packet.add_proc(proc)
	return packet


func _spawn_thrust_vfx() -> void:
	if not is_instance_valid(_owner):
		return
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	var is_super: bool = _active_motion == AttackStep.MotionType.SUPER_THRUST
	var base_tint: Color = _weapon_element_vfx.get_slash_tint() if is_instance_valid(_weapon_element_vfx) else Color(0.75, 0.92, 1.0, 0.95)
	if base_tint == Color.WHITE:
		base_tint = Color(0.75, 0.92, 1.0, 0.95)
	var origin: Vector2 = _get_air_origin(Vector2(0.0, -10.0)) + _attack_facing * 8.0
	var lance_len: float = maxf(68.0, _attack_radius * 1.45) if is_super else maxf(46.0, _attack_radius * 0.85)
	var forward: Vector2 = _attack_facing
	var perp: Vector2 = Vector2(-forward.y, forward.x)

	# 1. Piercing spear-cone silhouette
	var lance := Polygon2D.new()
	var half_w: float = 8.0 if is_super else 6.0
	lance.polygon = PackedVector2Array([
		-forward * 4.0 + perp * (half_w * 0.45),
		forward * (lance_len * 0.25) + perp * half_w,
		forward * lance_len,
		forward * (lance_len * 0.25) - perp * half_w,
		-forward * 4.0 - perp * (half_w * 0.45),
	])
	lance.global_position = origin
	lance.color = Color(base_tint.r, base_tint.g, base_tint.b, 0.80)
	lance.z_index = 6
	lance.scale = Vector2(0.45, 1.0)
	host.add_child(lance)
	var lance_id: int = lance.get_instance_id()
	var ltw := lance.create_tween()
	ltw.tween_property(lance, "scale", Vector2(1.08, 0.75), 0.05)
	ltw.tween_property(lance, "scale", Vector2(1.18, 0.15), 0.10)
	ltw.parallel().tween_property(lance, "modulate:a", 0.0, 0.10)
	ltw.tween_callback(func() -> void:
		var n := instance_from_id(lance_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	# 2. Bright white inner core streak
	var core := Line2D.new()
	core.width = 3.8 if is_super else 3.0
	core.default_color = Color(1.0, 1.0, 1.0, 0.96)
	core.z_index = 7
	core.add_point(origin)
	core.add_point(origin + forward * lance_len)
	host.add_child(core)
	var core_id: int = core.get_instance_id()
	var ctw := core.create_tween()
	ctw.tween_property(core, "width", 0.4, 0.14)
	ctw.parallel().tween_property(core, "modulate:a", 0.0, 0.14)
	ctw.tween_callback(func() -> void:
		var n := instance_from_id(core_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	# 3. Guard shock-ring + flanking speed lines
	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = Color(base_tint.r, base_tint.g, base_tint.b, 0.85)
	ring.z_index = 6
	var ring_center: Vector2 = origin + forward * 10.0
	for i in range(13):
		var a: float = (float(i) / 12.0) * TAU
		ring.add_point(Vector2(cos(a) * 3.5, sin(a) * 9.5))
	ring.global_position = ring_center
	ring.rotation = forward.angle()
	host.add_child(ring)
	var ring_id: int = ring.get_instance_id()
	var rtw := ring.create_tween()
	rtw.tween_property(ring, "scale", Vector2(1.4, 1.65), 0.12)
	rtw.parallel().tween_property(ring, "modulate:a", 0.0, 0.12)
	rtw.tween_callback(func() -> void:
		var n := instance_from_id(ring_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	for side in [-1.0, 1.0]:
		var streak := Line2D.new()
		streak.width = 1.6
		streak.default_color = Color(1.0, 1.0, 1.0, 0.72)
		streak.z_index = 6
		var offset: Vector2 = perp * (side * 5.5) + forward * 6.0
		streak.add_point(origin + offset)
		streak.add_point(origin + offset + forward * (lance_len * 0.65))
		host.add_child(streak)
		var sid: int = streak.get_instance_id()
		var stw := streak.create_tween()
		stw.tween_property(streak, "position", forward * 10.0, 0.11)
		stw.parallel().tween_property(streak, "modulate:a", 0.0, 0.11)
		stw.tween_callback(func() -> void:
			var n := instance_from_id(sid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)


func _spawn_cross_slash_vfx() -> void:
	if not is_instance_valid(_owner):
		return
	for angle_offset in [-0.7, 0.7]:
		var line := Line2D.new()
		line.width = 4.0
		line.default_color = Color(1.0, 0.92, 0.72, 0.95)
		line.z_index = 6
		var center: Vector2 = _get_air_origin(Vector2(0.0, -10.0)) + _attack_facing * 20.0
		var dir: Vector2 = _attack_facing.rotated(angle_offset)
		line.add_point(center - dir * 18.0)
		line.add_point(center + dir * 18.0)
		var parent_node := _owner.get_parent()
		if is_instance_valid(parent_node):
			parent_node.add_child(line)
		else:
			_owner.add_child(line)
		var lid: int = line.get_instance_id()
		var tw := line.create_tween()
		tw.tween_property(line, "modulate:a", 0.0, 0.16)
		tw.tween_callback(func() -> void:
			var n := instance_from_id(lid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)


func _spawn_fist_vfx(facing_dir: Vector2) -> void:
	if not is_instance_valid(_owner):
		return
	var dir: Vector2 = facing_dir.normalized() if facing_dir != Vector2.ZERO else Vector2.RIGHT
	var origin: Vector2 = _get_air_origin(Vector2(0.0, -12.0)) + dir * 13.0
	var puff := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(10):
		var a: float = (float(i) / 10.0) * TAU
		pts.append(Vector2(cos(a) * 5.0, sin(a) * 4.0))
	puff.polygon = pts
	puff.color = Color(1.0, 0.94, 0.82, 0.88)
	puff.z_index = 6
	puff.global_position = origin
	puff.rotation = dir.angle()
	var parent_node := _owner.get_parent()
	var host: Node = parent_node if is_instance_valid(parent_node) else _owner
	host.add_child(puff)
	var puff_id: int = puff.get_instance_id()
	var tween := puff.create_tween()
	tween.tween_property(puff, "scale", Vector2(1.5, 1.5), 0.11)
	tween.parallel().tween_property(puff, "modulate:a", 0.0, 0.11)
	tween.tween_callback(func() -> void:
		var node := instance_from_id(puff_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)

	var arc := Line2D.new()
	arc.width = 2.6
	arc.default_color = Color(1.0, 0.96, 0.84, 0.90)
	arc.z_index = 6
	var arc_origin: Vector2 = _get_air_origin(Vector2(0.0, -12.0))
	var base_ang: float = dir.angle()
	for i in range(7):
		var frac: float = float(i) / 6.0
		var ang: float = base_ang + lerpf(-0.55, 0.55, frac)
		arc.add_point(arc_origin + Vector2(cos(ang), sin(ang)) * 18.0)
	host.add_child(arc)
	var arc_id: int = arc.get_instance_id()
	var atw := arc.create_tween()
	atw.tween_property(arc, "width", 0.5, 0.10)
	atw.parallel().tween_property(arc, "modulate:a", 0.0, 0.10)
	atw.tween_callback(func() -> void:
		var n := instance_from_id(arc_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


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
		_weapon_sprite.flip_h = (facing_dir.x < -0.1)
		_weapon_marker.position = Vector2(-6.0 if facing_dir.x < -0.1 else 6.0, -4.0)
		_weapon_marker.rotation = 0.0
		_update_melee_order(facing_dir)
		return

	if is_instance_valid(_weapon_sprite):
		_weapon_sprite.flip_h = false
		_weapon_sprite.flip_v = false
	if facing_dir.x < -0.1:
		_weapon_marker.position = Vector2(-7.0, -7.0)
		_weapon_marker.rotation = PI * 0.25
	else:
		_weapon_marker.position = Vector2(7.0, -7.0)
		_weapon_marker.rotation = PI * 0.75
	_update_back_offhand_visuals(facing_dir)
	_update_melee_order(facing_dir)


func revive(facing_dir: Vector2) -> void:
	state = CombatState.IDLE
	_attack_buffered = false
	_is_charging = false
	_charge_time = 0.0
	_charge_ready = false
	cancel_attack(facing_dir)


func cancel_attack(facing_dir: Vector2) -> void:
	_cleanup_attack_visuals()
	_stop_block_visual()
	_lunge_timer = 0.0
	_lunge_velocity = Vector2.ZERO
	_super_armor_active = false
	reset_combo()
	if state != CombatState.DEAD:
		state = CombatState.IDLE
	attack_phase = AttackPhase.NONE
	_apply_weapon_visual(_current_weapon)
	sheathe(facing_dir)


func on_death() -> void:
	_cleanup_attack_visuals()
	_stop_block_visual()
	_lunge_timer = 0.0
	_lunge_velocity = Vector2.ZERO
	_super_armor_active = false
	reset_combo()
	state = CombatState.DEAD
	attack_phase = AttackPhase.NONE
	_weapon_sprite.visible = false


func _trigger_jump_slam_impact() -> void:
	_slam_impacted = true
	_jump_slam_arc_z = 0.0
	if is_instance_valid(_sprite):
		_sprite.rotation = 0.0
	if not is_instance_valid(_owner) or _owner.get_tree() == null:
		return
	var origin: Vector2 = _owner.global_position + _attack_facing * 20.0
	var ring := SkillAoeRing.new()
	ring.global_position = origin
	ring.source_node = _owner
	ring.setup(0, _attack_radius, 0.32, Color(1.0, 0.56, 0.24, 1.0), 0.0)
	var parent_node := _owner.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(ring)
		_spawn_ground_cracks_and_dust(parent_node, origin, 8, 6, 1.25)
	else:
		_owner.add_child(ring)
		_spawn_ground_cracks_and_dust(_owner, origin, 8, 6, 1.25)
	for e in _owner.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var delta_pos: Vector2 = (e as Node2D).global_position - origin
		var reach_bonus: float = float(e.call("get_reach_bonus")) if e.has_method("get_reach_bonus") else 0.0
		if delta_pos.length() > _attack_radius + reach_bonus:
			continue
		# Ground shockwave hugs the floor [0, 12] — airborne enemies above 12px are not hit.
		var e_z_min: float = float(e.call("get_z_min")) if e.has_method("get_z_min") else 0.0
		var e_z_max: float = float(e.call("get_z_max")) if e.has_method("get_z_max") else 18.0
		if not ElevationComponent.overlaps_band(0.0, 12.0, e_z_min, e_z_max):
			continue
		var kb_dir: Vector2 = delta_pos.normalized() if delta_pos.length() > 0.01 else Vector2.RIGHT
		if e.has_method("take_damage_packet"):
			e.take_damage_packet(_build_packet_for_weapon(_active_weapon_used, kb_dir, e))
		elif e.has_method("take_damage"):
			var raw_dmg: int = maxi(1, int(roundf(float(_attack_base_dmg) * _attack_dmg_mult)))
			e.take_damage(raw_dmg, kb_dir, _attack_kb_mult)
	DungeonPropHelper.hit_destructibles_in_area(
		_owner.get_tree(),
		origin,
		_attack_radius,
		maxi(1, int(roundf(float(_attack_base_dmg) * _attack_dmg_mult)))
	)
	AudioManager.play_sfx(&"sword_enemy_hit", {"pitch_min": 0.60, "pitch_max": 0.72, "volume_db": -8.0})
	var cam := _owner.get_viewport().get_camera_2d() if _owner.get_viewport() != null else null
	if cam != null:
		HitFeedback.shake_camera_rumble(_owner.get_tree(), cam, maxf(2.5, _attack_shake), 0.20, 4)


func _apply_pass_through_enemies() -> void:
	_clear_pass_through_enemies()
	if not is_instance_valid(_owner) or not (_owner is PhysicsBody2D) or _owner.get_tree() == null:
		return
	var owner_body := _owner as PhysicsBody2D
	for e in _owner.get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is PhysicsBody2D:
			var eb := e as PhysicsBody2D
			owner_body.add_collision_exception_with(eb)
			_pass_through_bodies.append(eb)


func _clear_pass_through_enemies() -> void:
	if _pass_through_bodies.is_empty():
		return
	if is_instance_valid(_owner) and _owner is PhysicsBody2D:
		var owner_body := _owner as PhysicsBody2D
		for eb in _pass_through_bodies:
			if is_instance_valid(eb):
				owner_body.remove_collision_exception_with(eb)
	_pass_through_bodies.clear()


func _get_owner_z() -> float:
	if is_instance_valid(_owner) and _owner.has_method("get_elevation_z"):
		return float(_owner.call("get_elevation_z"))
	return 0.0


func _get_air_origin(base_offset: Vector2 = Vector2(0.0, -10.0)) -> Vector2:
	return _owner.global_position + base_offset - Vector2(0.0, _get_owner_z() + _jump_slam_arc_z)


func _is_owner_airborne() -> bool:
	if not is_instance_valid(_owner):
		return false
	var elev = _owner.get("elevation")
	return is_instance_valid(elev) and elev.is_airborne()


func _apply_air_attack_hop() -> void:
	if not _is_owner_airborne() or _air_attack_stall_used:
		return
	_air_attack_stall_used = true
	var elev = _owner.get("elevation")
	if is_instance_valid(elev) and elev.z_velocity < 20.0:
		elev.z_velocity = 20.0


func _update_air_hang_time() -> void:
	if not is_instance_valid(_owner):
		return
	var elev = _owner.get("elevation")
	if not is_instance_valid(elev):
		return
	if not elev.is_airborne():
		_air_attack_stall_used = false
		elev.gravity_scale = 1.0
		return
	if is_attacking() and attack_phase == AttackPhase.ACTIVE and elev.z_velocity <= 28.0:
		elev.gravity_scale = 0.65
	else:
		elev.gravity_scale = 1.0


func _cleanup_attack_visuals() -> void:
	_clear_pass_through_enemies()
	_slam_impacted = false
	_jump_slam_arc_z = 0.0
	_pending_lunge_velocity = Vector2.ZERO
	_pending_lunge_dur = 0.0
	if is_instance_valid(_owner):
		var elev = _owner.get("elevation")
		if is_instance_valid(elev):
			elev.gravity_scale = 1.0
	if is_instance_valid(_back_offhand_marker):
		_back_offhand_marker.visible = false
	if is_instance_valid(_sprite):
		_sprite.position.x = 0.0
		_sprite.rotation = 0.0
		_sprite.scale = _default_sprite_scale
	if is_instance_valid(_weapon_sprite):
		_weapon_sprite.flip_v = false
	if is_instance_valid(_melee_hitbox):
		_melee_hitbox.set_deferred("monitoring", false)
	if is_instance_valid(_melee_shape):
		_melee_shape.set_deferred("disabled", true)
	if is_instance_valid(_melee_visual):
		_melee_visual.visible = false
		_melee_visual.stop()
		_melee_visual.position = _default_visual_pos
		_melee_visual.rotation = _default_visual_rot
		_melee_visual.scale = _default_visual_scale
	_hit_targets.clear()
	_hit_prop_ids.clear()


func _update_melee_order(facing_dir: Vector2) -> void:
	var facing_up: bool = absf(facing_dir.y) > absf(facing_dir.x) and facing_dir.y < 0.0
	if is_instance_valid(_back_rig):
		_back_rig.update_facing(facing_dir)
	if is_instance_valid(_back_shield_sprite):
		_back_shield_sprite.z_index = 1 if facing_up else -1
	if is_instance_valid(_melee_pivot):
		_melee_pivot.z_index = 2 if facing_up else 0
	if is_instance_valid(_weapon_element_vfx):
		_weapon_element_vfx.visible = is_attacking() or facing_up
	var melee_behind: bool
	if is_attacking():
		melee_behind = facing_dir.y < 0.0
	else:
		melee_behind = not facing_up

	if melee_behind:
		if _melee_pivot.get_index() > _sprite.get_index():
			_owner.move_child(_melee_pivot, _sprite.get_index())
	else:
		if _sprite.get_index() > _melee_pivot.get_index():
			_owner.move_child(_sprite, _melee_pivot.get_index())


func _has_shield_equipped() -> bool:
	if not is_instance_valid(_owner) or _owner.get("equipment") == null:
		return false
	var eq = _owner.equipment
	return eq.has_method("has_shield_equipped") and eq.has_shield_equipped()


func _get_equipped_shield() -> ShieldDataScript:
	if not is_instance_valid(_owner) or _owner.get("equipment") == null:
		return null
	var eq = _owner.equipment
	return eq.get_equipped_shield() if eq.has_method("get_equipped_shield") else null


func _is_dual_wielding() -> bool:
	if not is_instance_valid(_owner) or _owner.get("equipment") == null:
		return false
	var eq = _owner.equipment
	return eq.has_method("is_dual_wielding") and eq.is_dual_wielding()


func _get_offhand_weapon() -> WeaponDataScript:
	if not is_instance_valid(_owner) or _owner.get("equipment") == null:
		return null
	var eq = _owner.equipment
	return eq.get_offhand_weapon() if eq.has_method("get_offhand_weapon") else null
