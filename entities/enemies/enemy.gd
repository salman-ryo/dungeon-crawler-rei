extends CharacterBody2D
class_name Enemy

const HitFeedback = preload("res://components/hit_feedback.gd")
const ElevationComponent = preload("res://components/elevation_component.gd")
const EnemyAnimator = preload("res://entities/enemies/enemy_animator.gd")
const EnemyHPBar = preload("res://entities/enemies/enemy_hp_bar.gd")
const BossHealthHUDScript = preload("res://ui/hud/health_bars/boss_health_hud.gd")
const FloatingDamageNumber = preload("res://combat/vfx/floating_damage_number.gd")
const AttackTelegraph = preload("res://combat/vfx/attack_telegraph.gd")
const ElementalHitBurst = preload("res://combat/vfx/elemental_hit_burst.gd")
const ElementType = preload("res://combat/element_type.gd")
const VariantShader = preload("res://assets/shaders/enemy_variant.gdshader")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const DamageResult = preload("res://combat/damage_result.gd")
const DamageResolver = preload("res://combat/damage_resolver.gd")
const ElementalProfile = preload("res://combat/elemental_profile.gd")
const StatusEffectComponent = preload("res://components/status_effect_component.gd")
const EnemyVariantData = preload("res://entities/enemies/enemy_variant_data.gd")
const EnemyVariantApplier = preload("res://entities/enemies/enemy_variant_applier.gd")
const EnemyArchetypeAI = preload("res://entities/enemies/enemy_archetype_ai.gd")
const EnemyProjectile = preload("res://entities/enemies/enemy_projectile.gd")
const SkillChainReactions = preload("res://skills/skill_chain_reactions.gd")
const PlayerScript = preload("res://entities/player/player.gd")
const BookUIScript = preload("res://ui/modals/book_ui.gd")

signal defeated
signal health_changed(current_hp: int, max_hp: int)
signal armor_changed(current_armor: int, max_armor: int)
signal armor_broken
signal combat_engaged_changed(engaged: bool)

enum AttackState { PATROL, ALERT, CHASE, REPOSITION, WINDUP, ATTACK, COOLDOWN, RETURN }
enum AttackMode { MELEE, RANGED, HYBRID }
enum EnemyDomain { GROUND, FLYING, WATER, AMPHIBIOUS }

@export var max_hp: int = 60
@export var enemy_id: StringName = &""
@export var defense: int = 0
@export var elemental_profile: ElementalProfile = null
@export var variant_data: EnemyVariantData = null
@export var contact_damage: int = 10
@export var exp_reward: int = 25
@export var gold_reward_min: int = 3
@export var gold_reward_max: int = 6
@export_group("Loot")
@export var loot_table_override: Resource = null
@export var bonus_loot_entries: Array[Resource] = []
@export var loot_chance_multiplier: float = 1.0
## -1 uses tier default (1 chest max for normal/elite/mini-boss, multi-chest for bosses).
@export var max_loot_chests: int = -1
@export_group("Movement & Combat")
@export var ai_archetype: StringName = &""
@export var patrol_enabled: bool = true
## 0.0 derives patrol radius automatically from monster archetype / encounter role.
@export var patrol_radius: float = 0.0
@export var move_speed: float = 55.0
@export var detection_radius: float = 125.0
## 0.0 derives chase leash radius automatically from monster rarity tier.
@export var leash_radius: float = 0.0
@export var attack_range: float = 28.0
@export var attack_hit_radius: float = 26.0
@export var attack_mode: AttackMode = AttackMode.MELEE
@export var ranged_attack_range: float = 145.0
@export var preferred_min_range: float = 56.0
## 0.0 uses style-tuned speed (Arrow 270, Axe 245, Energy Orb 220) scaled by rarity.
@export var projectile_speed: float = 0.0
@export var projectile_damage: int = 10
@export var projectile_style: EnemyProjectile.Style = EnemyProjectile.Style.ENERGY_ORB
@export var unlocked_extras: Array[StringName] = []
@export var attack_lunge_speed: float = 110.0
@export var windup_duration: float = 0.4
@export var attack_duration: float = 0.14
@export var attack_cooldown: float = 1.0
@export var stagger_on_hit: bool = true
@export var separation_radius: float = 24.0
@export var separation_strength: float = 70.0
@export var knockback_strength: float = 180.0
@export var knockback_decay: float = 700.0
@export var flash_duration: float = 0.08
@export var hurt_duration: float = 0.28
@export var hurt_color: Color = Color(1.5, 0.35, 0.35, 1.0)
@export var hit_stop_duration: float = 0.045
@export var hit_stop_time_scale: float = 0.05
@export var shake_duration: float = 0.07
@export var shake_intensity: float = 0.6
@export var hp_bar_offset: Vector2 = Vector2(-10.0, -18.0)
@export var hp_bar_size: Vector2 = Vector2(20.0, 3.0)
@export_group("Armor & Bar Display")
@export var max_armor: int = 0
@export_range(0.0, 0.85, 0.05) var armor_damage_reduction: float = 0.35
@export var armor_regen_delay: float = 0.0
@export var armor_regen_rate: float = 0.0
@export var boss_title: String = ""
@export var boss_epithet: String = ""
@export var is_calamity: bool = false
@export var phase_thresholds: PackedFloat32Array = PackedFloat32Array()
@export_group("Elevation & Domain")
@export var domain: EnemyDomain = EnemyDomain.GROUND
@export var body_height: float = 18.0
@export var cruise_z: float = 0.0
@export var swoop_z: float = 6.0
@export var descend_speed: float = 85.0
@export var ascend_speed: float = 55.0
@export var melee_hit_z_max: float = 32.0
@export var cc_ground_duration: float = 1.25

@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/DetectionShape

var visual: CanvasItem = null
var hp: int = 0
var armor: int = 0
var _armor_regen_timer: float = 0.0
var _armor_regen_accum: float = 0.0
var _combat_engaged: bool = false
var _is_dead: bool = false
var _base_color: Color = Color(1.0, 1.0, 1.0, 1.0)
var status_effects: StatusEffectComponent = null
var _target: PlayerScript = null
var _knockback_velocity: Vector2 = Vector2.ZERO
var _external_pull_velocity: Vector2 = Vector2.ZERO
var _last_lethal_chain_depth: int = 0
var _last_hit_source: Node = null
var _local_time_scale: float = 1.0
var _local_time_scale_timer: float = 0.0
var _hp_bar: Control = null
var _state: AttackState = AttackState.PATROL
var _state_timer: float = 0.0
var _attack_dir: Vector2 = Vector2.RIGHT
var _has_hit_player: bool = false
var _pending_ranged: bool = false
var _ranged_fired: bool = false
var _telegraph: AttackTelegraph = null
var _animator := EnemyAnimator.new()
var elevation: ElevationComponent = null
var _base_visual_y: float = 0.0
var _target_z: float = 0.0
var _grounded_cc_timer: float = 0.0
var _hover_time: float = 0.0
var _flying_player_exempt: bool = false
var _body_collision: CollisionShape2D = null
var _hurtbox_shape: CollisionShape2D = null

var _archetype: StringName = &"generic"
var _rarity_profile: Dictionary = {}
var _nav_grid: Variant = null
var _pack_id: StringName = &""
var _role_tag: int = -1
var _home_pos: Vector2 = Vector2.ZERO
var _home_initialized: bool = false
var _patrol_target: Vector2 = Vector2.ZERO
var _has_patrol_target: bool = false
var _patrol_pause_timer: float = 0.0
var _threat_memory_timer: float = 0.0
var _nav_path: PackedVector2Array = PackedVector2Array()
var _nav_path_idx: int = 0
var _nav_repath_timer: float = 0.0
var _behavior_time: float = 0.0
var _special_cooldown: float = 0.0
var _special_action: StringName = &""
var _reposition_dir: Vector2 = Vector2.ZERO
var _is_phasing: bool = false
var _post_reposition_cooldown: float = 0.0
var _strafe_sign: float = 1.0
var _telegraph_locked: bool = false
var _windup_total_dur: float = 0.4
var _volley_remaining: int = 0
var _volley_timer: float = 0.0
var _volley_base_dir: Vector2 = Vector2.RIGHT
var _orc_use_slam_next: bool = false


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("enemies")
	_init_default_armor_and_bar_profile()
	hp = max_hp
	armor = max_armor

	visual = get_node_or_null("EnemyVisual") as CanvasItem
	if visual == null:
		visual = get_node_or_null("AnimatedSprite2D") as CanvasItem
	if is_instance_valid(visual):
		_normalize_enemy_visual_size()
		_base_color = visual.modulate
		if visual.material == null:
			var mat := ShaderMaterial.new()
			mat.shader = VariantShader
			visual.material = mat
	_animator.setup(self, visual, _base_color, hurt_color)

	_body_collision = get_node_or_null("BodyCollision") as CollisionShape2D
	_hurtbox_shape = get_node_or_null("Hurtbox/HurtboxShape") as CollisionShape2D
	_ensure_unique_collision_shapes()

	if is_in_group("bosses"):
		var boss_hud := BossHealthHUDScript.get_hud(self)
		if boss_hud != null:
			boss_hud.register_boss(self)
	else:
		_hp_bar = EnemyHPBar.create_or_get(self, hp_bar_offset, hp_bar_size, max_hp)
		EnemyHPBar.update_value(_hp_bar, hp, max_hp)
		EnemyHPBar.update_armor(_hp_bar, armor, max_armor)
	_setup_elevation()

	if variant_data != null:
		apply_variant(variant_data)

	status_effects = get_node_or_null("StatusEffectComponent") as StatusEffectComponent
	if status_effects == null:
		status_effects = StatusEffectComponent.new()
		status_effects.name = "StatusEffectComponent"
		add_child(status_effects)
	status_effects.setup(self)
	status_effects.status_applied.connect(_on_status_changed)
	status_effects.status_removed.connect(_on_status_removed)

	_telegraph = AttackTelegraph.new()
	_telegraph.name = "AttackTelegraph"
	_telegraph.visible = false
	add_child(_telegraph)

	_archetype = EnemyArchetypeAI.resolve_archetype(self)
	_strafe_sign = -1.0 if (absi(get_instance_id()) % 2 == 0) else 1.0
	_behavior_time = randf() * TAU
	_nav_repath_timer = randf_range(0.0, 0.25)
	_patrol_pause_timer = randf_range(0.4, 1.8)
	_refresh_rarity_ai_profile()

	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)


