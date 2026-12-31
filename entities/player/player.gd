extends CharacterBody2D
class_name Player

const HitFeedback = preload("res://components/hit_feedback.gd")
const StatsComponent = preload("res://components/stats_component.gd")
const StatusEffectComponent = preload("res://components/status_effect_component.gd")
const HitComboComponent = preload("res://components/hit_combo_component.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const DamageResult = preload("res://combat/damage_result.gd")
const DamageResolver = preload("res://combat/damage_resolver.gd")
const CombatAudio = preload("res://combat/combat_audio.gd")
const FloatingDamageNumber = preload("res://combat/vfx/floating_damage_number.gd")
const PlayerAnimator = preload("res://entities/player/player_animator.gd")
const PlayerCombat = preload("res://entities/player/player_combat.gd")
const PlayerEquipment = preload("res://entities/player/player_equipment.gd")
const PlayerInventory = preload("res://entities/player/player_inventory.gd")
const PlayerProgression = preload("res://entities/player/player_progression.gd")
const PlayerSkills = preload("res://entities/player/player_skills.gd")
const PlayerConsumables = preload("res://entities/player/player_consumables.gd")
const SkillExecutor = preload("res://skills/skill_executor.gd")
const SkillData = preload("res://skills/skill_data.gd")
const SkillDatabase = preload("res://skills/skill_database.gd")
const SkillTargetReticle = preload("res://skills/skill_target_reticle.gd")
const LevelUpRing = preload("res://combat/vfx/level_up_ring.gd")
const ItemData = preload("res://items/item_data.gd")
const WeaponData = preload("res://items/weapon_data.gd")
const GemRegistry = preload("res://items/gem_registry.gd")
const ElementType = preload("res://combat/element_type.gd")
const ElevationComponent = preload("res://components/elevation_component.gd")
const WaterFishHelper = preload("res://world/props/water_fish_helper.gd")
const FishRegistry = preload("res://items/fish_registry.gd")
const TeleportWarpShader = preload("res://assets/shaders/teleport_warp.gdshader")

signal health_changed(current_hp: int, max_hp: int)
signal mana_changed(current_mp: int, max_mp: int)
signal died

@export var max_hp: int = 25
@export var max_mp: int = 20
@export var defense: int = 0
@export var invincibility_duration: float = 0.6
@export var hurt_knockback_strength: float = 160.0
@export var hurt_knockback_decay: float = 700.0
@export var move_speed: float = 120.0
@export var dash_speed: float = 320.0
@export var dash_duration: float = 0.14
@export var dash_cooldown: float = 0.45
@export var attack_duration: float = 0.16
@export var attack_cooldown: float = 0.28
@export var attack_damage: int = 0
@export var base_attack_speed: float = 0.90
@export var weapon_swing_arc: float = 2.7
@export var walk_anim_speed_scale: float = 2.0
@export var dash_anim_speed_scale: float = 4.0
@export_group("Jump")
@export var jump_velocity: float = 165.0
@export var jump_gravity: float = 520.0
@export var jump_body_height: float = 18.0
@export var starting_weapon: WeaponData
@export var starting_inventory: Array[ItemData] = []
## Temporary testing flag: grants 3 Small gems of each element + 1000g so the town Elemental Altar can be tested immediately.
@export var grant_test_gem_bundle: bool = true
## Temporary testing flag: grants a Wooden Fishing Rod and starter baits so fishing can be tested near any water.
@export var grant_test_fishing_bundle: bool = true
## Temporary testing flag: grants core weapons and shields so all combat styles can be tested immediately.
@export var grant_test_weapons_bundle: bool = true

@export_group("Level Up Skill")
@export var level_up_spin_duration: float = 0.6
@export var level_up_spin_step_interval: float = 0.04
@export var level_up_glow_color: Color = Color(2.4, 2.0, 0.65, 1.0)
@export var level_up_ring_radius: float = 120.0
@export var level_up_ring_duration: float = 0.55
@export var level_up_shake_intensity: float = 4.5
@export var level_up_shake_duration: float = 0.42

@onready var sprite: AnimatedSprite2D = $CharacterSprite
@onready var melee_pivot: Node2D = $MeleePivot
@onready var melee_hitbox: Area2D = $MeleePivot/MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleePivot/MeleeHitbox/HitboxShape
@onready var melee_visual: AnimatedSprite2D = $MeleePivot/SlashVisual
@onready var weapon_marker: Marker2D = $MeleePivot/Marker2D
@onready var weapon_sprite: Sprite2D = $MeleePivot/Marker2D/WeaponSprite
@onready var stats: StatsComponent = $StatsComponent
@onready var equipment: PlayerEquipment = $PlayerEquipment
@onready var inventory: PlayerInventory = $PlayerInventory
@onready var progression: PlayerProgression = $PlayerProgression
@onready var skills: PlayerSkills = $PlayerSkills

var facing_dir: Vector2 = Vector2.RIGHT
var hp: int = 0
var mp: int = 0

var _is_dead: bool = false
var _input_enabled: bool = true
var _invincibility_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO

var _is_dashing: bool = false
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_timer: float = 0.0
var _dash_speed_active: float = 320.0
var _last_input_dir: Vector2 = Vector2.ZERO
var _mp_regen_accum: float = 0.0
var _hp_regen_accum: float = 0.0
const _SPIN_DIRS: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]

var _dash_ignored_bodies: Array[PhysicsBody2D] = []
var _pass_through_timer: float = 0.0
var _level_up_tween: Tween = null
var _is_level_up_spinning: bool = false
var _level_up_spin_timer: float = 0.0
var _level_up_step_timer: float = 0.0
var _level_up_dir_index: int = 0

var _animator := PlayerAnimator.new()
var _combat := PlayerCombat.new()
var status_effects: StatusEffectComponent = null
var hit_combo: HitComboComponent = null
var consumables: PlayerConsumables = null
var elevation: ElevationComponent = null
var _base_sprite_y: float = -14.0
var _base_pivot_y: float = -14.0
var _base_back_rig_y: float = -14.0
var _base_sprite_scale: Vector2 = Vector2(0.8, 0.8)
var _base_shadow_alpha: float = 0.36
var _back_equipment_rig: Node2D = null
var _warp_visual_active: bool = false
var _warp_shader_mat: ShaderMaterial = null
var _warp_base_pivot_rot: float = 0.0

const RETICLE_MOVE_SPEED: float = 195.0
var _is_aiming_skill: bool = false
var _aim_slot_index: int = -1
var _aim_skill_id: StringName = &""
var _aim_action: StringName = &""
var _aim_offset: Vector2 = Vector2.ZERO
var _aim_max_range: float = 150.0
var _aim_last_mouse_hd: Vector2 = Vector2.ZERO
var _aim_reticle: SkillTargetReticle = null
var _aim_attack_suppress_timer: float = 0.0


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("player")
	stats.set_base_stats(max_hp, attack_damage, move_speed, defense, base_attack_speed, 0.0, max_mp)
	stats.max_hp_changed.connect(_on_max_hp_changed)
	stats.max_mp_changed.connect(_on_max_mp_changed)
	progression.setup(stats)
	progression.level_up.connect(_on_level_up)
	equipment.setup(stats)
	inventory.setup(equipment, stats)
	equipment.equipment_changed.connect(_on_equipment_changed)
	if is_instance_valid(skills):
		skills.setup(self, progression, stats)
		skills.skills_changed.connect(_on_skills_changed)

	hp = get_max_hp()
	mp = get_max_mp()
	health_changed.emit(hp, get_max_hp())
	mana_changed.emit(mp, get_max_mp())

	_animator.setup(sprite, walk_anim_speed_scale, dash_anim_speed_scale)
	_combat.setup(self, sprite, melee_pivot, melee_hitbox, melee_shape, melee_visual, weapon_marker, weapon_sprite)
	_setup_elevation()
	status_effects = get_node_or_null("StatusEffectComponent") as StatusEffectComponent
	if status_effects == null:
		status_effects = StatusEffectComponent.new()
		status_effects.name = "StatusEffectComponent"
		add_child(status_effects)
	status_effects.setup(self)
	hit_combo = get_node_or_null("HitComboComponent") as HitComboComponent
	if hit_combo == null:
		hit_combo = HitComboComponent.new()
		hit_combo.name = "HitComboComponent"
		add_child(hit_combo)
	consumables = get_node_or_null("PlayerConsumables") as PlayerConsumables
	if consumables == null:
		consumables = PlayerConsumables.new()
		consumables.name = "PlayerConsumables"
		add_child(consumables)
	consumables.setup(self, inventory, stats, status_effects)
	if starting_weapon != null:
		equip_item(starting_weapon)
	else:
		_combat.set_weapon(null)
	for starter_item in starting_inventory:
		if starter_item != null:
			inventory.add_item(starter_item)
	_grant_starter_teleport_scrolls()
	if grant_test_gem_bundle:
		_grant_starter_gem_bundle()
	if grant_test_fishing_bundle:
		_grant_starter_fishing_bundle()
	if grant_test_weapons_bundle:
		_grant_starter_weapons_bundle()
	_combat.sheathe(facing_dir)
	_animator.update_movement(false, false, facing_dir, _dash_dir)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _is_level_up_spinning:
		_update_timers(delta)
		_update_level_up_spin(delta)
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if not _input_enabled:
		velocity = Vector2.ZERO
		if not _warp_visual_active:
			_update_elevation(delta)
			_combat.update(delta, facing_dir, stats.get_attack_damage(), stats.get_attack_speed())
			var disabled_atk_state: int = int(_combat.state) if _combat.is_attacking() else 0
			var disabled_z_vel: float = elevation.z_velocity if is_instance_valid(elevation) else 0.0
			_animator.update_movement(false, false, facing_dir, _dash_dir, disabled_atk_state, _combat.get_attack_facing(), _combat.get_attack_phase(), _combat.get_attack_phase_progress(), is_airborne(), disabled_z_vel, delta)
			_sync_elevation_visuals()
		return

	_update_timers(delta)
	_update_elevation(delta)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, hurt_knockback_decay * delta)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_last_input_dir = input_dir

	if _is_aiming_skill:
		_combat.update(delta, facing_dir, stats.get_attack_damage(), stats.get_attack_speed(), false)
		_update_skill_aiming(delta, input_dir)
		velocity = _knockback_velocity
		move_and_slide()
		var aim_z_vel: float = elevation.z_velocity if is_instance_valid(elevation) else 0.0
		_animator.update_movement(false, false, facing_dir, _dash_dir, 0, Vector2.ZERO, 0, 0.0, is_airborne(), aim_z_vel, delta)
		_sync_elevation_visuals()
		return

	if input_dir != Vector2.ZERO and not _is_dashing:
		facing_dir = input_dir.normalized()

	if InputMap.has_action("jump") and Input.is_action_just_pressed("jump"):
		try_jump()

	_combat.update(delta, facing_dir, stats.get_attack_damage(), stats.get_attack_speed(), input_dir != Vector2.ZERO)

	if is_instance_valid(skills) and _combat.can_cancel_action():
		if Input.is_action_just_pressed("skill_slot_1"):
			_handle_skill_slot_press(0)
		elif Input.is_action_just_pressed("skill_slot_2"):
			_handle_skill_slot_press(1)
		elif Input.is_action_just_pressed("skill_slot_3"):
			_handle_skill_slot_press(2)
		elif Input.is_action_just_pressed("skill_slot_4"):
			_handle_skill_slot_press(3)

	if is_instance_valid(consumables):
		if InputMap.has_action("quick_potion_1") and Input.is_action_just_pressed("quick_potion_1"):
			consumables.try_use_quick_slot(0)
		elif InputMap.has_action("quick_potion_2") and Input.is_action_just_pressed("quick_potion_2"):
			consumables.try_use_quick_slot(1)

	var block_held: bool = InputMap.has_action("block") and Input.is_action_pressed("block")
	_combat.update_block_input(block_held, facing_dir)

	if _aim_attack_suppress_timer > 0.0:
		_aim_attack_suppress_timer = maxf(0.0, _aim_attack_suppress_timer - delta)

	if has_fishing_rod_equipped():
		if Input.is_action_just_pressed("attack") and _aim_attack_suppress_timer <= 0.0:
			try_cast_fishing_rod()
	elif not _combat.is_blocking() and _aim_attack_suppress_timer <= 0.0:
		if is_instance_valid(skills) and skills.get_rank(&"charge_slash") > 0:
			if Input.is_action_just_pressed("attack"):
				_combat.begin_charge()
			elif Input.is_action_pressed("attack"):
				_combat.update_charge(delta)
			elif Input.is_action_just_released("attack"):
				_combat.release_charge(facing_dir, stats.get_attack_damage(), stats.get_attack_speed())
		elif Input.is_action_just_pressed("attack"):
			_combat.request_attack(facing_dir, stats.get_attack_damage(), stats.get_attack_speed())

	if _is_dashing:
		velocity = _dash_dir * _dash_speed_active
	elif _combat.is_lunging():
		velocity = _combat.get_lunge_velocity() + _knockback_velocity
	elif _combat.is_blocking() or _combat.is_in_hitstun():
		velocity = _knockback_velocity
	else:
		var move_mult: float = status_effects.get_move_speed_multiplier() if is_instance_valid(status_effects) else 1.0
		if is_instance_valid(skills) and skills.has_buff(&"blade_storm_spin"):
			move_mult *= 0.60
		if is_instance_valid(inventory):
			move_mult *= inventory.get_weight_move_speed_multiplier()
		var dev_node := get_node_or_null("/root/DevTools")
		if is_instance_valid(dev_node) and dev_node.has_method("get_speed_multiplier"):
			move_mult *= dev_node.get_speed_multiplier()
		velocity = input_dir * (stats.get_move_speed() * move_mult) + _knockback_velocity
	move_and_slide()
	var atk_state: int = int(_combat.state) if _combat.is_attacking() else 0
	var z_vel: float = elevation.z_velocity if is_instance_valid(elevation) else 0.0
	_animator.update_movement(input_dir != Vector2.ZERO or _is_dashing, _is_dashing, facing_dir, _dash_dir, atk_state, _combat.get_attack_facing(), _combat.get_attack_phase(), _combat.get_attack_phase_progress(), is_airborne(), z_vel, delta)
	_sync_elevation_visuals()