## Scales non-boss enemy visuals larger than 32x32 (e.g. 64x64 pack frames) down to 32x32
## before variant/elite/mini-boss multipliers are applied.
func _normalize_enemy_visual_size() -> void:
	if is_in_group("bosses") or not (visual is Node2D):
		return
	var frame_size := Vector2.ZERO
	if visual is AnimatedSprite2D:
		var anim_spr := visual as AnimatedSprite2D
		if anim_spr.sprite_frames != null and anim_spr.sprite_frames.has_animation(anim_spr.animation):
			var tex := anim_spr.sprite_frames.get_frame_texture(anim_spr.animation, 0)
			if tex != null:
				frame_size = tex.get_size()
	elif visual is Sprite2D:
		var spr := visual as Sprite2D
		if spr.texture != null:
			frame_size = spr.texture.get_size() / Vector2(maxi(1, spr.hframes), maxi(1, spr.vframes))
	var max_dim: float = maxf(frame_size.x, frame_size.y)
	if max_dim > 32.0:
		var fit: float = 32.0 / max_dim
		var vis_2d := visual as Node2D
		vis_2d.scale *= fit
		vis_2d.position.y *= fit
		hp_bar_offset.y *= fit


func configure_room_context(nav_grid: Variant, entry: Dictionary) -> void:
	_nav_grid = nav_grid
	_pack_id = StringName(entry.get("pack_id", &""))
	_role_tag = int(entry.get("role_tag", -1))
	var explicit_home: Variant = entry.get("home_pos", null)
	if explicit_home is Vector2:
		var parent_2d := get_parent() as Node2D
		var origin: Vector2 = parent_2d.global_position if is_instance_valid(parent_2d) else Vector2.ZERO
		_home_pos = origin + (explicit_home as Vector2)
		_home_initialized = true
	var entry_patrol: float = float(entry.get("patrol_radius", 0.0))
	if entry_patrol > 0.0 and patrol_radius <= 0.0:
		patrol_radius = entry_patrol
	_refresh_rarity_ai_profile()


func _refresh_rarity_ai_profile() -> void:
	_archetype = EnemyArchetypeAI.resolve_archetype(self)
	_rarity_profile = EnemyArchetypeAI.get_rarity_profile(self)
	if is_instance_valid(detection_shape) and detection_shape.shape is CircleShape2D:
		(detection_shape.shape as CircleShape2D).radius = _get_effective_detection_radius()


func _get_effective_detection_radius() -> float:
	var mult: float = float(_rarity_profile.get("detect_mult", 1.0))
	return maxf(40.0, detection_radius * mult)


func _get_effective_leash_radius() -> float:
	if leash_radius > 0.0:
		return leash_radius
	var profile_leash: float = float(_rarity_profile.get("leash_radius", 260.0))
	return maxf(profile_leash, _get_effective_detection_radius() + 140.0)


func _get_effective_patrol_radius() -> float:
	if patrol_radius > 0.0:
		return patrol_radius
	return EnemyArchetypeAI.get_default_patrol_radius(_archetype)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if not _home_initialized:
		_home_pos = global_position
		_home_initialized = true

	_behavior_time += delta
	if _special_cooldown > 0.0:
		_special_cooldown = maxf(0.0, _special_cooldown - delta)
	_step_armor_regen(delta)
	if _local_time_scale_timer > 0.0:
		_local_time_scale_timer = maxf(0.0, _local_time_scale_timer - delta)
		if _local_time_scale_timer <= 0.0:
			_local_time_scale = 1.0
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)

	var is_stunned: bool = is_instance_valid(status_effects) and status_effects.is_stunned()
	var speed_mult: float = (status_effects.get_move_speed_multiplier() if is_instance_valid(status_effects) else 1.0) * _local_time_scale
	var aspd_mult: float = (status_effects.get_attack_speed_multiplier() if is_instance_valid(status_effects) else 1.0) * _local_time_scale

	if not _has_living_target():
		_target = null
		if _state != AttackState.PATROL and _state != AttackState.RETURN:
			_exit_combat_to_return()

	var move_velocity := Vector2.ZERO
	if not is_stunned:
		match _state:
			AttackState.PATROL:
				move_velocity = _step_patrol(delta, speed_mult)
			AttackState.RETURN:
				move_velocity = _step_return_home(delta, speed_mult)
			AttackState.ALERT:
				_state_timer -= delta
				if _has_living_target():
					_attack_dir = (_target.global_position - global_position).normalized()
				if _state_timer <= 0.0:
					_state = AttackState.CHASE
			AttackState.CHASE:
				move_velocity = _step_chase(delta, speed_mult)
			AttackState.REPOSITION:
				move_velocity = _step_reposition(delta, speed_mult)
			AttackState.WINDUP:
				_step_windup(delta, aspd_mult)
			AttackState.ATTACK:
				move_velocity = _step_attack(delta)
			AttackState.COOLDOWN:
				move_velocity = _compute_separation() * 0.5
				_state_timer -= delta
				if _state_timer <= 0.0:
					_state = AttackState.CHASE if _has_living_target() else AttackState.RETURN
	elif _is_phasing:
		_end_phase_dash()

	velocity = move_velocity + _knockback_velocity + _external_pull_velocity
	_external_pull_velocity = Vector2.ZERO
	_update_flying_player_collision()
	move_and_slide()
	_update_elevation_ai(delta, is_stunned)
	_animator.update(
		delta * _local_time_scale,
		velocity,
		_state == AttackState.WINDUP,
		_state == AttackState.ATTACK,
		_attack_dir,
		attack_duration
	)


func _step_patrol(delta: float, speed_mult: float) -> Vector2:
	var sep := _compute_separation() * 0.55
	if not patrol_enabled:
		return sep
	var p_rad: float = _get_effective_patrol_radius()
	if p_rad <= 4.0:
		return sep
	if _patrol_pause_timer > 0.0:
		_patrol_pause_timer -= delta
		return sep

	if not _has_patrol_target or global_position.distance_to(_patrol_target) <= 8.0:
		if _has_patrol_target:
			_has_patrol_target = false
			_patrol_pause_timer = randf_range(1.1, 2.7)
			return sep
		_patrol_target = _pick_patrol_point(p_rad)
		_has_patrol_target = true

	var dir: Vector2 = _steer_toward(_patrol_target, delta, true)
	if dir == Vector2.ZERO:
		_has_patrol_target = false
		_patrol_pause_timer = randf_range(0.8, 1.8)
		return sep
	return dir * (move_speed * 0.45 * speed_mult) + sep


func _step_return_home(delta: float, speed_mult: float) -> Vector2:
	if is_instance_valid(detection_area):
		for body in detection_area.get_overlapping_bodies():
			if body is PlayerScript and not (body as PlayerScript).is_dead():
				alert_target(body as PlayerScript, true)
				return Vector2.ZERO
	if global_position.distance_to(_home_pos) <= 16.0:
		_state = AttackState.PATROL
		_has_patrol_target = false
		_patrol_pause_timer = randf_range(0.6, 1.4)
		return Vector2.ZERO
	var dir: Vector2 = _steer_toward(_home_pos, delta, false)
	return dir * (move_speed * 0.72 * speed_mult) + _compute_separation() * 0.6