func get_max_hp() -> int:
	return stats.get_max_hp() if is_instance_valid(stats) else max_hp


func get_max_mp() -> int:
	var base_val: int = stats.get_max_mp() if is_instance_valid(stats) else max_mp
	var bonus: int = skills.get_max_mp_bonus() if is_instance_valid(skills) else 0
	return maxi(0, base_val + bonus)


func has_mp(amount: int) -> bool:
	return mp >= amount


func spend_mp(amount: int) -> void:
	if amount <= 0:
		return
	mp = maxi(0, mp - amount)
	mana_changed.emit(mp, get_max_mp())


func restore_hp(amount: int) -> void:
	if amount <= 0 or _is_dead:
		return
	var cap: int = get_max_hp()
	var next_hp: int = mini(cap, hp + amount)
	if next_hp != hp:
		hp = next_hp
		health_changed.emit(hp, cap)


func restore_mp(amount: int) -> void:
	if amount <= 0:
		return
	var cap: int = get_max_mp()
	var next_mp: int = mini(cap, mp + amount)
	if next_mp != mp:
		mp = next_mp
		mana_changed.emit(mp, cap)


func execute_skill(skill_id: StringName, rank: int) -> bool:
	if skill_id == &"dash":
		if _is_dashing:
			return false
		var speed: float = dash_speed + float(maxi(0, rank - 1)) * 27.5
		_start_dash(_last_input_dir, speed)
		return true
	return SkillExecutor.execute(self, skill_id, rank, _last_input_dir)


func execute_skill_at(skill_id: StringName, rank: int, target_world_pos: Vector2) -> bool:
	return SkillExecutor.execute_at(self, skill_id, rank, target_world_pos)


func is_aiming_skill() -> bool:
	return _is_aiming_skill


func cancel_skill_aim() -> void:
	if not _is_aiming_skill:
		return
	_is_aiming_skill = false
	_aim_slot_index = -1
	_aim_skill_id = &""
	_aim_action = &""
	_aim_offset = Vector2.ZERO
	if is_instance_valid(_aim_reticle):
		_aim_reticle.queue_free()
	_aim_reticle = null


func _handle_skill_slot_press(slot_index: int) -> void:
	if not is_instance_valid(skills) or not skills.can_cast_slot(slot_index):
		return
	var skill_id: StringName = skills.get_slot_skill(slot_index)
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill != null and skill.is_ground_targeted:
		_begin_skill_aim(slot_index, skill)
		return
	skills.try_cast_slot(slot_index)


func _begin_skill_aim(slot_index: int, skill: SkillData) -> void:
	cancel_skill_aim()
	_is_aiming_skill = true
	_aim_slot_index = slot_index
	_aim_skill_id = skill.id
	_aim_action = StringName("skill_slot_%d" % (slot_index + 1))
	_aim_offset = Vector2.ZERO
	_aim_max_range = maxf(24.0, skill.max_cast_range)
	_aim_last_mouse_hd = _get_hd_mouse_position()

	var reticle := SkillTargetReticle.new()
	var parent_node := get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(reticle)
	reticle.setup(self, skill.target_radius, _aim_max_range, skill.accent_color)
	reticle.update_target(global_position, false)
	_aim_reticle = reticle


func _update_skill_aiming(delta: float, input_dir: Vector2) -> void:
	if Input.is_action_just_pressed(&"ui_cancel") or (InputMap.has_action("block") and Input.is_action_just_pressed("block")):
		cancel_skill_aim()
		return

	# Keyboard steering with movement keys
	if input_dir != Vector2.ZERO:
		_aim_offset = (_aim_offset + input_dir.normalized() * RETICLE_MOVE_SPEED * delta).limit_length(_aim_max_range)

	# Mouse steering when cursor moves/drags (stationary mouse never pulls reticle off player)
	var cur_mouse_hd: Vector2 = _get_hd_mouse_position()
	if cur_mouse_hd.distance_squared_to(_aim_last_mouse_hd) > 4.0:
		_aim_last_mouse_hd = cur_mouse_hd
		var mouse_world: Vector2 = _hd_screen_to_world(cur_mouse_hd)
		_aim_offset = (mouse_world - global_position).limit_length(_aim_max_range)

	if _aim_offset.length_squared() > 16.0:
		facing_dir = _aim_offset.normalized()

	var target_world: Vector2 = global_position + _aim_offset
	if is_instance_valid(_aim_reticle):
		_aim_reticle.update_target(target_world, _aim_offset.length() >= _aim_max_range - 1.0)

	# Release skill hotkey or press attack to cast at reticle (or at feet if not dragged)
	if (_aim_action != &"" and Input.is_action_just_released(_aim_action)) or Input.is_action_just_pressed("attack"):
		_confirm_skill_aim()


func _confirm_skill_aim() -> void:
	if not _is_aiming_skill:
		return
	var slot_idx: int = _aim_slot_index
	var target_world: Vector2 = global_position + _aim_offset
	_aim_attack_suppress_timer = 0.12
	cancel_skill_aim()
	if is_instance_valid(skills) and slot_idx >= 0:
		skills.try_cast_slot_at(slot_idx, target_world)


func _get_hd_mouse_position() -> Vector2:
	var root_vp := get_tree().root if get_tree() != null else null
	if root_vp != null:
		return root_vp.get_mouse_position()
	return get_viewport().get_mouse_position() if get_viewport() != null else Vector2.ZERO


func _hd_screen_to_world(hd_pos: Vector2) -> Vector2:
	var main_node := get_tree().current_scene
	if is_instance_valid(main_node) and main_node.has_method("get_world_viewport"):
		var world_vp := main_node.call("get_world_viewport") as SubViewport
		var vp_container := main_node.get("world_viewport_container") as Control
		if is_instance_valid(world_vp) and is_instance_valid(vp_container):
			var rect: Rect2 = vp_container.get_global_rect()
			if rect.size.x > 0.0 and rect.size.y > 0.0:
				var uv: Vector2 = (hd_pos - rect.position) / rect.size
				var canvas_pos: Vector2 = uv * world_vp.get_visible_rect().size
				return world_vp.get_canvas_transform().affine_inverse() * canvas_pos
	return get_global_mouse_position()


func equip_item(item: ItemData) -> ItemData:
	return equipment.equip(item) if is_instance_valid(equipment) else null


func unequip_slot(slot: ItemData.EquipSlot) -> ItemData:
	return equipment.unequip(slot) if is_instance_valid(equipment) else null


func gain_exp(amount: int) -> void:
	if is_instance_valid(progression):
		progression.gain_exp(amount)


func register_combo_hit() -> void:
	if not _is_dead and is_instance_valid(hit_combo):
		hit_combo.register_hit()


func get_combo_exp_multiplier() -> float:
	if is_instance_valid(hit_combo):
		return hit_combo.get_exp_multiplier()
	return 1.0


func set_input_enabled(enabled: bool) -> void:
	if not enabled:
		cancel_skill_aim()
	_input_enabled = enabled
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO


func is_dead() -> bool:
	return _is_dead


func _setup_elevation() -> void:
	elevation = get_node_or_null("ElevationComponent") as ElevationComponent
	if elevation == null:
		elevation = ElevationComponent.new()
		elevation.name = "ElevationComponent"
		add_child(elevation)
	elevation.body_height = jump_body_height
	elevation.gravity = jump_gravity
	elevation.shadow_radius_x = 9.0
	elevation.shadow_radius_y = 4.0
	elevation.auto_apply_gravity = true
	if is_instance_valid(sprite):
		_base_sprite_y = sprite.position.y
		_base_sprite_scale = sprite.scale
	if is_instance_valid(melee_pivot):
		_base_pivot_y = melee_pivot.position.y
	_back_equipment_rig = get_node_or_null("BackEquipmentRig") as Node2D
	if is_instance_valid(_back_equipment_rig):
		_base_back_rig_y = _back_equipment_rig.position.y
	_base_shadow_alpha = elevation.shadow_color.a
	elevation.elevation_changed.connect(_on_elevation_changed)
	elevation.landed.connect(_on_elevation_landed)
	_on_elevation_changed(elevation.z)


func _update_elevation(delta: float) -> void:
	if not is_instance_valid(elevation):
		return
	elevation.update_physics(delta)


func _on_elevation_changed(_new_z: float) -> void:
	_sync_elevation_visuals()


func _on_elevation_landed(_impact_speed: float) -> void:
	_animator.notify_landed()
	_combat.on_landed()


func _sync_elevation_visuals() -> void:
	if _warp_visual_active:
		return
	var total_z: float = get_elevation_z() + _combat.get_extra_visual_z()
	if is_instance_valid(sprite):
		sprite.position.y = _base_sprite_y - total_z
	if is_instance_valid(melee_pivot):
		melee_pivot.position.y = _base_pivot_y - total_z
	if is_instance_valid(_back_equipment_rig):
		_back_equipment_rig.position.y = _base_back_rig_y - total_z


func try_jump() -> bool:
	if _is_dead or not _input_enabled or not is_instance_valid(elevation):
		return false
	if elevation.is_airborne():
		return false
	if _is_dashing or _combat.is_blocking() or _combat.is_in_hitstun():
		return false
	elevation.jump(jump_velocity)
	_animator.notify_jump()
	_sync_elevation_visuals()
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"player_dash", {"pitch_min": 1.18, "pitch_max": 1.30, "volume_db": -8.0})
	return true


func get_elevation_z() -> float:
	return elevation.z if is_instance_valid(elevation) else 0.0


func is_airborne() -> bool:
	return elevation.is_airborne() if is_instance_valid(elevation) else false


func get_z_min() -> float:
	return elevation.get_z_min() if is_instance_valid(elevation) else 0.0


func get_z_max() -> float:
	return elevation.get_z_max() if is_instance_valid(elevation) else jump_body_height


func revive() -> void:
	cancel_skill_aim()
	clear_warp_visual_state()
	_is_dead = false
	_is_dashing = false
	_is_level_up_spinning = false
	_invincibility_timer = 0.0
	_knockback_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_clear_dash_pass_through()
	if is_instance_valid(status_effects):
		status_effects.clear_all()
	if is_instance_valid(hit_combo):
		hit_combo.reset_combo()
	if is_instance_valid(consumables):
		consumables.clear_all()
	if is_instance_valid(sprite):
		sprite.modulate = Color.WHITE
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle_down"):
			sprite.play(&"idle_down")
			sprite.pause()
			sprite.frame = 0
	if is_instance_valid(weapon_sprite):
		weapon_sprite.visible = true
	_animator.revive()
	_combat.revive(facing_dir)
	_animator.update_movement(false, false, facing_dir, _dash_dir)
	hp = get_max_hp()
	mp = get_max_mp()
	health_changed.emit(hp, get_max_hp())
	mana_changed.emit(mp, get_max_mp())
	set_input_enabled(true)


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	var packet := DamagePacket.create_physical(amount, knockback_dir)
	take_damage_packet(packet)