func _step_chase(delta: float, speed_mult: float) -> Vector2:
	if not _has_living_target():
		_exit_combat_to_return()
		return Vector2.ZERO

	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var detect_r: float = _get_effective_detection_radius()
	var leash_r: float = _get_effective_leash_radius()
	var is_flying: bool = (domain == EnemyDomain.FLYING)
	var has_los: bool = EnemyArchetypeAI.has_clear_los(
		get_world_2d(),
		global_position + Vector2(0.0, -8.0),
		_target.global_position + Vector2(0.0, -8.0),
		true
	)

	if dist <= detect_r and has_los:
		_threat_memory_timer = float(_rarity_profile.get("memory", 3.5))
	else:
		_threat_memory_timer -= delta
		var dist_from_home: float = global_position.distance_to(_home_pos)
		if (dist_from_home > leash_r or dist > leash_r * 1.15) and _threat_memory_timer <= 0.0:
			_target = null
			_exit_combat_to_return()
			return Vector2.ZERO

	var reach_bonus: float = get_reach_bonus()
	var effective_attack_range: float = attack_range + reach_bonus
	var can_ranged: bool = (attack_mode == AttackMode.RANGED or attack_mode == AttackMode.HYBRID or (&"ranged_throw" in unlocked_extras) or (&"spread_shot" in unlocked_extras))

	if _try_start_special_attack(dist, to_target, has_los, effective_attack_range):
		return Vector2.ZERO

	if attack_mode != AttackMode.RANGED and dist <= effective_attack_range and dist > 0.0:
		_pending_ranged = false
		_special_action = &""
		_enter_windup(to_target.normalized())
		return Vector2.ZERO

	var has_shot_corridor: bool = false
	if can_ranged and dist <= ranged_attack_range:
		has_shot_corridor = EnemyArchetypeAI.has_clear_shot_corridor(
			get_world_2d(),
			global_position + Vector2(0.0, -6.0),
			_target.global_position + Vector2(0.0, -6.0),
			6.0,
			true
		)

	if can_ranged and dist <= ranged_attack_range and has_shot_corridor and (attack_mode == AttackMode.RANGED or dist > effective_attack_range * 1.15):
		if attack_mode != AttackMode.RANGED or dist >= preferred_min_range:
			_pending_ranged = true
			_special_action = &""
			_enter_windup(to_target.normalized(), maxf(windup_duration, 0.48))
			return Vector2.ZERO

	var move_vec := Vector2.ZERO
	if attack_mode == AttackMode.RANGED and dist < preferred_min_range and dist > 0.0:
		var kite_dir: Vector2 = EnemyArchetypeAI.compute_kite_direction(
			get_world_2d(),
			global_position,
			_target.global_position,
			_nav_grid,
			_get_room_origin(),
			is_flying,
			_strafe_sign
		)
		var probe_kite: Vector2 = global_position + kite_dir * 16.0
		var can_step_kite: bool = (_nav_grid == null) or (not _nav_grid.has_method("is_local_pos_walkable")) or bool(_nav_grid.call("is_local_pos_walkable", probe_kite - _get_room_origin(), is_flying))
		if can_step_kite and EnemyArchetypeAI.has_clear_los(get_world_2d(), global_position + Vector2(0.0, -6.0), probe_kite + Vector2(0.0, -6.0), is_flying):
			move_vec = kite_dir * (move_speed * 0.85 * speed_mult)
		elif has_shot_corridor:
			_pending_ranged = true
			_special_action = &""
			_enter_windup(to_target.normalized(), maxf(windup_duration, 0.48))
			return Vector2.ZERO
		else:
			var vantage: Vector2 = EnemyArchetypeAI.find_ranged_vantage_point(
				get_world_2d(), global_position, _target.global_position,
				preferred_min_range, ranged_attack_range, _nav_grid, _get_room_origin(), is_flying, _strafe_sign
			)
			move_vec = _steer_toward(vantage, delta, false) * (move_speed * speed_mult)
	elif can_ranged and dist <= ranged_attack_range and not has_shot_corridor and (attack_mode == AttackMode.RANGED or dist > effective_attack_range * 1.15):
		var vantage: Vector2 = EnemyArchetypeAI.find_ranged_vantage_point(
			get_world_2d(), global_position, _target.global_position,
			preferred_min_range, ranged_attack_range, _nav_grid, _get_room_origin(), is_flying, _strafe_sign
		)
		move_vec = _steer_toward(vantage, delta, false) * (move_speed * speed_mult)
	elif to_target != Vector2.ZERO:
		var dest: Vector2 = _target.global_position
		if attack_mode != AttackMode.RANGED and dist <= 82.0 and dist > effective_attack_range:
			dest = EnemyArchetypeAI.compute_flank_destination(
				get_instance_id(),
				_target.global_position,
				global_position,
				maxf(effective_attack_range * 0.85, get_body_radius() + 14.0),
				_nav_grid,
				_get_room_origin(),
				is_flying
			)
		var nav_dir: Vector2 = _steer_toward(dest, delta, false)
		var spd: float = move_speed * speed_mult
		if _archetype == &"bat" or _archetype == &"ladybird":
			var perp := Vector2(-nav_dir.y, nav_dir.x)
			nav_dir = (nav_dir + perp * sin(_behavior_time * 4.5) * 0.36).normalized()
		elif _archetype == &"slime":
			spd *= (0.68 + 0.52 * absf(sin(_behavior_time * 4.2)))
		move_vec = nav_dir * spd

	return move_vec + _compute_separation()


func _step_reposition(delta: float, speed_mult: float) -> Vector2:
	_state_timer -= delta
	if _state_timer <= 0.0:
		if _is_phasing:
			_end_phase_dash()
		if _post_reposition_cooldown > 0.0 and _has_living_target():
			var cd: float = _post_reposition_cooldown
			_post_reposition_cooldown = 0.0
			_enter_cooldown(cd)
		else:
			_post_reposition_cooldown = 0.0
			_state = AttackState.CHASE if _has_living_target() else AttackState.RETURN
		return Vector2.ZERO
	if _is_phasing and is_instance_valid(visual):
		visual.modulate.a = 0.45
	var spd: float = 220.0 if _is_phasing else (move_speed * 0.95 * speed_mult)
	return _reposition_dir * spd


func _step_windup(delta: float, aspd_mult: float) -> void:
	_state_timer -= delta * aspd_mult
	if _pending_ranged and _has_living_target() and not _telegraph_locked:
		var total_dur: float = maxf(0.05, _windup_total_dur)
		if _state_timer <= total_dur * 0.32:
			_telegraph_locked = true
			if is_instance_valid(_telegraph):
				_telegraph.update_line_direction(_attack_dir, true)
		else:
			var proj_spd: float = EnemyArchetypeAI.get_projectile_speed_for_style(
				_resolve_projectile_style(),
				projectile_speed,
				float(_rarity_profile.get("proj_speed_mult", 1.0))
			)
			var lead_factor: float = float(_rarity_profile.get("lead_factor", 0.0))
			_attack_dir = EnemyArchetypeAI.compute_aim_direction(global_position, _target, proj_spd, lead_factor)
			if is_instance_valid(_telegraph):
				_telegraph.update_line_direction(_attack_dir, false)
	if _state_timer <= 0.0:
		_enter_attack()


func _step_attack(delta: float) -> Vector2:
	var move_velocity := Vector2.ZERO
	if _pending_ranged:
		if not _ranged_fired:
			_ranged_fired = true
			_volley_base_dir = _attack_dir
			_volley_remaining = int(_rarity_profile.get("volley_count", 1)) if not (&"spread_shot" in unlocked_extras) else 1
			_volley_timer = 0.0
		if _volley_remaining > 0:
			_volley_timer -= delta
			if _volley_timer <= 0.0:
				_fire_ranged_attack(_volley_base_dir)
				_volley_remaining -= 1
				_volley_timer = 0.14
	elif _special_action == &"spore_burst" or _special_action == &"shockwave_slam" or _special_action == &"orc_slam":
		pass
	elif _special_action == &"cleave_arc":
		var stop_dist_c: float = get_body_radius() + 10.0
		var target_dist_c: float = global_position.distance_to(_target.global_position) if _has_living_target() else INF
		if not _has_hit_player and target_dist_c > stop_dist_c:
			move_velocity = _attack_dir * 85.0
	else:
		var stop_dist: float = get_body_radius() + 7.0
		var target_dist: float = global_position.distance_to(_target.global_position) if _has_living_target() else INF
		var lunge_spd: float = 210.0 if _special_action == &"charge" else attack_lunge_speed
		if not _has_hit_player and target_dist > stop_dist:
			move_velocity = _attack_dir * lunge_spd
		_try_hit_player()

	_state_timer -= delta
	if _state_timer <= 0.0:
		_finish_attack_state()
	return move_velocity


func apply_variant(variant: EnemyVariantData) -> void:
	if variant == null:
		return
	variant_data = variant
	EnemyVariantApplier.apply(self, variant)
	_refresh_rarity_ai_profile()