func take_damage_packet(packet: DamagePacket) -> DamageResult:
	if _is_dead or hp <= 0 or packet == null:
		return DamageResult.new()
	var dev_node := get_node_or_null("/root/DevTools")
	var is_dev_invincible: bool = is_instance_valid(dev_node) and dev_node.has_method("is_invincible") and dev_node.is_invincible()
	if not packet.is_dot and (_is_dashing or _invincibility_timer > 0.0):
		return DamageResult.new()

	var def_val: int = stats.get_defense() if is_instance_valid(stats) else defense
	var resists: Dictionary = stats.get_all_resistances() if is_instance_valid(stats) else {}
	var taken_mult: float = status_effects.get_damage_taken_multiplier() if is_instance_valid(status_effects) else 1.0
	if is_instance_valid(skills) and skills.has_buff(&"berserk"):
		taken_mult *= 2.0
	var result: DamageResult = DamageResolver.resolve(packet, def_val, resists, [], taken_mult)
	if result.total_damage <= 0:
		return result

	var was_blocked: bool = false
	var negate_kb: bool = false
	if not packet.is_dot and _combat.is_blocking():
		var block_res: Dictionary = _combat.resolve_incoming_block(packet.knockback_dir, result.total_damage, packet.source)
		if bool(block_res.get("blocked", false)):
			was_blocked = true
			result.total_damage = int(block_res.get("damage", result.total_damage))
			negate_kb = bool(block_res.get("negate_knockback", false))
			if bool(block_res.get("parried", false)) or result.total_damage <= 0:
				FloatingDamageNumber.spawn_player_callout(
					get_parent() if is_instance_valid(get_parent()) else self,
					global_position + Vector2(0.0, -get_elevation_z()),
					"PARRY!" if bool(block_res.get("parried", false)) else "BLOCKED",
					Color(0.55, 0.88, 1.0, 1.0)
				)
				return result

	if is_instance_valid(skills) and not packet.is_dot:
		# 1. Deflection Stance (Perfect Block or HP->MP redirect)
		if skills.has_buff(&"deflection"):
			var def_data: Dictionary = skills.get_buff_data(&"deflection")
			var pb_end: float = float(def_data.get("perfect_until", 0.0))
			var now_sec: float = float(Time.get_ticks_msec()) * 0.001
			if now_sec <= pb_end:
				restore_hp(maxi(2, int(roundf(float(result.total_damage) * 0.5))))
				restore_mp(maxi(4, int(roundf(float(result.total_damage) * 0.5))))
				AudioManager.play_sfx(&"level_up", {"pitch_min": 1.3, "pitch_max": 1.45, "volume_db": -6.0})
				if is_instance_valid(packet.source) and packet.source.has_method("apply_slow"):
					packet.source.apply_slow(0.25, 1.5)
				FloatingDamageNumber.spawn_player_callout(
					get_parent() if is_instance_valid(get_parent()) else self,
					global_position + Vector2(0.0, -get_elevation_z()),
					"DEFLECT!",
					Color(0.45, 0.92, 1.0, 1.0)
				)
				result.total_damage = 0
				return result
			elif mp > 0:
				var mp_needed: int = maxi(1, int(ceil(float(result.total_damage) * 0.5)))
				var mp_used: int = mini(mp, mp_needed)
				spend_mp(mp_used)
				result.total_damage = maxi(0, result.total_damage - mp_used * 2)
				if result.total_damage <= 0:
					FloatingDamageNumber.spawn_player_callout(
						get_parent() if is_instance_valid(get_parent()) else self,
						global_position + Vector2(0.0, -get_elevation_z()),
						"MANA GUARD",
						Color(0.45, 0.78, 1.0, 1.0)
					)
					return result

		# 2. Guardian Barrier absorption
		if skills.has_buff(&"guardian"):
			var g_data: Dictionary = skills.get_buff_data(&"guardian")
			var shield_hp: int = int(g_data.get("shield_hp", 0))
			if shield_hp > 0:
				var absorbed: int = mini(shield_hp, result.total_damage)
				shield_hp -= absorbed
				g_data["shield_hp"] = shield_hp
				result.total_damage -= absorbed
				if shield_hp <= 0:
					skills.remove_buff(&"guardian")
				if result.total_damage <= 0:
					FloatingDamageNumber.spawn_player_callout(
						get_parent() if is_instance_valid(get_parent()) else self,
						global_position + Vector2(0.0, -get_elevation_z()),
						"ABSORBED",
						Color(0.95, 0.84, 0.38, 1.0)
					)
					return result

		# 3. Damage Reflection passive
		var refl_rank: int = skills.get_rank(&"damage_reflection")
		if refl_rank > 0 and packet.primary_element == DamagePacket.ElementType.Element.PHYSICAL:
			if is_instance_valid(packet.source) and packet.source.has_method("take_damage"):
				var chance: float = 0.10 + 0.15 * float(refl_rank)
				if randf() < chance:
					var pct: float = 0.15 + 0.25 * float(refl_rank)
					var refl_dmg: int = maxi(1, int(roundf(float(result.total_damage) * pct)))
					var push_dir: Vector2 = ((packet.source as Node2D).global_position - global_position).normalized() if packet.source is Node2D else Vector2.ZERO
					packet.source.take_damage(refl_dmg, push_dir)

	var current_max_hp: int = get_max_hp()
	if not is_dev_invincible:
		hp = maxi(0, hp - result.total_damage)
		health_changed.emit(hp, current_max_hp)
	FloatingDamageNumber.spawn_player_damage(
		get_parent() if is_instance_valid(get_parent()) else self,
		global_position + Vector2(0.0, -get_elevation_z()),
		result.total_damage,
		packet,
		current_max_hp,
		was_blocked
	)
	if not packet.is_dot and not was_blocked and result.total_damage > 0:
		CombatAudio.play_player_hit_sfx(packet, result, current_max_hp)

	if not negate_kb and packet.knockback_dir != Vector2.ZERO and packet.knockback_multiplier > 0.0:
		_knockback_velocity = packet.knockback_dir.normalized() * hurt_knockback_strength * packet.knockback_multiplier

	if not packet.is_dot and not negate_kb and not _combat.has_super_armor() and result.total_damage >= maxi(3, int(roundf(float(current_max_hp) * 0.12))):
		_combat.enter_hitstun(0.18)

	if hp <= 0:
		cancel_skill_aim()
		result.target_killed = true
		_is_dead = true
		if is_instance_valid(status_effects):
			status_effects.clear_all()
		if is_instance_valid(consumables):
			consumables.clear_all()
		_is_dashing = false
		_is_level_up_spinning = false
		_clear_dash_pass_through()
		if _level_up_tween != null and _level_up_tween.is_valid():
			_level_up_tween.kill()
		if is_instance_valid(sprite):
			sprite.modulate = Color.WHITE
		velocity = Vector2.ZERO
		_combat.on_death()
		_animator.play_death()
		died.emit()
		return result

	if is_instance_valid(status_effects) and not result.applied_statuses.is_empty():
		for proc in result.applied_statuses:
			status_effects.apply_proc(proc)

	if not packet.is_dot:
		_invincibility_timer = invincibility_duration
		HitFeedback.flash_node(
			get_tree(),
			sprite,
			Color(1.8, 0.45, 0.45, 1.0),
			Color.WHITE,
			0.12,
			func() -> bool: return not _is_dead
		)

	return result


func _update_timers(delta: float) -> void:
	if _invincibility_timer > 0.0:
		_invincibility_timer = maxf(0.0, _invincibility_timer - delta)

	if is_instance_valid(consumables):
		consumables.update(delta)

	if is_instance_valid(skills):
		skills.update_cooldowns(delta)
		var current_max_mp: int = get_max_mp()
		if mp < current_max_mp:
			_mp_regen_accum += skills.get_mp_regen_per_second() * delta
			if _mp_regen_accum >= 1.0:
				var gained: int = int(_mp_regen_accum)
				_mp_regen_accum -= float(gained)
				restore_mp(gained)
		else:
			_mp_regen_accum = 0.0

		var current_max_hp: int = get_max_hp()
		var hp_regen: float = skills.get_hp_regen_per_second()
		if hp < current_max_hp and hp_regen > 0.0:
			_hp_regen_accum += hp_regen * delta
			if _hp_regen_accum >= 1.0:
				var gained_hp: int = int(_hp_regen_accum)
				_hp_regen_accum -= float(gained_hp)
				restore_hp(gained_hp)
		else:
			_hp_regen_accum = 0.0

	if _pass_through_timer > 0.0:
		_pass_through_timer = maxf(0.0, _pass_through_timer - delta)

	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_is_dashing = false
			if _pass_through_timer <= 0.0:
				_try_clear_dash_pass_through()
			sprite.modulate = Color.WHITE
	elif _pass_through_timer <= 0.0 and not _dash_ignored_bodies.is_empty():
		_try_clear_dash_pass_through()


func _start_dash(input_dir: Vector2, speed_override: float = -1.0) -> void:
	_is_dashing = true
	_combat.reset_combo()
	_dash_dir = input_dir.normalized() if input_dir != Vector2.ZERO else facing_dir
	_dash_timer = dash_duration
	_dash_speed_active = speed_override if speed_override > 0.0 else dash_speed
	_enable_dash_pass_through()
	AudioManager.play_sfx(&"player_dash")
	sprite.modulate = Color(1.35, 1.5, 1.6, 1.0)


func _on_skills_changed() -> void:
	var cap: int = get_max_mp()
	mp = mini(mp, cap)
	mana_changed.emit(mp, cap)


func enable_temp_pass_through(duration: float) -> void:
	_pass_through_timer = maxf(_pass_through_timer, maxf(0.05, duration))
	_enable_dash_pass_through()


func _enable_dash_pass_through() -> void:
	_clear_dash_pass_through()
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is PhysicsBody2D and is_instance_valid(node):
			var body := node as PhysicsBody2D
			add_collision_exception_with(body)
			_dash_ignored_bodies.append(body)


func _clear_dash_pass_through() -> void:
	for body in _dash_ignored_bodies:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_dash_ignored_bodies.clear()


func _try_clear_dash_pass_through() -> void:
	var my_r: float = get_body_radius()
	var remaining: Array[PhysicsBody2D] = []
	for body in _dash_ignored_bodies:
		if not is_instance_valid(body):
			continue
		var other_r: float = float(body.call("get_body_radius")) if body.has_method("get_body_radius") else 9.0
		if global_position.distance_to(body.global_position) < my_r + other_r + 2.0:
			remaining.append(body)
		else:
			remove_collision_exception_with(body)
	_dash_ignored_bodies = remaining


func get_body_radius() -> float:
	return 6.0


func face_direction_for_warp(dir: Vector2) -> void:
	_is_dashing = false
	_clear_dash_pass_through()
	if dir.length_squared() > 0.001:
		facing_dir = dir.normalized()
	if is_instance_valid(elevation):
		elevation.reset()
	_combat.cancel_attack(facing_dir)
	_animator.force_pose(facing_dir)
	_combat.sheathe(facing_dir)
	if is_instance_valid(melee_pivot):
		_warp_base_pivot_rot = melee_pivot.rotation