func apply_slow(multiplier: float, duration: float) -> void:
	if _is_dead or hp <= 0:
		return
	if is_instance_valid(status_effects):
		var slow_amount: float = clampf(1.0 - multiplier, 0.1, 0.85)
		status_effects.apply_status(StatusProcData.StatusType.CHILL, duration, slow_amount)


func set_local_time_scale(scale: float, duration: float) -> void:
	if _is_dead or hp <= 0:
		return
	_local_time_scale = clampf(scale, 0.05, 1.0)
	_local_time_scale_timer = maxf(_local_time_scale_timer, maxf(0.05, duration))


func apply_pull_force(center: Vector2, strength: float, min_dist: float = 8.0) -> void:
	if _is_dead or hp <= 0 or strength <= 0.0:
		return
	var to_center: Vector2 = center - global_position
	var dist: float = to_center.length()
	if dist <= min_dist:
		return
	var mult: float = 0.25 if is_in_group("bosses") else 1.0
	var pull_spd: float = minf(strength * mult, dist * 12.0)
	_external_pull_velocity = (_external_pull_velocity + (to_center / dist) * pull_spd).limit_length(240.0)


func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO, knockback_multiplier: float = 1.0) -> void:
	var packet := DamagePacket.create_physical(amount, knockback_dir, knockback_multiplier)
	take_damage_packet(packet)


func take_damage_packet(packet: DamagePacket) -> DamageResult:
	if _is_dead or hp <= 0 or packet == null:
		return DamageResult.new()

	var resists: Dictionary = elemental_profile.get_resistances_map() if elemental_profile != null else {}
	var immunities: Array[StatusProcData.StatusType] = []
	if elemental_profile != null:
		immunities = elemental_profile.status_immunities
	var taken_mult: float = status_effects.get_damage_taken_multiplier() if is_instance_valid(status_effects) else 1.0
	var result: DamageResult = DamageResolver.resolve(packet, defense, resists, immunities, taken_mult)

	var mark_detonated: bool = false
	if is_instance_valid(status_effects) and not packet.is_dot:
		var mark_bonus: int = status_effects.try_detonate_arcane_mark(packet.is_skill or packet.knockback_multiplier >= 1.5)
		if mark_bonus > 0:
			mark_detonated = true
			var arc_resist: float = float(resists.get(ElementType.Element.ARCANE, 0.0))
			var final_mark: int = maxi(1, int(roundf(float(mark_bonus) * (1.0 - clampf(arc_resist, -1.0, 1.0)))))
			result.total_damage += final_mark
			result.breakdown[ElementType.Element.ARCANE] = int(result.breakdown.get(ElementType.Element.ARCANE, 0)) + final_mark

	if not packet.is_dot and armor > 0 and result.total_damage > 0:
		var raw_armor_dmg: float = float(result.total_damage) * maxf(0.5, packet.armor_damage_mult) + maxf(0.0, packet.armor_pen) * 0.5
		var armor_dmg: int = maxi(1, int(roundf(raw_armor_dmg)))
		var prev_armor: int = armor
		armor = maxi(0, armor - armor_dmg)
		_armor_regen_timer = armor_regen_delay
		_armor_regen_accum = 0.0
		if armor > 0:
			var bypass_ratio: float = clampf(packet.armor_pen / 25.0, 0.0, 0.8)
			var effective_red: float = armor_damage_reduction * (1.0 - bypass_ratio)
			result.total_damage = maxi(1, int(roundf(float(result.total_damage) * (1.0 - effective_red))))
		armor_changed.emit(armor, max_armor)
		if prev_armor > 0 and armor == 0:
			armor_broken.emit()
			AudioManager.play_sfx(&"shield_block")
			if not is_in_group("bosses"):
				_enter_cooldown(0.55)
			elif _special_action == &"":
				_enter_cooldown(0.35)

	hp = maxi(0, hp - result.total_damage)
	health_changed.emit(hp, max_hp)
	_set_combat_engaged(true)
	EnemyHPBar.update_value(_hp_bar, hp, max_hp)
	EnemyHPBar.update_armor(_hp_bar, armor, max_armor)
	if not packet.is_dot and result.total_damage > 0:
		EnemyHPBar.trigger_hit_flash(_hp_bar, result.was_crit)
	var popup_parent: Node = get_parent() if is_instance_valid(get_parent()) else self
	var elev_z: float = get_elevation_z()
	var mid_pos: Vector2 = global_position + Vector2(0.0, -maxf(8.0, body_height * 0.45) - elev_z)
	FloatingDamageNumber.spawn(popup_parent, mid_pos, result)
	if not packet.is_dot and result.total_damage > 0:
		ElementalHitBurst.spawn(popup_parent, mid_pos, result.primary_element, result.was_crit)
		if result.was_crit:
			AudioManager.play_sfx(&"crit_hit")
		elif result.primary_element != ElementType.Element.PHYSICAL:
			AudioManager.play_sfx(&"elemental_hit")

	if packet.knockback_dir != Vector2.ZERO and packet.knockback_multiplier > 0.0:
		_knockback_velocity = packet.knockback_dir.normalized() * knockback_strength * packet.knockback_multiplier

	if stagger_on_hit and _state == AttackState.WINDUP and not packet.is_dot and _special_action == &"" and not is_in_group("bosses"):
		_enter_cooldown(attack_cooldown * 0.6)
	if packet.stun_duration > 0.0 and not packet.is_dot:
		stun(packet.stun_duration)

	var tree := get_tree()
	if packet.trigger_hit_stop and not packet.is_dot:
		var hs_dur: float = packet.hit_stop_duration if packet.hit_stop_duration >= 0.0 else hit_stop_duration
		var sh_int: float = packet.screen_shake_intensity if packet.screen_shake_intensity > 0.0 else shake_intensity
		HitFeedback.trigger_hit_stop(tree, hit_stop_time_scale, hs_dur)
		var cam := get_viewport().get_camera_2d()
		if sh_int >= 2.0:
			HitFeedback.shake_camera_rumble(tree, cam, sh_int, maxf(shake_duration, 0.14), 4)
		else:
			HitFeedback.shake_camera(tree, cam, sh_int, shake_duration)

	if not packet.is_dot and result.total_damage > 0 and is_instance_valid(packet.source) and packet.source.has_method("register_combo_hit"):
		packet.source.register_combo_hit()

	if hp <= 0:
		_last_lethal_chain_depth = packet.chain_depth
		_last_hit_source = packet.source
		result.target_killed = true
		_handle_death()
		return result

	if has_meta(&"glacial_prison_shatter") and not bool(get_meta(&"glacial_shattered", false)):
		if not packet.is_dot and packet.chain_depth == 0 and (packet.is_skill or packet.knockback_multiplier >= 1.5):
			SkillChainReactions.shatter_frozen_enemy(self)

	if mark_detonated and packet.chain_depth < SkillChainReactions.MAX_CHAIN_DEPTH:
		var spawn_parent: Node = get_parent() if is_instance_valid(get_parent()) else self
		SkillChainReactions.trigger_chain_detonation(
			global_position,
			_resolve_chain_player(packet.source),
			max_hp,
			StatusProcData.StatusType.ARCANE_MARK,
			packet.chain_depth + 1,
			spawn_parent
		)

	if not packet.is_dot:
		var attacker: PlayerScript = packet.source as PlayerScript if (packet.source is PlayerScript) else null
		if attacker == null and get_tree() != null:
			attacker = get_tree().get_first_node_in_group("player") as PlayerScript
		if is_instance_valid(attacker) and not attacker.is_dead():
			alert_target(attacker, true)
		if _archetype == &"ghost" and _special_cooldown <= 0.0 and _state == AttackState.CHASE:
			_start_ghost_phase_dash()

	if is_instance_valid(status_effects) and not result.applied_statuses.is_empty():
		for proc in result.applied_statuses:
			status_effects.apply_proc(proc, immunities)
			if stagger_on_hit and _state == AttackState.WINDUP and (proc.status_type == StatusProcData.StatusType.SHOCK or proc.status_type == StatusProcData.StatusType.FREEZE):
				_enter_cooldown(attack_cooldown * 0.6)

	if not packet.is_dot:
		_animator.trigger_hurt(hurt_duration)
		var enemy_id := get_instance_id()
		var restore_check := func() -> bool:
			var enemy := instance_from_id(enemy_id) as Enemy
			return is_instance_valid(enemy) and not enemy._is_dead
		HitFeedback.flash_node(tree, visual, Color(3.0, 3.0, 3.0, 1.0), hurt_color, flash_duration, restore_check)

	return result


func stun(duration: float) -> void:
	if _is_dead or duration <= 0.0:
		return
	if stagger_on_hit:
		_enter_cooldown(duration)
	if is_instance_valid(status_effects):
		status_effects.apply_status(StatusProcData.StatusType.FREEZE, duration, 0.0)
	if domain == EnemyDomain.FLYING:
		force_descend(maxf(duration, cc_ground_duration))