func set_warp_visual_state(
	offset: Vector2,
	scale_mult: Vector2,
	rot: float,
	warp_progress: float,
	energy_flash: float,
	warp_color: Color,
	core_color: Color,
	swirl_strength: float,
	beam_mode: float,
	shadow_alpha: float
) -> void:
	if not _warp_visual_active:
		_warp_visual_active = true
		if is_instance_valid(melee_pivot):
			_warp_base_pivot_rot = melee_pivot.rotation
		_apply_warp_material_to_visuals(true)

	if _warp_shader_mat != null:
		_warp_shader_mat.set_shader_parameter("warp_progress", clampf(warp_progress, 0.0, 1.0))
		_warp_shader_mat.set_shader_parameter("energy_flash", clampf(energy_flash, 0.0, 1.0))
		_warp_shader_mat.set_shader_parameter("warp_color", warp_color)
		_warp_shader_mat.set_shader_parameter("core_color", core_color)
		_warp_shader_mat.set_shader_parameter("swirl_strength", swirl_strength)
		_warp_shader_mat.set_shader_parameter("beam_mode", beam_mode)

	if is_instance_valid(sprite):
		var rel := Vector2(0.0, _base_sprite_y)
		sprite.position = offset + (rel * scale_mult).rotated(rot)
		sprite.scale = _base_sprite_scale * scale_mult
		sprite.rotation = rot
	if is_instance_valid(melee_pivot):
		var rel_p := Vector2(0.0, _base_pivot_y)
		melee_pivot.position = offset + (rel_p * scale_mult).rotated(rot)
		melee_pivot.scale = scale_mult
		melee_pivot.rotation = _warp_base_pivot_rot + rot
	if is_instance_valid(_back_equipment_rig):
		var rel_b := Vector2(0.0, _base_back_rig_y)
		_back_equipment_rig.position = offset + (rel_b * scale_mult).rotated(rot)
		_back_equipment_rig.scale = scale_mult
		_back_equipment_rig.rotation = rot
	if is_instance_valid(elevation):
		elevation.shadow_color.a = _base_shadow_alpha * clampf(shadow_alpha, 0.0, 1.0)
		elevation.queue_redraw()


func clear_warp_visual_state() -> void:
	if not _warp_visual_active:
		return
	_warp_visual_active = false
	_apply_warp_material_to_visuals(false)
	var current_z: float = elevation.z if is_instance_valid(elevation) else 0.0
	if is_instance_valid(sprite):
		sprite.position = Vector2(0.0, _base_sprite_y - current_z)
		sprite.scale = _base_sprite_scale
		sprite.rotation = 0.0
	if is_instance_valid(melee_pivot):
		melee_pivot.position = Vector2(0.0, _base_pivot_y - current_z)
		melee_pivot.scale = Vector2.ONE
	if is_instance_valid(_back_equipment_rig):
		_back_equipment_rig.position = Vector2(0.0, _base_back_rig_y - current_z)
		_back_equipment_rig.scale = Vector2.ONE
		_back_equipment_rig.rotation = 0.0
	if is_instance_valid(elevation):
		elevation.shadow_color.a = _base_shadow_alpha
		elevation.queue_redraw()
	_animator.force_pose(facing_dir)
	_combat.sheathe(facing_dir)


func get_warp_sprite_snapshot() -> Dictionary:
	if not is_instance_valid(sprite) or sprite.sprite_frames == null:
		return {}
	var anim: StringName = sprite.animation
	if not sprite.sprite_frames.has_animation(anim):
		return {}
	var frame_count: int = sprite.sprite_frames.get_frame_count(anim)
	if frame_count <= 0:
		return {}
	var idx: int = clampi(sprite.frame, 0, frame_count - 1)
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(anim, idx)
	if tex == null:
		return {}
	return {
		"texture": tex,
		"global_position": sprite.global_position,
		"scale": sprite.scale,
		"rotation": sprite.rotation,
		"flip_h": sprite.flip_h,
	}


func _apply_warp_material_to_visuals(enabled: bool) -> void:
	if enabled and _warp_shader_mat == null:
		_warp_shader_mat = ShaderMaterial.new()
		_warp_shader_mat.shader = TeleportWarpShader
	var mat: Material = _warp_shader_mat if enabled else null
	if is_instance_valid(sprite):
		sprite.material = mat
	if is_instance_valid(weapon_sprite):
		weapon_sprite.material = mat
	if is_instance_valid(_back_equipment_rig):
		for child in _back_equipment_rig.get_children():
			if child is CanvasItem:
				(child as CanvasItem).material = mat


func _on_max_hp_changed(new_max_hp: int, old_max_hp: int) -> void:
	if new_max_hp > old_max_hp and hp > 0:
		hp = mini(new_max_hp, hp + (new_max_hp - old_max_hp))
	else:
		hp = mini(hp, new_max_hp)
	health_changed.emit(hp, new_max_hp)


func _on_max_mp_changed(new_max_mp: int, old_max_mp: int) -> void:
	var cap: int = get_max_mp()
	if new_max_mp > old_max_mp and not _is_dead:
		mp = mini(cap, mp + (new_max_mp - old_max_mp))
	else:
		mp = mini(mp, cap)
	mana_changed.emit(mp, cap)


func _on_equipment_changed(slot: ItemData.EquipSlot, new_item: ItemData, _old_item: ItemData) -> void:
	if slot == ItemData.EquipSlot.WEAPON:
		_combat.set_weapon(new_item as WeaponData)
		_combat.sheathe(facing_dir)
	elif slot == ItemData.EquipSlot.ARMOR and is_instance_valid(sprite):
		sprite.modulate = new_item.equip_tint if new_item != null else Color.WHITE
	if is_instance_valid(skills) and is_instance_valid(equipment):
		skills.sync_set_bonuses(equipment.get_active_set_bonus_skills())