func _setup_elevation() -> void:
	elevation = get_node_or_null("ElevationComponent") as ElevationComponent
	if elevation == null:
		elevation = ElevationComponent.new()
		elevation.name = "ElevationComponent"
		add_child(elevation)
	elevation.body_height = body_height
	var base_r: float = get_body_radius()
	elevation.shadow_radius_x = maxf(8.0, base_r * 0.95)
	elevation.shadow_radius_y = maxf(3.5, base_r * 0.42)
	elevation.auto_apply_gravity = (domain != EnemyDomain.FLYING)
	if is_instance_valid(visual):
		_base_visual_y = visual.position.y
	if domain == EnemyDomain.FLYING:
		_target_z = cruise_z
		elevation.set_z(cruise_z)
		_hover_time = randf() * TAU
	else:
		_target_z = 0.0
		elevation.set_z(0.0)
	_apply_elevation_visuals(elevation.z)


func _update_elevation_ai(delta: float, is_stunned: bool) -> void:
	if not is_instance_valid(elevation):
		return
	if _grounded_cc_timer > 0.0:
		_grounded_cc_timer = maxf(0.0, _grounded_cc_timer - delta)
	if domain == EnemyDomain.FLYING:
		if is_stunned or _grounded_cc_timer > 0.0:
			_target_z = 0.0
		elif _state in [AttackState.WINDUP, AttackState.ATTACK] and not _pending_ranged:
			_target_z = swoop_z
		else:
			_target_z = cruise_z
		var speed: float = descend_speed if _target_z < elevation.z else ascend_speed
		var next_z: float = move_toward(elevation.z, _target_z, speed * delta)
		var display_z: float = next_z
		if not is_stunned and _grounded_cc_timer <= 0.0 and is_equal_approx(_target_z, cruise_z) and cruise_z > 0.0:
			_hover_time += delta * 3.2
			display_z = maxf(0.0, next_z + sin(_hover_time) * 2.5)
		elevation.set_z(next_z)
		_apply_elevation_visuals(display_z)
	else:
		elevation.update_physics(delta)
		_apply_elevation_visuals(elevation.z)


func _apply_elevation_visuals(display_z: float) -> void:
	if is_instance_valid(visual):
		visual.position.y = _base_visual_y - display_z
	if is_instance_valid(_hp_bar) and _hp_bar is ProgressBar:
		_hp_bar.position.y = hp_bar_offset.y - display_z


func force_descend(duration: float = -1.0) -> void:
	if domain != EnemyDomain.FLYING:
		return
	_grounded_cc_timer = maxf(_grounded_cc_timer, cc_ground_duration if duration < 0.0 else duration)
	_target_z = 0.0


func get_elevation_z() -> float:
	return elevation.z if is_instance_valid(elevation) else 0.0


func is_airborne() -> bool:
	return elevation.is_airborne() if is_instance_valid(elevation) else false


func get_z_min() -> float:
	return elevation.get_z_min() if is_instance_valid(elevation) else 0.0


func get_z_max() -> float:
	return elevation.get_z_max() if is_instance_valid(elevation) else body_height


func _on_status_changed(_type: StatusProcData.StatusType, _stacks: int, _dur: float) -> void:
	_sync_status_visuals()


func _on_status_removed(_type: StatusProcData.StatusType) -> void:
	_sync_status_visuals()


func _sync_status_visuals() -> void:
	if not is_instance_valid(status_effects):
		return
	var active := status_effects.get_active_types()
	EnemyHPBar.update_statuses(_hp_bar, active)
	if is_instance_valid(visual) and visual.material is ShaderMaterial:
		var mat := visual.material as ShaderMaterial
		if active.is_empty():
			mat.set_shader_parameter("status_strength", 0.0)
			mat.set_shader_parameter("freeze_overlay", 0.0)
		else:
			var elem := StatusProcData.get_element_for_status(active[0])
			mat.set_shader_parameter("status_tint", ElementType.get_color(elem))
			mat.set_shader_parameter("status_strength", 0.45)
			mat.set_shader_parameter("freeze_overlay", 1.0 if status_effects.is_stunned() else 0.0)


func get_enemy_id() -> StringName:
	if enemy_id != &"":
		return enemy_id
	if not scene_file_path.is_empty():
		return StringName(scene_file_path.get_file().get_basename())
	return StringName(name.to_snake_case())


func _resolve_chain_player(src: Node) -> Node:
	if src is PlayerScript and is_instance_valid(src):
		return src
	if get_tree() != null:
		return get_tree().get_first_node_in_group("player")
	return null


func _handle_death() -> void:
	_is_dead = true
	if _is_phasing:
		_end_phase_dash()
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	if &"death_nova" in unlocked_extras:
		_trigger_elemental_burst(44.0, maxi(6, int(roundf(float(contact_damage) * 0.9))))
	if has_meta(&"glacial_prison_shatter") and not bool(get_meta(&"glacial_shattered", false)):
		SkillChainReactions.shatter_frozen_enemy(self)
	if is_instance_valid(status_effects) and _last_lethal_chain_depth < SkillChainReactions.MAX_CHAIN_DEPTH:
		var active_statuses := status_effects.get_active_types()
		if not active_statuses.is_empty():
			var spawn_parent: Node = get_parent() if is_instance_valid(get_parent()) else self
			SkillChainReactions.trigger_chain_detonation(
				global_position,
				_resolve_chain_player(_last_hit_source),
				max_hp,
				active_statuses[0],
				_last_lethal_chain_depth + 1,
				spawn_parent
			)
	if is_instance_valid(status_effects):
		status_effects.clear_all()
	remove_from_group("enemies")
	defeated.emit()
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("report_enemy_killed"):
		qm.report_enemy_killed(get_enemy_id())
	var rm := get_node_or_null("/root/RecordsManager")
	if is_instance_valid(rm) and rm.has_method("record_enemy_defeat"):
		var rec_summary: Dictionary = rm.record_enemy_defeat(self)
		var new_entries: Variant = rec_summary.get("new_entries", [])
		if new_entries is Array and not (new_entries as Array).is_empty():
			var pm := get_node_or_null("/root/PromptManager")
			if is_instance_valid(pm) and pm.has_method("show_unlock_banner"):
				for item in (new_entries as Array):
					if item is Dictionary:
						var d := item as Dictionary
						pm.show_unlock_banner(
							StringName("compendium_%s_%s" % [str(d.get("category", "")), str(d.get("id", ""))]),
							String(d.get("display_name", "New Entry")),
							String(d.get("subtitle", "Recorded in Compendium")),
							BookUIScript.get_book_icon_texture(),
							&"",
							3.0
						)
	_spawn_gold_drops()
	_spawn_item_drops()
	if is_instance_valid(visual):
		visual.modulate = _base_color

	if _animator.play_death():
		velocity = Vector2.ZERO
		var body_col := get_node_or_null("BodyCollision") as CollisionShape2D
		if body_col != null:
			body_col.set_deferred("disabled", true)
		var hurtbox := get_node_or_null("Hurtbox") as Area2D
		if hurtbox != null:
			hurtbox.set_deferred("monitoring", false)
			hurtbox.set_deferred("monitorable", false)
		if is_instance_valid(_hp_bar):
			_hp_bar.visible = false
		EnemyHPBar.unregister_enemy(self)
		return

	EnemyHPBar.unregister_enemy(self)
	queue_free()


func _on_detection_area_body_entered(body: Node2D) -> void:
	if body is PlayerScript:
		var player := body as PlayerScript
		if not player.is_dead():
			alert_target(player, true)


func _on_detection_area_body_exited(_body: Node2D) -> void:
	pass


func alert_target(player: PlayerScript, propagate_to_pack: bool = false) -> void:
	if _is_dead or not is_instance_valid(player) or player.is_dead():
		return
	var was_unaware: bool = (_target == null)
	_target = player
	_threat_memory_timer = float(_rarity_profile.get("memory", 3.5))
	_set_combat_engaged(true)
	if was_unaware and (_state == AttackState.PATROL or _state == AttackState.RETURN):
		_state = AttackState.ALERT
		_state_timer = 0.16
		_spawn_alert_indicator()
	if propagate_to_pack and get_tree() != null:
		var rally_r: float = float(_rarity_profile.get("rally_radius", 80.0))
		for other in get_tree().get_nodes_in_group("enemies"):
			if other == self or not is_instance_valid(other) or not (other is Node2D):
				continue
			if not other.has_method("alert_target"):
				continue
			var other_target: Variant = other.get("_target")
			if is_instance_valid(other_target):
				continue
			var dist: float = global_position.distance_to((other as Node2D).global_position)
			var same_pack: bool = (_pack_id != &"" and other.get("_pack_id") == _pack_id)
			var eff_rally: float = rally_r * 1.45 if same_pack else rally_r
			if dist <= eff_rally:
				other.call("alert_target", player, false)


func _exit_combat_to_return() -> void:
	_set_combat_engaged(false)
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	if _is_phasing:
		_end_phase_dash()
	_special_action = &""
	_nav_path = PackedVector2Array()
	_state = AttackState.RETURN
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _spawn_alert_indicator() -> void:
	var lbl := Label.new()
	lbl.text = "!"
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.04, 0.04, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = Vector2(-3.0, hp_bar_offset.y - 16.0 - get_elevation_z())
	lbl.z_index = 10
	add_child(lbl)
	var lid: int = lbl.get_instance_id()
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 8.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.50).set_delay(0.18)
	tw.tween_callback(func() -> void:
		var node := instance_from_id(lid) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


func _init_default_armor_and_bar_profile() -> void:
	var eid: String = String(get_enemy_id())
	if eid == "dragon_boss":
		is_calamity = true
		if boss_title.is_empty():
			boss_title = "Pyreclaw"
		if boss_epithet.is_empty():
			boss_epithet = "The Ash-Wing Sovereign"
		if phase_thresholds.is_empty():
			phase_thresholds = PackedFloat32Array([0.66, 0.33])
		if max_armor <= 0:
			max_armor = 140
			armor_regen_delay = 7.5
			armor_regen_rate = 18.0
	elif eid == "orc":
		if is_in_group("bosses"):
			if boss_title.is_empty():
				boss_title = "Grommash"
			if boss_epithet.is_empty():
				boss_epithet = "Ironjaw, Floor Warden"
			if phase_thresholds.is_empty():
				phase_thresholds = PackedFloat32Array([0.5])
			if max_armor <= 0:
				max_armor = 90
				armor_regen_delay = 6.5
				armor_regen_rate = 14.0
		elif max_armor <= 0:
			max_armor = 55
			armor_regen_delay = 7.0
			armor_regen_rate = 10.0
	elif eid.begins_with("rhino_beetle") or eid.begins_with("stag_beetle"):
		if max_armor <= 0:
			max_armor = 36
			armor_regen_delay = 0.0
			armor_regen_rate = 0.0


func _step_armor_regen(delta: float) -> void:
	if max_armor <= 0 or armor >= max_armor or armor_regen_rate <= 0.0:
		return
	if _armor_regen_timer > 0.0:
		_armor_regen_timer = maxf(0.0, _armor_regen_timer - delta)
		return
	_armor_regen_accum += armor_regen_rate * delta
	if _armor_regen_accum >= 1.0:
		var gain: int = int(floorf(_armor_regen_accum))
		_armor_regen_accum -= float(gain)
		armor = mini(max_armor, armor + gain)
		armor_changed.emit(armor, max_armor)
		EnemyHPBar.update_armor(_hp_bar, armor, max_armor)


func _set_combat_engaged(engaged: bool) -> void:
	if _combat_engaged == engaged:
		return
	_combat_engaged = engaged
	combat_engaged_changed.emit(engaged)
	EnemyHPBar.set_engaged(_hp_bar, engaged)


func is_combat_engaged() -> bool:
	return _combat_engaged


func _get_room_origin() -> Vector2:
	var parent_2d := get_parent() as Node2D
	return parent_2d.global_position if is_instance_valid(parent_2d) else Vector2.ZERO


func _pick_patrol_point(radius: float) -> Vector2:
	var is_flying: bool = (domain == EnemyDomain.FLYING)
	var origin: Vector2 = _get_room_origin()
	for _attempt in range(8):
		var ang: float = randf() * TAU
		var dist: float = randf_range(radius * 0.35, radius)
		var candidate: Vector2 = _home_pos + Vector2.RIGHT.rotated(ang) * dist
		if _nav_grid != null and _nav_grid.has_method("is_local_pos_walkable"):
			if not bool(_nav_grid.call("is_local_pos_walkable", candidate - origin, is_flying)):
				continue
		if EnemyArchetypeAI.has_clear_los(get_world_2d(), global_position + Vector2(0.0, -6.0), candidate + Vector2(0.0, -6.0), is_flying):
			return candidate
	return _home_pos


func _steer_toward(dest_global: Vector2, delta: float, direct_only: bool) -> Vector2:
	var is_flying: bool = (domain == EnemyDomain.FLYING)
	var from_eye: Vector2 = global_position + Vector2(0.0, -6.0)
	var to_eye: Vector2 = dest_global + Vector2(0.0, -6.0)
	var direct_dir: Vector2 = (dest_global - global_position).normalized()
	if direct_dir == Vector2.ZERO:
		return Vector2.ZERO

	if EnemyArchetypeAI.has_clear_los(get_world_2d(), from_eye, to_eye, is_flying):
		return direct_dir

	if not direct_only and _nav_grid != null and _nav_grid.has_method("find_local_path"):
		_nav_repath_timer -= delta
		if _nav_repath_timer <= 0.0 or _nav_path_idx >= _nav_path.size():
			_nav_repath_timer = randf_range(0.22, 0.34)
			var origin: Vector2 = _get_room_origin()
			_nav_path = _nav_grid.call("find_local_path", global_position - origin, dest_global - origin, is_flying)
			_nav_path_idx = 0
		if _nav_path_idx < _nav_path.size():
			var origin: Vector2 = _get_room_origin()
			while _nav_path_idx < _nav_path.size() and global_position.distance_to(origin + _nav_path[_nav_path_idx]) <= 10.0:
				_nav_path_idx += 1
			if _nav_path_idx < _nav_path.size():
				var wp: Vector2 = origin + _nav_path[_nav_path_idx]
				var wp_dir: Vector2 = (wp - global_position).normalized()
				if wp_dir != Vector2.ZERO:
					return wp_dir

	return EnemyArchetypeAI.steer_around_obstacles(get_world_2d(), global_position, direct_dir, 24.0, is_flying, _strafe_sign)


func _start_ghost_phase_dash() -> void:
	if not _has_living_target():
		return
	var away: Vector2 = (global_position - _target.global_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_strafe_sign = -_strafe_sign
	var side_dir: Vector2 = away.rotated(_strafe_sign * 1.15)
	_reposition_dir = EnemyArchetypeAI.steer_around_obstacles(get_world_2d(), global_position, side_dir, 30.0, true, _strafe_sign)
	_state = AttackState.REPOSITION
	_state_timer = 0.20
	_special_cooldown = 4.2
	_is_phasing = true
	if is_instance_valid(visual):
		visual.modulate = Color(_base_color.r, _base_color.g, _base_color.b, 0.45)


func _end_phase_dash() -> void:
	_is_phasing = false
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _resolve_projectile_style() -> EnemyProjectile.Style:
	if &"ranged_throw" in unlocked_extras and attack_mode == AttackMode.MELEE:
		return EnemyProjectile.Style.THROWN_AXE
	return projectile_style


func _start_ranged_strafe_reposition() -> void:
	if not _has_living_target():
		_enter_cooldown()
		return
	var away: Vector2 = (global_position - _target.global_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	if randf() < 0.35:
		_strafe_sign = -_strafe_sign
	var dist: float = global_position.distance_to(_target.global_position)
	var strafe_angle: float = 1.45 * _strafe_sign if dist >= preferred_min_range + 14.0 else 0.75 * _strafe_sign
	var is_flying: bool = (domain == EnemyDomain.FLYING)
	_reposition_dir = EnemyArchetypeAI.steer_around_obstacles(get_world_2d(), global_position, away.rotated(strafe_angle), 24.0, is_flying, _strafe_sign)
	_state = AttackState.REPOSITION
	_state_timer = 0.32
	_post_reposition_cooldown = maxf(0.45, attack_cooldown * 0.72)
	_is_phasing = false


func _enter_windup(dir: Vector2, custom_duration: float = -1.0) -> void:
	var dur: float = custom_duration if custom_duration > 0.0 else windup_duration
	_windup_total_dur = dur
	_state = AttackState.WINDUP
	_state_timer = dur
	_attack_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	_has_hit_player = false
	_telegraph_locked = false
	_animator.pick_attack_animation()
	_setup_windup_telegraph(dur)


func _setup_windup_telegraph(dur: float) -> void:
	if not is_instance_valid(_telegraph):
		return
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.PHYSICAL
	if _special_action == &"spore_burst":
		_telegraph.show_aoe(46.0, dur, elem)
	elif _special_action == &"shockwave_slam":
		_telegraph.show_aoe(52.0, dur, elem)
	elif _special_action == &"orc_slam":
		_telegraph.show_aoe(58.0, dur, elem)
	elif _special_action == &"cleave_arc":
		_telegraph.show_cone(_attack_dir, 60.0, 0.95, dur, elem)
	elif _special_action == &"charge":
		_telegraph.show_charge_lane(_attack_dir, 82.0, 14.0, dur, elem)
	elif _pending_ranged and (&"spread_shot" in unlocked_extras):
		_telegraph.show_cone(_attack_dir, minf(ranged_attack_range * 0.72, 108.0), 0.34, dur, elem)
	else:
		# Basic normal attacks: hidden in real gameplay, visible only when DevTools F9 debug lines are ON.
		var warn_len: float = ranged_attack_range * 0.78 if _pending_ranged else attack_range + 12.0
		_telegraph.show_line(_attack_dir, warn_len, dur, elem, _pending_ranged)


func _enter_attack() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	_state = AttackState.ATTACK
	_has_hit_player = false
	_ranged_fired = false
	if _pending_ranged:
		var v_count: int = int(_rarity_profile.get("volley_count", 1)) if not (&"spread_shot" in unlocked_extras) else 1
		_state_timer = 0.08 + float(maxi(0, v_count - 1)) * 0.14
	elif _special_action == &"charge":
		_state_timer = 0.28
	elif _special_action == &"spore_burst":
		_state_timer = 0.14
		_trigger_elemental_burst(46.0, maxi(8, int(roundf(float(contact_damage) * 1.1))))
	elif _special_action == &"shockwave_slam":
		_state_timer = 0.16
		_trigger_elemental_burst(52.0, maxi(10, int(roundf(float(contact_damage) * 1.35))))
		_shake_boss_camera(1.6, 0.16)
	elif _special_action == &"orc_slam":
		_state_timer = 0.18
		_trigger_elemental_burst(58.0, maxi(12, int(roundf(float(contact_damage) * 1.55))))
		_shake_boss_camera(2.2, 0.20)
	elif _special_action == &"cleave_arc":
		_state_timer = 0.22
		_execute_cleave_arc(62.0, 1.0, maxi(10, int(roundf(float(contact_damage) * 1.40))))
	else:
		_state_timer = attack_duration
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _is_mini_boss_or_boss() -> bool:
	if is_in_group("bosses"):
		return true
	return variant_data != null and variant_data.tier == EnemyVariantData.Tier.MINI_BOSS


func _try_start_special_attack(dist: float, to_target: Vector2, has_los: bool, _effective_attack_range: float) -> bool:
	if _special_cooldown > 0.0 or attack_mode == AttackMode.RANGED:
		return false
	var dir: Vector2 = to_target.normalized() if to_target != Vector2.ZERO else Vector2.RIGHT

	if _archetype == &"beetle" and dist >= 44.0 and dist <= 105.0 and has_los:
		_pending_ranged = false
		_special_action = &"charge"
		_enter_windup(dir, 0.58)
		return true

	if _archetype == &"mushroom" and dist <= 44.0:
		_pending_ranged = false
		_special_action = &"spore_burst"
		_enter_windup(dir, 0.56)
		return true

	if _archetype == &"orc":
		if _is_mini_boss_or_boss() and _orc_use_slam_next and dist <= 56.0:
			_orc_use_slam_next = false
			_pending_ranged = false
			_special_action = &"orc_slam"
			_enter_windup(dir, 0.78)
			return true
		if dist <= 58.0:
			_orc_use_slam_next = _is_mini_boss_or_boss()
			_pending_ranged = false
			_special_action = &"cleave_arc"
			_enter_windup(dir, 0.66)
			return true

	if (&"shockwave_slam" in unlocked_extras) and dist <= 50.0:
		_pending_ranged = false
		_special_action = &"shockwave_slam"
		_enter_windup(dir, 0.68)
		return true

	return false


func _finish_attack_state() -> void:
	if _pending_ranged and _archetype == &"ghost" and _special_cooldown <= 0.0 and _has_living_target():
		_start_ghost_phase_dash()
	elif _pending_ranged and attack_mode == AttackMode.RANGED and _has_living_target():
		_start_ranged_strafe_reposition()
	elif _special_action == &"charge":
		_special_cooldown = 4.2
		_special_action = &""
		_enter_cooldown(1.30)
	elif _special_action == &"spore_burst":
		_special_cooldown = 4.8
		_special_action = &""
		_enter_cooldown(1.20)
	elif _special_action == &"shockwave_slam":
		_special_cooldown = 5.0
		_special_action = &""
		_enter_cooldown(1.25)
	elif _special_action == &"cleave_arc":
		_special_cooldown = 4.0
		_special_action = &""
		_enter_cooldown(1.10)
	elif _special_action == &"orc_slam":
		_special_cooldown = 4.6
		_special_action = &""
		_enter_cooldown(1.35)
	else:
		_enter_cooldown()


func _execute_cleave_arc(radius: float, half_angle_rad: float, cleave_dmg: int) -> void:
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.PHYSICAL
	var col: Color = Color(1.0, 0.72, 0.35, 0.8) if elem == ElementType.Element.PHYSICAL else ElementType.get_color(elem)
	var arc := Polygon2D.new()
	var pts := PackedVector2Array([Vector2.ZERO])
	var base_ang: float = _attack_dir.angle()
	var segs: int = 16
	for i in range(segs + 1):
		var a: float = lerpf(base_ang - half_angle_rad, base_ang + half_angle_rad, float(i) / float(segs))
		pts.append(Vector2(cos(a), sin(a)) * radius)
	arc.polygon = pts
	arc.color = Color(col.r, col.g, col.b, 0.50)
	arc.global_position = global_position
	arc.scale = Vector2(0.45, 0.45)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(arc)
	var aid: int = arc.get_instance_id()
	var tw := arc.create_tween()
	tw.tween_property(arc, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(arc, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(aid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)
	_shake_boss_camera(1.4, 0.12)

	if _has_living_target():
		var to_p: Vector2 = _target.global_position - global_position
		if to_p.length() <= radius and (to_p == Vector2.ZERO or absf(_attack_dir.angle_to(to_p.normalized())) <= half_angle_rad):
			var push_dir: Vector2 = to_p.normalized() if to_p != Vector2.ZERO else _attack_dir
			var packet := DamagePacket.create_elemental(elem, cleave_dmg, push_dir, 1.55, self)
			if elemental_profile != null and elemental_profile.innate_proc != null:
				packet.add_proc(elemental_profile.innate_proc)
			if _target.has_method("take_damage_packet"):
				_target.take_damage_packet(packet)


func _shake_boss_camera(intensity: float, dur: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		HitFeedback.shake_camera_rumble(tree, cam, intensity, dur, 4)


func _fire_ranged_attack(base_dir: Vector2 = Vector2.ZERO) -> void:
	var style_to_use: EnemyProjectile.Style = _resolve_projectile_style()
	var eff_speed: float = EnemyArchetypeAI.get_projectile_speed_for_style(
		style_to_use,
		projectile_speed,
		float(_rarity_profile.get("proj_speed_mult", 1.0))
	)
	var dir: Vector2 = base_dir if base_dir != Vector2.ZERO else _attack_dir
	if _has_living_target() and dir == Vector2.ZERO:
		var lead_factor: float = float(_rarity_profile.get("lead_factor", 0.0))
		dir = EnemyArchetypeAI.compute_aim_direction(global_position, _target, eff_speed, lead_factor)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT

	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.PHYSICAL
	var procs: Array[StatusProcData] = []
	if elemental_profile != null and elemental_profile.innate_proc != null:
		procs.append(elemental_profile.innate_proc)

	var angles: Array[float] = [0.0]
	if &"spread_shot" in unlocked_extras:
		angles = [-0.26, 0.0, 0.26]

	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var start_z: float = 10.0 + get_elevation_z()
	var p_z: float = float(_target.call("get_elevation_z")) if (_has_living_target() and _target.has_method("get_elevation_z")) else 0.0
	var ground_dist: float = global_position.distance_to(_target.global_position) if _has_living_target() else 80.0
	for ang in angles:
		var proj := EnemyProjectile.new()
		proj.global_position = global_position + dir.rotated(ang) * 10.0
		proj.setup(dir.rotated(ang), eff_speed, projectile_damage, elem, style_to_use, procs, self)
		proj.setup_elevation(start_z, 8.0 + p_z, maxf(18.0, ground_dist - 10.0))
		parent_node.add_child(proj)


func _trigger_elemental_burst(radius: float, burst_dmg: int) -> void:
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.PHYSICAL
	var col: Color = ElementType.get_color(elem)
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(20):
		var a: float = (float(i) / 20.0) * TAU
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	ring.polygon = pts
	ring.color = Color(col.r, col.g, col.b, 0.45)
	ring.global_position = global_position
	ring.scale = Vector2(0.2, 0.2)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(ring)
	var ring_id: int = ring.get_instance_id()
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.26)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(ring_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	if _has_living_target() and global_position.distance_to(_target.global_position) <= radius:
		var push_dir: Vector2 = (_target.global_position - global_position).normalized()
		var packet := DamagePacket.create_elemental(elem, burst_dmg, push_dir, 1.4, self)
		if elemental_profile != null and elemental_profile.innate_proc != null:
			packet.add_proc(elemental_profile.innate_proc)
		if _target.has_method("take_damage_packet"):
			_target.take_damage_packet(packet)


func _enter_cooldown(duration: float = -1.0) -> void:
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	_state = AttackState.COOLDOWN
	_state_timer = duration if duration >= 0.0 else attack_cooldown
	if is_instance_valid(visual):
		visual.modulate = _base_color


func _try_hit_player() -> void:
	if _has_hit_player or contact_damage <= 0 or not _has_living_target():
		return
	var e_z_min: float = get_z_min()
	var e_z_max: float = get_z_max()
	var t_z_min: float = float(_target.call("get_z_min")) if _target.has_method("get_z_min") else 0.0
	var t_z_max: float = float(_target.call("get_z_max")) if _target.has_method("get_z_max") else 18.0
	if not ElevationComponent.overlaps_band(e_z_min, e_z_max, t_z_min, t_z_max):
		return
	var effective_hit_radius: float = attack_hit_radius + get_reach_bonus()
	if global_position.distance_to(_target.global_position) <= effective_hit_radius:
		_has_hit_player = true
		var push_dir := (_target.global_position - global_position).normalized()
		var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.PHYSICAL
		var packet := DamagePacket.create_elemental(elem, contact_damage, push_dir, 1.0, self)
		if elemental_profile != null and elemental_profile.innate_proc != null:
			packet.add_proc(elemental_profile.innate_proc)
		if _target.has_method("take_damage_packet"):
			_target.take_damage_packet(packet)
		else:
			_target.take_damage(contact_damage, push_dir)


func _has_living_target() -> bool:
	return is_instance_valid(_target) and not _target.is_dead()


func _compute_separation() -> Vector2:
	if separation_radius <= 0.0 or separation_strength <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	var my_r: float = get_body_radius()
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not (other is Node2D):
			continue
		var other_r: float = float(other.call("get_body_radius")) if other.has_method("get_body_radius") else 9.0
		var req_sep: float = maxf(separation_radius, (my_r + other_r) * 1.15)
		var diff: Vector2 = global_position - (other as Node2D).global_position
		var dist: float = diff.length()
		if dist > 0.001 and dist < req_sep:
			push += diff.normalized() * ((req_sep - dist) / req_sep)
	if push == Vector2.ZERO:
		return Vector2.ZERO
	return push.limit_length(1.0) * separation_strength


func get_body_radius() -> float:
	if not is_instance_valid(_body_collision):
		_body_collision = get_node_or_null("BodyCollision") as CollisionShape2D
	if is_instance_valid(_body_collision) and _body_collision.shape != null:
		var s := _body_collision.shape
		if s is CircleShape2D:
			return (s as CircleShape2D).radius * maxf(absf(_body_collision.scale.x), absf(_body_collision.scale.y))
		if s is CapsuleShape2D:
			var cap := s as CapsuleShape2D
			var horiz_extent: float = cap.height * 0.5 if absf(sin(_body_collision.rotation)) > 0.5 else cap.radius
			return horiz_extent * maxf(absf(_body_collision.scale.x), absf(_body_collision.scale.y))
		if s is RectangleShape2D:
			var rect := s as RectangleShape2D
			return maxf(rect.size.x, rect.size.y) * 0.5 * maxf(absf(_body_collision.scale.x), absf(_body_collision.scale.y))
	return 9.0


func get_reach_bonus() -> float:
	return maxf(0.0, get_body_radius() - 9.0)


func _ensure_unique_collision_shapes() -> void:
	if is_instance_valid(_body_collision) and _body_collision.shape != null:
		_body_collision.shape = _body_collision.shape.duplicate() as Shape2D
	if is_instance_valid(_hurtbox_shape) and _hurtbox_shape.shape != null:
		_hurtbox_shape.shape = _hurtbox_shape.shape.duplicate() as Shape2D
	if is_instance_valid(detection_shape) and detection_shape.shape != null:
		detection_shape.shape = detection_shape.shape.duplicate() as Shape2D


func _update_flying_player_collision() -> void:
	if domain != EnemyDomain.FLYING:
		return
	var tree := get_tree()
	if tree == null:
		return
	var p := _target if is_instance_valid(_target) else (tree.get_first_node_in_group("player") as PlayerScript)
	if not is_instance_valid(p):
		return
	var p_z_min: float = float(p.call("get_z_min")) if p.has_method("get_z_min") else 0.0
	var p_z_max: float = float(p.call("get_z_max")) if p.has_method("get_z_max") else 18.0
	var should_exempt: bool = not ElevationComponent.overlaps_band(get_z_min(), get_z_max(), p_z_min, p_z_max)
	if should_exempt and not _flying_player_exempt:
		add_collision_exception_with(p)
		_flying_player_exempt = true
	elif not should_exempt and _flying_player_exempt:
		var p_r: float = float(p.call("get_body_radius")) if p.has_method("get_body_radius") else 6.0
		if global_position.distance_to(p.global_position) >= get_body_radius() + p_r + 2.0:
			remove_collision_exception_with(p)
			_flying_player_exempt = false


func _spawn_gold_drops() -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var total_gold: int = _compute_gold_drop()
	if total_gold <= 0:
		return

	var drop_scene := load("res://items/gold_drop.tscn") as PackedScene
	if drop_scene == null:
		return

	var coin_count: int = 1
	if variant_data != null:
		match variant_data.tier:
			EnemyVariantData.Tier.ELITE:
				coin_count = 2
			EnemyVariantData.Tier.MINI_BOSS:
				coin_count = 4
	coin_count = mini(coin_count, total_gold)

	var base_share: int = total_gold / coin_count
	var remainder: int = total_gold % coin_count
	for i in range(coin_count):
		var drop := drop_scene.instantiate() as Node2D
		if drop == null:
			continue
		drop.set("gold_amount", base_share + (1 if i < remainder else 0))
		drop.position = position
		parent_node.call_deferred("add_child", drop)


func _spawn_item_drops() -> void:
	var parent_node: Node = get_parent()
	if not is_instance_valid(parent_node):
		return
	var lm := get_node_or_null("/root/LootManager")
	if not is_instance_valid(lm) or not lm.has_method("spawn_chests_for_enemy"):
		return
	var src_tier: int = 0 # LootManager.SourceTier.NORMAL
	if is_in_group("bosses"):
		src_tier = 3
	elif variant_data != null:
		match variant_data.tier:
			EnemyVariantData.Tier.ELITE:
				src_tier = 1
			EnemyVariantData.Tier.MINI_BOSS:
				src_tier = 2
	lm.spawn_chests_for_enemy(
		parent_node,
		position,
		src_tier,
		loot_table_override,
		bonus_loot_entries,
		loot_chance_multiplier,
		max_loot_chests
	)
	if is_in_group("bosses"):
		_spawn_boss_teleport_scroll_drop(parent_node)


func _spawn_boss_teleport_scroll_drop(parent_node: Node) -> void:
	const SCROLL_ITEM_PATH := "res://data/items/consumables/teleport_scroll.tres"
	const CHEST_SCENE_PATH := "res://items/treasure_chest.tscn"
	if not ResourceLoader.exists(SCROLL_ITEM_PATH) or not ResourceLoader.exists(CHEST_SCENE_PATH):
		return
	var scroll_item := load(SCROLL_ITEM_PATH) as Resource
	var chest_scene := load(CHEST_SCENE_PATH) as PackedScene
	if scroll_item == null or chest_scene == null:
		return
	var chest := chest_scene.instantiate() as Node2D
	if chest == null:
		return
	chest.position = position
	if chest.has_method("setup"):
		chest.call("setup", 0, scroll_item, 1, Vector2(0.0, 26.0))
	parent_node.call_deferred("add_child", chest)


func _compute_gold_drop() -> int:
	var min_g: int = maxi(0, gold_reward_min)
	var max_g: int = maxi(min_g, gold_reward_max)
	if max_g <= 0:
		return 0
	var base_gold: float = float(randi_range(min_g, max_g))

	var zone_order: int = 1
	var floor_num: int = 1
	var dm := get_node_or_null("/root/DungeonManager")
	if is_instance_valid(dm) and bool(dm.get("is_in_dungeon")):
		floor_num = maxi(1, int(dm.get("current_floor")))
		var az: Variant = dm.get("active_zone")
		if az != null:
			zone_order = maxi(1, int(az.get("zone_order")))

	var zone_mult: float = 1.0 + float(zone_order - 1) * 0.50
	var floor_mult: float = 1.0 + float(floor_num - 1) * 0.25
	var tier_mult: float = 1.0
	if variant_data != null:
		match variant_data.tier:
			EnemyVariantData.Tier.ELEMENTAL_VARIANT:
				tier_mult = 1.35
			EnemyVariantData.Tier.ELITE:
				tier_mult = 2.0
			EnemyVariantData.Tier.MINI_BOSS:
				tier_mult = 3.5
		tier_mult *= maxf(0.1, variant_data.gold_multiplier)

	return maxi(1, int(roundf(base_gold * zone_mult * floor_mult * tier_mult)))