func _on_level_up(new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	AudioManager.play_sfx(&"level_up")

	_is_dashing = false
	_clear_dash_pass_through()
	_knockback_velocity = Vector2.ZERO
	velocity = Vector2.ZERO

	_is_level_up_spinning = true
	_level_up_spin_timer = maxf(0.1, level_up_spin_duration)
	_level_up_step_timer = 0.0
	_level_up_dir_index = 0
	var start_dir: Vector2 = _SPIN_DIRS[_level_up_dir_index]
	_combat.cancel_attack(start_dir)
	_animator.force_pose(start_dir)

	if is_instance_valid(sprite) and not _is_dead:
		if _level_up_tween != null and _level_up_tween.is_valid():
			_level_up_tween.kill()
		sprite.modulate = level_up_glow_color
		_level_up_tween = create_tween()
		_level_up_tween.tween_property(sprite, "modulate", Color.WHITE, maxf(0.1, level_up_spin_duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var camera := get_viewport().get_camera_2d()
	if camera != null:
		HitFeedback.shake_camera_rumble(get_tree(), camera, level_up_shake_intensity, level_up_shake_duration, 7)

	var shockwave_damage: int = maxi(8, (new_level * 6) + (stats.get_attack_damage() * 3))
	var ring := LevelUpRing.new()
	ring.global_position = global_position
	ring.setup(shockwave_damage, level_up_ring_radius, level_up_ring_duration, 2.6)
	var parent_node := get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(ring)
	else:
		add_child(ring)


func _update_level_up_spin(delta: float) -> void:
	_level_up_spin_timer -= delta
	_level_up_step_timer += delta
	var interval: float = maxf(0.02, level_up_spin_step_interval)
	while _level_up_step_timer >= interval:
		_level_up_step_timer -= interval
		_level_up_dir_index = (_level_up_dir_index + 1) % _SPIN_DIRS.size()
		var spin_dir: Vector2 = _SPIN_DIRS[_level_up_dir_index]
		_animator.force_pose(spin_dir)
		_combat.sheathe(spin_dir)

	if _level_up_spin_timer <= 0.0:
		_is_level_up_spinning = false
		if is_instance_valid(sprite):
			sprite.modulate = Color.WHITE
		_animator.force_pose(facing_dir)
		_combat.sheathe(facing_dir)


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or not _input_enabled:
		return
	if _is_aiming_skill:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				if mb.button_index == MOUSE_BUTTON_RIGHT:
					cancel_skill_aim()
					get_viewport().set_input_as_handled()
				elif mb.button_index == MOUSE_BUTTON_LEFT:
					_confirm_skill_aim()
					get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"ui_cancel") or (InputMap.has_action("block") and event.is_action_pressed(&"block")):
			cancel_skill_aim()
			get_viewport().set_input_as_handled()
		return
	if has_fishing_rod_equipped() and event.is_action_pressed(&"interact"):
		if try_cast_fishing_rod():
			get_viewport().set_input_as_handled()


func has_fishing_rod_equipped() -> bool:
	if not is_instance_valid(equipment):
		return false
	var wpn: WeaponData = equipment.get_equipped_weapon()
	return wpn != null and wpn.weapon_type == WeaponData.WeaponType.FISHING_ROD


func set_rod_hidden_for_fishing(hidden_flag: bool) -> void:
	_combat.set_rod_hidden_for_fishing(hidden_flag)


func try_cast_fishing_rod() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var fishing_ui: Node = tree.get_first_node_in_group("fishing_ui")
	if not is_instance_valid(fishing_ui) or not fishing_ui.has_method("start_fishing"):
		return false
	if fishing_ui.has_method("is_open") and bool(fishing_ui.call("is_open")):
		return false
	var rod: WeaponData = equipment.get_equipped_weapon() if is_instance_valid(equipment) else null
	var cast_dir: Vector2 = facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.RIGHT
	var max_dist: float = rod.max_cast_distance if rod != null else 60.0
	var preview_pos: Vector2 = global_position + cast_dir * minf(max_dist, 40.0)
	var pool := FishRegistry.load_default_pool()
	if pool.is_empty():
		return false
	var rod_col: Color = rod.rod_color if rod != null else Color(0.76, 0.50, 0.25, 1.0)
	var rig := WaterFishHelper.spawn_rig(self, preview_pos, rod_col)
	var started: bool = bool(fishing_ui.call("start_fishing", rig, pool, 1.5, 3.6, rod, cast_dir, true, {}))
	if not started and is_instance_valid(rig):
		rig.queue_free()
	return started


func _grant_starter_fishing_bundle() -> void:
	if not is_instance_valid(inventory):
		return
	var rods := [
		"res://data/items/weapons/wooden_fishing_rod.tres",
		"res://data/items/weapons/copper_fishing_rod.tres",
		"res://data/items/weapons/silver_fishing_rod.tres",
		"res://data/items/weapons/golden_fishing_rod.tres",
	]
	for rp in rods:
		if ResourceLoader.exists(rp):
			var rod := load(rp) as ItemData
			if rod != null and inventory.get_item_count(rod.id) == 0 and (equipment.get_equipped_weapon() == null or equipment.get_equipped_weapon().id != rod.id):
				inventory.add_item(rod, 1)
	var baits := [
		{"path": "res://data/items/fish/bait/earthworm_bait.tres", "qty": 10},
		{"path": "res://data/items/fish/bait/shiny_lure_bait.tres", "qty": 5},
		{"path": "res://data/items/fish/bait/golden_crumb_bait.tres", "qty": 2},
	]
	for b in baits:
		var bp: String = String(b["path"])
		if ResourceLoader.exists(bp):
			var bait_item := load(bp) as ItemData
			if bait_item != null and inventory.get_item_count(bait_item.id) == 0:
				inventory.add_item(bait_item, int(b["qty"]))
	if inventory.equipped_bait_id == &"" and inventory.get_item_count(&"earthworm_bait") > 0:
		inventory.set_equipped_bait(&"earthworm_bait")


func _grant_starter_weapons_bundle() -> void:
	if not is_instance_valid(StashManager):
		return
	var weapon_paths := [
		"res://data/items/weapons/iron_sword.tres",
		"res://data/items/weapons/heavy_axe.tres",
		"res://data/items/weapons/tempered_blade.tres",
		"res://data/items/weapons/ember_blade.tres",
		"res://data/items/weapons/frostbrand.tres",
		"res://data/items/shields/wooden_buckler.tres",
		"res://data/items/shields/iron_shield.tres",
	]
	for wp in weapon_paths:
		if ResourceLoader.exists(wp):
			var item := load(wp) as ItemData
			if item == null:
				continue
			var already_in_stash: bool = false
			for s in StashManager.get_slots():
				var s_item: ItemData = s.get("item", null) as ItemData
				if s_item != null and s_item.id == item.id:
					already_in_stash = true
					break
			if not already_in_stash:
				StashManager.add_item(item, 1)


func _grant_starter_teleport_scrolls() -> void:
	const SCROLL_PATH := "res://data/items/consumables/teleport_scroll.tres"
	if not ResourceLoader.exists(SCROLL_PATH):
		return
	if int(inventory.find_first_slot_by_id(&"teleport_scroll")) >= 0:
		return
	var scroll := load(SCROLL_PATH) as ItemData
	if scroll != null:
		inventory.add_item(scroll, 3)


func _grant_starter_gem_bundle() -> void:
	for entry in GemRegistry.GEM_ELEMENTS:
		var elem: ElementType.Element = entry["element"] as ElementType.Element
		var small_gem := GemRegistry.load_gem(elem, 1)
		if small_gem != null:
			inventory.add_item(small_gem, 3)
	if is_instance_valid(progression) and progression.gold < 1000:
		progression.add_gold(1000 - progression.gold)
