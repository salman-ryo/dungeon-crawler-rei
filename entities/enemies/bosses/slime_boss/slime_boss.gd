extends "res://entities/enemies/enemy.gd"
class_name SlimeBoss
## Zone 1 Cavern Boss ("Crystallis — The Prism-Core Sovereign").
## Phase 2: Physical Immunity while Crystal Shell Armor > 0, Magic Armor-Break into a 6.0s
## Core-Exposed Physical Vulnerability phase, and anti-soft-lock safeguard.
## Phase 3: 4 Signature Boss Attacks (Leap Slam, Wall-Bounce Charge, Globule Volley, Wave Ring)
## plus distinct physical & hybrid AI behaviors for split generations 1-3.

const CrystalShardTexPath := "res://assets/art/enemies/slime_boss/crystal_shard.png"
const ProfileArmored := preload("res://data/combat/profiles/slime_boss_armored.tres")
const ProfileExposed := preload("res://data/combat/profiles/slime_boss_exposed.tres")
const ProfileSplitPhysical := preload("res://data/combat/profiles/slime_split_physical.tres")
const SlimeGlobuleScene := preload("res://entities/enemies/bosses/slime_boss/slime_globule_projectile.tscn")
const SlimePuddleScene := preload("res://entities/enemies/bosses/slime_boss/slime_puddle.tscn")
const SkillDatabaseScript := preload("res://skills/skill_database.gd")
const SkillDataScript := preload("res://skills/skill_data.gd")
const SlimeEncounterControllerScript := preload("res://entities/enemies/bosses/slime_boss/slime_encounter_controller.gd")

signal encounter_cleared

const SLIME_BOSS_SCENE_PATH := "res://entities/enemies/bosses/slime_boss/slime_boss.tscn"
const CORE_EXPOSED_DURATION: float = 6.0
const MANA_ORB_COOLDOWN: float = 6.5
const MAX_ACTIVE_MANA_ORBS: int = 2
const SPLIT_GRACE_DURATION: float = 0.35

const GEN_CONFIG: Dictionary = {
	0: {
		"scale": 1.00,
		"max_hp": 450,
		"max_armor": 120,
		"move_speed": 42.0,
		"contact_damage": 16,
		"attack_range": 42.0,
		"attack_hit_radius": 38.0,
		"body_radius": 20.0,
		"body_height_col": 52.0,
		"hurt_size": Vector2(72.0, 52.0),
		"body_height_val": 48.0,
		"hp_bar_offset": Vector2(-18.0, -68.0),
	},
	1: {
		"scale": 0.68,
		"max_hp": 120,
		"max_armor": 0,
		"move_speed": 54.0,
		"contact_damage": 12,
		"attack_range": 32.0,
		"attack_hit_radius": 28.0,
		"body_radius": 14.0,
		"body_height_col": 36.0,
		"hurt_size": Vector2(48.0, 36.0),
		"body_height_val": 34.0,
		"hp_bar_offset": Vector2(-14.0, -48.0),
	},
	2: {
		"scale": 0.46,
		"max_hp": 55,
		"max_armor": 0,
		"move_speed": 64.0,
		"contact_damage": 9,
		"attack_range": 26.0,
		"attack_hit_radius": 22.0,
		"body_radius": 9.5,
		"body_height_col": 24.0,
		"hurt_size": Vector2(34.0, 26.0),
		"body_height_val": 24.0,
		"hp_bar_offset": Vector2(-12.0, -34.0),
	},
	3: {
		"scale": 0.26,
		"max_hp": 26,
		"max_armor": 0,
		"move_speed": 74.0,
		"contact_damage": 7,
		"attack_range": 22.0,
		"attack_hit_radius": 18.0,
		"body_radius": 6.0,
		"body_height_col": 16.0,
		"hurt_size": Vector2(24.0, 20.0),
		"body_height_val": 16.0,
		"hp_bar_offset": Vector2(-10.0, -24.0),
	},
}

@export_range(0, 3, 1) var split_generation: int = 0
@export var core_exposed_duration: float = CORE_EXPOSED_DURATION

@onready var armor_overlay: AnimatedSprite2D = get_node_or_null("ArmorOverlay") as AnimatedSprite2D

var _is_core_exposed: bool = false
var _exposed_timer: float = 0.0
var _shown_immune_hint: bool = false
var _armor_rattle_timer: float = 0.0
var _mana_orb_timer: float = 2.0
var _active_mana_orbs: Array[WeakRef] = []
var _core_glow_node: Node2D = null
var _base_visual_pos: Vector2 = Vector2(0.0, -52.0)
var _crystal_shard_tex: Texture2D = null

# Phase 3 attack state
var _boss_pattern_index: int = 0
var _wave_ring_cooldown: float = 0.0
var _leap_target_pos: Vector2 = Vector2.ZERO
var _leap_target_telegraph: AttackTelegraph = null
var _leap_horiz_vel: Vector2 = Vector2.ZERO
var _leap_launched: bool = false
var _leap_radius: float = 72.0
var _charge_dir: Vector2 = Vector2.RIGHT
var _charge_bounces_left: int = 0
var _charge_bounce_cooldown: float = 0.0
var _charge_hit_player: bool = false
var _charge_puddle_timer: float = 0.0
var _charge_puddles_dropped: int = 0
var _slingshot_pull_offset: Vector2 = Vector2.ZERO

# Phase 4 split encounter state
var _encounter_controller: SlimeEncounterControllerScript = null
var _spawn_grace_timer: float = 0.0
var _last_hit_dir: Vector2 = Vector2.RIGHT
var _pending_split_impulse: Vector2 = Vector2.ZERO
var _pending_jump_pop: bool = false
var _pending_room_nav_grid: Variant = null
var _pending_room_home: Vector2 = Vector2.ZERO
var _pending_room_pack: StringName = &""
var _pending_room_role: int = -1
var _pending_alert_target: PlayerScript = null


func set_encounter_controller(ctrl: SlimeEncounterControllerScript) -> void:
	_encounter_controller = ctrl


func get_encounter_controller() -> SlimeEncounterControllerScript:
	return _encounter_controller


func _ready() -> void:
	_configure_generation_defaults()
	if split_generation == 0:
		add_to_group("bosses")
	else:
		add_to_group("boss_splits")
	if _encounter_controller == null:
		_encounter_controller = SlimeEncounterControllerScript.new()
	if split_generation == 0 and not _encounter_controller.encounter_cleared.is_connected(_on_controller_encounter_cleared):
		_encounter_controller.encounter_cleared.connect(_on_controller_encounter_cleared)
	super._ready()
	_encounter_controller.register_slime(self)
	if split_generation == 0:
		_encounter_controller.report_boss_armor(armor, max_armor)

	if is_instance_valid(elevation):
		elevation.show_shadow = false
	if is_instance_valid(visual) and visual is Node2D:
		_base_visual_pos = (visual as Node2D).position
	_setup_core_glow_node()
	_sync_armor_overlay_visibility(false)

	if not armor_broken.is_connected(_on_crystal_armor_broken):
		armor_broken.connect(_on_crystal_armor_broken)

	if _pending_room_nav_grid != null or _pending_room_home != Vector2.ZERO:
		var origin: Vector2 = _get_room_origin()
		configure_room_context(_pending_room_nav_grid, {
			"home_pos": _pending_room_home - origin,
			"pack_id": _pending_room_pack,
			"role_tag": _pending_room_role,
		})
	if _pending_split_impulse != Vector2.ZERO:
		_knockback_velocity = _pending_split_impulse
		_pending_split_impulse = Vector2.ZERO
	if _pending_jump_pop and is_instance_valid(elevation):
		_pending_jump_pop = false
		elevation.jump(105.0)
	if is_instance_valid(_pending_alert_target) and not _pending_alert_target.is_dead():
		alert_target(_pending_alert_target, false)
		_pending_alert_target = null


func _on_controller_encounter_cleared(_final_slime: Node) -> void:
	encounter_cleared.emit()


## SlimeBoss manages explicit generation scaling (1.00 / 0.68 / 0.46 / 0.26) directly.
func _normalize_enemy_visual_size() -> void:
	pass


func _init_default_armor_and_bar_profile() -> void:
	if split_generation == 0:
		is_calamity = false
		if boss_title.is_empty():
			boss_title = "Crystallis"
		if boss_epithet.is_empty():
			boss_epithet = "The Prism-Core Sovereign"
		if phase_thresholds.is_empty():
			phase_thresholds = PackedFloat32Array([0.60, 0.38, 0.19])


func _configure_generation_defaults() -> void:
	var gen: int = clampi(split_generation, 0, 3)
	var cfg: Dictionary = GEN_CONFIG.get(gen, GEN_CONFIG[0]) as Dictionary
	var s: float = float(cfg["scale"])

	enemy_id = &"slime_boss" if gen == 0 else StringName("slime_boss_gen%d" % gen)
	ai_archetype = &"slime"
	max_hp = int(cfg["max_hp"])
	max_armor = int(cfg["max_armor"])
	armor_damage_reduction = 0.40 if gen == 0 else 0.0
	armor_regen_delay = 0.0
	armor_regen_rate = 0.0
	move_speed = float(cfg["move_speed"])
	contact_damage = int(cfg["contact_damage"])
	attack_range = float(cfg["attack_range"])
	attack_hit_radius = float(cfg["attack_hit_radius"])
	body_height = float(cfg["body_height_val"])
	hp_bar_offset = cfg["hp_bar_offset"] as Vector2
	stagger_on_hit = (gen > 0)
	knockback_strength = 45.0 if gen == 0 else (110.0 + float(gen) * 28.0)
	separation_radius = 36.0 if gen == 0 else (28.0 if gen == 1 else (24.0 if gen == 2 else 22.0))
	separation_strength = 60.0 if gen == 0 else (80.0 if gen == 1 else (90.0 if gen == 2 else 95.0))

	if gen == 0:
		elemental_profile = ProfileArmored
	else:
		elemental_profile = ProfileSplitPhysical

	var anim_vis := get_node_or_null("EnemyVisual") as Node2D
	if anim_vis != null:
		anim_vis.scale = Vector2(s, s)
		anim_vis.position = Vector2(0.0, -52.0 * s)
	if is_instance_valid(armor_overlay):
		armor_overlay.scale = Vector2(s, s)
		armor_overlay.position = Vector2(0.0, -52.0 * s)

	var body_col := get_node_or_null("BodyCollision") as CollisionShape2D
	if body_col != null and body_col.shape is CapsuleShape2D:
		var cap := (body_col.shape as CapsuleShape2D).duplicate() as CapsuleShape2D
		cap.radius = float(cfg["body_radius"])
		cap.height = float(cfg["body_height_col"])
		body_col.shape = cap
		body_col.position = Vector2(0.0, -float(cfg["body_radius"]) * 0.5)

	var hurt_col := get_node_or_null("Hurtbox/HurtboxShape") as CollisionShape2D
	if hurt_col != null and hurt_col.shape is RectangleShape2D:
		var rect := (hurt_col.shape as RectangleShape2D).duplicate() as RectangleShape2D
		var sz: Vector2 = cfg["hurt_size"] as Vector2
		rect.size = sz
		hurt_col.shape = rect
		hurt_col.position = Vector2(0.0, -sz.y * 0.5)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead:
		return

	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer = maxf(0.0, _spawn_grace_timer - delta)
	if _wave_ring_cooldown > 0.0:
		_wave_ring_cooldown = maxf(0.0, _wave_ring_cooldown - delta)
	if _charge_bounce_cooldown > 0.0:
		_charge_bounce_cooldown = maxf(0.0, _charge_bounce_cooldown - delta)
	if _armor_rattle_timer > 0.0:
		_armor_rattle_timer = maxf(0.0, _armor_rattle_timer - delta)

	if split_generation == 0 and _is_core_exposed:
		_exposed_timer -= delta
		if _exposed_timer <= 0.0:
			_reform_crystal_shell()

	if split_generation == 0 and not _is_core_exposed and _combat_engaged:
		_mana_orb_timer -= delta
		if _mana_orb_timer <= 0.0:
			_mana_orb_timer = MANA_ORB_COOLDOWN
			var player := _find_player_node()
			if is_instance_valid(player) and player.mp < 12:
				_spawn_mana_orb(global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(44.0, 72.0))

	_sync_visual_overlays(delta)


# ==============================================================================
# PHASE 3 — SIGNATURE BOSS ATTACKS & SPLIT GENERATION AI
# ==============================================================================

func _try_start_special_attack(dist: float, to_target: Vector2, has_los: bool, _effective_attack_range: float) -> bool:
	var dir: Vector2 = to_target.normalized() if to_target != Vector2.ZERO else Vector2.RIGHT

	# Gen 3 (8x Normal Slimes): pure physical swarm tackles only (no projectile/puddle spam)
	if split_generation >= 3:
		return false

	# Gen 2 (4x Medium Slimes): agile physical dash charge
	if split_generation == 2:
		if _special_cooldown <= 0.0 and dist >= 42.0 and dist <= 96.0 and has_los:
			_pending_ranged = false
			_special_action = &"slime_mini_charge"
			_enter_windup(dir, 0.55)
			return true
		return false

	# Gen 1 (2x Large Slimes): downsized Leap Slam or occasional single Globule Spit
	if split_generation == 1:
		if _special_cooldown > 0.0:
			return false
		var roll: int = _boss_pattern_index % 2
		_boss_pattern_index += 1
		if roll == 0 and dist <= 125.0:
			_pending_ranged = false
			_special_action = &"slime_mini_leap"
			_leap_radius = 44.0
			_prepare_leap_target(0.68, 165.0)
			_enter_windup(dir, 0.68)
			return true
		if dist >= 55.0 and dist <= 135.0 and has_los:
			_pending_ranged = false
			_special_action = &"slime_single_spit"
			_enter_windup(dir, 0.60)
			return true
		return false

	# Gen 0 (Giant Boss): Wave Ring close-range punisher + 3-pattern rotation
	if dist <= 56.0 and _wave_ring_cooldown <= 0.0:
		_pending_ranged = false
		_special_action = &"slime_wave_ring"
		_enter_windup(dir, 0.68)
		return true

	if _special_cooldown > 0.0:
		return false

	var chosen: int = _boss_pattern_index % 3
	_boss_pattern_index += 1

	if chosen == 0 and dist <= 185.0:
		_pending_ranged = false
		_special_action = &"slime_leap_slam"
		_leap_radius = 72.0
		_prepare_leap_target(0.85, 230.0)
		_enter_windup(dir, 0.85)
		return true

	if chosen == 1 and dist >= 48.0 and dist <= 185.0 and has_los:
		_pending_ranged = false
		_special_action = &"slime_wall_charge"
		_enter_windup(dir, 0.80)
		return true

	if dist <= 190.0:
		_pending_ranged = false
		_special_action = &"slime_glob_volley"
		_enter_windup(dir, 0.72)
		return true

	return false


func _setup_windup_telegraph(dur: float) -> void:
	if not is_instance_valid(_telegraph):
		return
	var elem: ElementType.Element = elemental_profile.innate_attack_element if elemental_profile != null else ElementType.Element.ARCANE
	match _special_action:
		&"slime_leap_slam", &"slime_mini_leap":
			# Ground target zone spawned directly at landing spot via _prepare_leap_target()
			_telegraph.hide_telegraph()
		&"slime_wall_charge":
			_telegraph.show_charge_lane(_attack_dir, 165.0, 24.0, dur, ElementType.Element.ARCANE)
		&"slime_mini_charge":
			_telegraph.show_charge_lane(_attack_dir, 88.0, 13.0, dur, ElementType.Element.PHYSICAL)
		&"slime_glob_volley":
			_telegraph.show_cone(_attack_dir, 130.0, 0.62, dur, ElementType.Element.POISON)
		&"slime_single_spit":
			_telegraph.show_cone(_attack_dir, 120.0, 0.16, dur, ElementType.Element.POISON)
		&"slime_wave_ring":
			_telegraph.show_aoe(68.0, dur, ElementType.Element.ARCANE)
		_:
			_telegraph.show_line(_attack_dir, attack_range + 12.0, dur, elem, false)


func _step_windup(delta: float, aspd_mult: float) -> void:
	if (_special_action == &"slime_leap_slam" or _special_action == &"slime_mini_leap") and _has_living_target():
		# Track target lightly during the first 0.42s of windup, then lock landing spot
		var lock_threshold: float = maxf(0.25, _windup_total_dur - 0.42)
		if _state_timer > lock_threshold:
			var desired: Vector2 = _clamp_walkable_pos(_target.global_position)
			_leap_target_pos = _leap_target_pos.lerp(desired, minf(1.0, delta * 7.5))
			if is_instance_valid(_leap_target_telegraph):
				_leap_target_telegraph.global_position = _leap_target_pos
			var to_leap: Vector2 = _leap_target_pos - global_position
			if to_leap.length_squared() > 4.0:
				_attack_dir = to_leap.normalized()

	if _special_action == &"slime_wall_charge" or _special_action == &"slime_mini_charge":
		var progress: float = 1.0 - clampf(_state_timer / maxf(0.05, _windup_total_dur), 0.0, 1.0)
		_slingshot_pull_offset = -_attack_dir * (6.5 * progress)
	else:
		_slingshot_pull_offset = Vector2.ZERO

	super._step_windup(delta, aspd_mult)


func _enter_attack() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	_slingshot_pull_offset = Vector2.ZERO
	_state = AttackState.ATTACK
	_has_hit_player = false
	_ranged_fired = false
	_charge_hit_player = false
	_charge_puddle_timer = 0.12
	_charge_puddles_dropped = 0
	_leap_launched = false

	match _special_action:
		&"slime_leap_slam", &"slime_mini_leap":
			var jump_vel: float = 230.0 if _special_action == &"slime_leap_slam" else 165.0
			var grav: float = elevation.gravity if is_instance_valid(elevation) else 520.0
			var flight_time: float = maxf(0.32, (2.0 * jump_vel) / maxf(100.0, grav))
			_state_timer = flight_time + 0.12
			_leap_horiz_vel = (_leap_target_pos - global_position) / flight_time
			_leap_launched = true
			if is_instance_valid(elevation):
				elevation.show_shadow = true
				elevation.jump(jump_vel)
			_play_sfx(&"slime_bounce_dash")
		&"slime_wall_charge":
			_charge_dir = _attack_dir if _attack_dir != Vector2.ZERO else Vector2.RIGHT
			_charge_bounces_left = 1
			_charge_bounce_cooldown = 0.0
			_state_timer = 0.95
			_play_sfx(&"slime_bounce_dash")
		&"slime_mini_charge":
			_charge_dir = _attack_dir if _attack_dir != Vector2.ZERO else Vector2.RIGHT
			_charge_bounces_left = 0
			_charge_bounce_cooldown = 0.0
			_state_timer = 0.42
			_play_sfx(&"slime_bounce_dash")
		&"slime_glob_volley":
			_state_timer = 0.26
			_fire_globule_volley()
		&"slime_single_spit":
			_state_timer = 0.22
			_fire_single_globule()
		&"slime_wave_ring":
			_state_timer = 0.24
			_execute_wave_ring()
		_:
			_state_timer = attack_duration

	if is_instance_valid(visual):
		visual.modulate = _base_color


func _step_attack(delta: float) -> Vector2:
	if _special_action == &"slime_leap_slam" or _special_action == &"slime_mini_leap":
		if _leap_launched and is_instance_valid(elevation) and elevation.is_grounded():
			_on_leap_slam_landed()
			return Vector2.ZERO
		_state_timer -= delta
		if _state_timer <= 0.0:
			_on_leap_slam_landed()
			return Vector2.ZERO
		return _leap_horiz_vel

	if _special_action == &"slime_wall_charge" or _special_action == &"slime_mini_charge":
		var is_boss_charge: bool = (_special_action == &"slime_wall_charge")
		var spd: float = 275.0 if is_boss_charge else 210.0

		# Check wall bounce from previous move_and_slide()
		if _charge_bounce_cooldown <= 0.0 and get_slide_collision_count() > 0:
			var hit_wall_normal := Vector2.ZERO
			for i in range(get_slide_collision_count()):
				var col := get_slide_collision(i)
				if col == null:
					continue
				var collider: Object = col.get_collider()
				if collider is Node:
					var cnode := collider as Node
					if cnode.is_in_group("enemies") or (cnode is PlayerScript):
						continue
				hit_wall_normal = col.get_normal()
				break
			if hit_wall_normal != Vector2.ZERO:
				if _charge_bounces_left > 0:
					_charge_bounces_left -= 1
					_charge_bounce_cooldown = 0.14
					_charge_dir = _charge_dir.bounce(hit_wall_normal).normalized()
					_attack_dir = _charge_dir
					_charge_hit_player = false
					_play_sfx(&"slime_bounce_dash")
					_shake_boss_camera(1.6, 0.14)
				else:
					_finish_attack_state()
					return Vector2.ZERO

		if is_boss_charge and _charge_puddles_dropped < 3:
			_charge_puddle_timer -= delta
			if _charge_puddle_timer <= 0.0:
				_charge_puddle_timer = 0.28
				_charge_puddles_dropped += 1
				_spawn_puddle_at(global_position)

		var hit_r: float = 34.0 if is_boss_charge else 22.0
		if not _charge_hit_player and _has_living_target() and global_position.distance_to(_target.global_position) <= hit_r:
			if ElevationComponent.overlaps_band(get_z_min(), get_z_max(), _get_target_z_min(), _get_target_z_max()):
				_charge_hit_player = true
				var push_dir: Vector2 = (_target.global_position - global_position).normalized()
				if push_dir == Vector2.ZERO:
					push_dir = _charge_dir
				var dmg_val: int = maxi(10, int(roundf(float(contact_damage) * 1.35))) if is_boss_charge else contact_damage
				var elem: ElementType.Element = ElementType.Element.ARCANE if is_boss_charge else ElementType.Element.PHYSICAL
				var pkt := DamagePacket.create_elemental(elem, dmg_val, push_dir, 1.45 if is_boss_charge else 1.05, self)
				if _target.has_method("take_damage_packet"):
					_target.take_damage_packet(pkt)
				if is_boss_charge:
					_shake_boss_camera(1.8, 0.15)

		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_attack_state()
			return Vector2.ZERO
		return _charge_dir * spd

	if _special_action == &"slime_glob_volley" or _special_action == &"slime_single_spit" or _special_action == &"slime_wave_ring":
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_attack_state()
		return Vector2.ZERO

	return super._step_attack(delta)


func _finish_attack_state() -> void:
	_slingshot_pull_offset = Vector2.ZERO
	_clear_leap_telegraph()
	if is_instance_valid(elevation):
		elevation.show_shadow = false
	match _special_action:
		&"slime_leap_slam":
			_special_cooldown = 3.2
			_special_action = &""
			_enter_cooldown(1.05)
		&"slime_mini_leap":
			_special_cooldown = 5.2
			_special_action = &""
			_enter_cooldown(1.10)
		&"slime_wall_charge":
			_special_cooldown = 3.6
			_special_action = &""
			_enter_cooldown(1.10)
		&"slime_mini_charge":
			_special_cooldown = 4.8
			_special_action = &""
			_enter_cooldown(0.95)
		&"slime_glob_volley":
			_special_cooldown = 3.4
			_special_action = &""
			_enter_cooldown(1.00)
		&"slime_single_spit":
			_special_cooldown = 4.8
			_special_action = &""
			_enter_cooldown(1.05)
		&"slime_wave_ring":
			_wave_ring_cooldown = 4.5
			_special_action = &""
			_enter_cooldown(0.95)
		_:
			super._finish_attack_state()


func _prepare_leap_target(windup_dur: float, jump_vel: float) -> void:
	_clear_leap_telegraph()
	var start_target: Vector2 = _target.global_position if _has_living_target() else (global_position + _attack_dir * 48.0)
	_leap_target_pos = _clamp_walkable_pos(start_target)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var grav: float = elevation.gravity if is_instance_valid(elevation) else 520.0
	var flight_time: float = (2.0 * jump_vel) / maxf(100.0, grav)
	_leap_target_telegraph = AttackTelegraph.spawn_ground_target(
		parent_node,
		_leap_target_pos,
		_leap_radius,
		windup_dur + flight_time + 0.10,
		ElementType.Element.ARCANE
	)


func _on_leap_slam_landed() -> void:
	_leap_launched = false
	if is_instance_valid(elevation):
		elevation.reset()
		elevation.show_shadow = false
	_clear_leap_telegraph()

	var is_boss: bool = (split_generation == 0)
	var slam_dmg: int = maxi(16, int(roundf(float(contact_damage) * 1.45))) if is_boss else maxi(10, int(roundf(float(contact_damage) * 1.25)))
	_play_sfx(&"slime_leap_slam")
	_shake_boss_camera(2.8 if is_boss else 1.5, 0.24 if is_boss else 0.15)
	_trigger_slime_burst(_leap_radius, slam_dmg, ElementType.Element.ARCANE if is_boss else ElementType.Element.PHYSICAL, 1.45)
	if is_boss:
		_spawn_puddle_at(global_position)
	_finish_attack_state()


func _execute_wave_ring() -> void:
	_play_sfx(&"slime_leap_slam")
	_shake_boss_camera(2.0, 0.18)
	var wave_dmg: int = maxi(14, int(roundf(float(contact_damage) * 1.25)))
	_trigger_slime_burst(68.0, wave_dmg, ElementType.Element.ARCANE, 1.85)


func _trigger_slime_burst(radius: float, burst_dmg: int, elem: ElementType.Element, kb_mult: float) -> void:
	var col: Color = ElementType.get_color(elem)
	if elem == ElementType.Element.PHYSICAL:
		col = Color(0.55, 0.85, 1.0, 1.0)
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(22):
		var a: float = (float(i) / 22.0) * TAU
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	ring.polygon = pts
	ring.color = Color(col.r, col.g, col.b, 0.46)
	ring.global_position = global_position
	ring.scale = Vector2(0.20, 0.20)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	parent_node.add_child(ring)
	var rid: int = ring.get_instance_id()
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.26)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(rid) as Node
		if is_instance_valid(n):
			n.queue_free()
	)

	if _has_living_target() and global_position.distance_to(_target.global_position) <= radius:
		var push_dir: Vector2 = (_target.global_position - global_position).normalized()
		if push_dir == Vector2.ZERO:
			push_dir = _attack_dir
		var packet := DamagePacket.create_elemental(elem, burst_dmg, push_dir, kb_mult, self)
		if _target.has_method("take_damage_packet"):
			_target.take_damage_packet(packet)


func _fire_globule_volley() -> void:
	_play_sfx(&"slime_glob_spit")
	var base_dir: Vector2 = _attack_dir if _attack_dir != Vector2.ZERO else Vector2.RIGHT
	var dist_to_p: float = global_position.distance_to(_target.global_position) if _has_living_target() else 95.0
	var throw_dist: float = clampf(dist_to_p, 68.0, 140.0)
	var empowered: bool = (_is_core_exposed or hp <= int(float(max_hp) * 0.6))
	var angles: Array[float] = [-0.48, -0.16, 0.16, 0.48]
	if empowered:
		angles = [-0.54, -0.27, 0.0, 0.27, 0.54]
	var dmg_val: int = maxi(10, int(roundf(float(contact_damage) * 0.72)))

	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	for ang in angles:
		var dir: Vector2 = base_dir.rotated(ang)
		var land_pos: Vector2 = _clamp_walkable_pos(global_position + dir * (throw_dist + randf_range(-10.0, 12.0)))
		var glob := SlimeGlobuleScene.instantiate() as SlimeGlobuleProjectile
		if glob == null:
			continue
		parent_node.add_child(glob)
		glob.setup_lob(
			global_position + dir * 18.0,
			land_pos,
			randf_range(0.58, 0.76),
			dmg_val,
			ElementType.Element.POISON,
			parent_node,
			true,
			32.0
		)


func _fire_single_globule() -> void:
	_play_sfx(&"slime_glob_spit")
	var dir: Vector2 = _attack_dir if _attack_dir != Vector2.ZERO else Vector2.RIGHT
	var dist_to_p: float = global_position.distance_to(_target.global_position) if _has_living_target() else 90.0
	var throw_dist: float = clampf(dist_to_p, 58.0, 125.0)
	var land_pos: Vector2 = _clamp_walkable_pos(global_position + dir * throw_dist)
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	var glob := SlimeGlobuleScene.instantiate() as SlimeGlobuleProjectile
	if glob == null:
		return
	parent_node.add_child(glob)
	glob.setup_lob(
		global_position + dir * 12.0,
		land_pos,
		0.62,
		maxi(8, int(roundf(float(contact_damage) * 0.75))),
		ElementType.Element.PHYSICAL,
		parent_node,
		false,
		24.0
	)


func _spawn_puddle_at(world_pos: Vector2) -> void:
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	if not is_instance_valid(parent_node):
		return
	var puddle := SlimePuddleScene.instantiate() as Node2D
	if puddle == null:
		return
	puddle.global_position = _clamp_walkable_pos(world_pos)
	parent_node.call_deferred("add_child", puddle)


func _clamp_walkable_pos(world_pos: Vector2) -> Vector2:
	if _nav_grid != null and _nav_grid.has_method("is_local_pos_walkable"):
		var origin: Vector2 = _get_room_origin()
		if bool(_nav_grid.call("is_local_pos_walkable", world_pos - origin, false)):
			return world_pos
		# Step back toward boss position until walkable
		for frac in [0.75, 0.5, 0.25]:
			var probe: Vector2 = global_position.lerp(world_pos, frac)
			if bool(_nav_grid.call("is_local_pos_walkable", probe - origin, false)):
				return probe
		return global_position
	return world_pos


func _get_target_z_min() -> float:
	if _has_living_target() and _target.has_method("get_z_min"):
		return float(_target.call("get_z_min"))
	return 0.0


func _get_target_z_max() -> float:
	if _has_living_target() and _target.has_method("get_z_max"):
		return float(_target.call("get_z_max"))
	return 18.0


func _clear_leap_telegraph() -> void:
	if is_instance_valid(_leap_target_telegraph):
		_leap_target_telegraph.queue_free()
	_leap_target_telegraph = null


func _exit_combat_to_return() -> void:
	_clear_leap_telegraph()
	_slingshot_pull_offset = Vector2.ZERO
	if is_instance_valid(elevation):
		elevation.reset()
		elevation.show_shadow = false
	super._exit_combat_to_return()


func _handle_death() -> void:
	if _is_dead:
		return
	_clear_leap_telegraph()
	_slingshot_pull_offset = Vector2.ZERO
	if is_instance_valid(elevation):
		elevation.reset()
		elevation.show_shadow = false
	if is_instance_valid(armor_overlay):
		armor_overlay.visible = false
	if is_instance_valid(_core_glow_node):
		_core_glow_node.visible = false

	if split_generation < 3:
		_perform_split_death()
		return

	var is_final_slime: bool = false
	if _encounter_controller != null:
		is_final_slime = _encounter_controller.on_slime_killed(self, false)

	if is_final_slime:
		add_to_group("bosses")
		enemy_id = &"slime_boss"
		max_loot_chests = -1
		loot_chance_multiplier = 1.0
		exp_reward = 150
		gold_reward_min = 25
		gold_reward_max = 40
	else:
		enemy_id = &""
		max_loot_chests = 0
		loot_chance_multiplier = 0.0
		exp_reward = 10
		gold_reward_min = 1
		gold_reward_max = 2

	super._handle_death()

	if is_final_slime and _encounter_controller != null:
		_encounter_controller.finalize_encounter_clear(self)


func _perform_split_death() -> void:
	_is_dead = true
	if _is_phasing:
		_end_phase_dash()
	if is_instance_valid(_telegraph):
		_telegraph.hide_telegraph()
	if is_instance_valid(status_effects):
		status_effects.clear_all()
	remove_from_group("enemies")
	remove_from_group("bosses")

	_play_sfx(&"slime_split")
	var parent_node: Node = get_parent()
	if is_instance_valid(parent_node):
		ElementalHitBurst.spawn(parent_node, global_position + Vector2(0.0, -16.0), ElementType.Element.ARCANE, split_generation == 0)

	var next_gen: int = split_generation + 1
	var split_scene: PackedScene = ResourceLoader.load(SLIME_BOSS_SCENE_PATH) as PackedScene
	if split_scene != null and is_instance_valid(parent_node):
		var hit_dir: Vector2 = _last_hit_dir.normalized() if _last_hit_dir.length_squared() > 0.01 else Vector2.RIGHT
		var perp := Vector2(-hit_dir.y, hit_dir.x)
		var offset_dist: float = 20.0 if split_generation == 0 else (15.0 if split_generation == 1 else 11.0)
		var next_cfg: Dictionary = GEN_CONFIG.get(next_gen, GEN_CONFIG[3]) as Dictionary
		var child_hp: int = int(next_cfg["max_hp"])
		var spawn_positions: Array[Vector2] = _compute_safe_split_positions(perp, offset_dist)

		for idx in range(2):
			var child := split_scene.instantiate() as SlimeBoss
			if child == null:
				continue
			child.split_generation = next_gen
			child.hp = child_hp
			child.max_hp = child_hp
			child.set_encounter_controller(_encounter_controller)
			child._spawn_grace_timer = SPLIT_GRACE_DURATION
			child._pending_room_nav_grid = _nav_grid
			child._pending_room_home = _home_pos if _home_initialized else global_position
			child._pending_room_pack = _pack_id
			child._pending_room_role = _role_tag
			child._pending_alert_target = _target if _has_living_target() else _find_player_node()
			var push_dir: Vector2 = perp if idx == 0 else -perp
			child._pending_split_impulse = push_dir * 165.0
			child._pending_jump_pop = true
			var target_world: Vector2 = spawn_positions[idx]
			if parent_node is Node2D:
				child.position = (parent_node as Node2D).to_local(target_world)
			else:
				child.position = target_world

			if _encounter_controller != null:
				_encounter_controller.register_slime(child)
			parent_node.call_deferred("add_child", child)

	if _encounter_controller != null:
		_encounter_controller.unregister_for_split(self)

	if is_instance_valid(visual):
		visual.modulate = _base_color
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

	if _animator.play_death():
		velocity = Vector2.ZERO
		return
	queue_free()


func _compute_safe_split_positions(perp: Vector2, offset_dist: float) -> Array[Vector2]:
	var results: Array[Vector2] = []
	for sign_val in [1.0, -1.0]:
		var base_dir: Vector2 = perp * sign_val
		var chosen: Vector2 = global_position
		var found: bool = false
		for ang in [0.0, 0.55, -0.55, 1.1, -1.1]:
			var candidate: Vector2 = global_position + base_dir.rotated(ang) * offset_dist
			if _is_split_pos_safe(candidate):
				chosen = candidate
				found = true
				break
		if not found:
			var half_candidate: Vector2 = global_position + base_dir * (offset_dist * 0.45)
			if _is_split_pos_safe(half_candidate):
				chosen = half_candidate
		results.append(chosen)
	return results


func _is_split_pos_safe(world_pos: Vector2) -> bool:
	if _nav_grid != null and _nav_grid.has_method("is_local_pos_walkable"):
		var origin: Vector2 = _get_room_origin()
		if not bool(_nav_grid.call("is_local_pos_walkable", world_pos - origin, false)):
			return false
	if get_world_2d() != null:
		if not EnemyArchetypeAI.has_clear_los(get_world_2d(), global_position + Vector2(0.0, -6.0), world_pos + Vector2(0.0, -6.0), false):
			return false
	return true


# ==============================================================================
# PHASE 2 — PHYSICAL IMMUNITY, MAGIC ARMOR-BREAK & ANTI-SOFT-LOCK SAFEGUARD
# ==============================================================================

func _is_physically_armored() -> bool:
	return split_generation == 0 and not _is_core_exposed and armor > 0


func take_damage_packet(packet: DamagePacket) -> DamageResult:
	if _is_dead or hp <= 0 or packet == null or _spawn_grace_timer > 0.0:
		return DamageResult.new()

	if packet.knockback_dir != Vector2.ZERO:
		_last_hit_dir = packet.knockback_dir

	var res := DamageResult.new()
	if _is_physically_armored() and not packet.is_dot:
		var has_elemental: bool = _packet_has_elemental_damage(packet)
		if not has_elemental and packet.physical_damage > 0:
			var muted := _clone_packet(packet)
			muted.knockback_dir = Vector2.ZERO
			muted.knockback_multiplier = 0.0
			muted.trigger_hit_stop = false
			muted.screen_shake_intensity = 0.0
			res = super.take_damage_packet(muted)
			_on_physical_attack_deflected(packet.source)
			return res

		if has_elemental:
			var melted := _clone_packet(packet)
			melted.armor_damage_mult = maxf(packet.armor_damage_mult, 1.55)
			res = super.take_damage_packet(melted)
			if res.total_damage > 0 and not _is_core_exposed:
				_maybe_drop_mana_orb(packet.source)
			_sync_controller_stats()
			return res

	res = super.take_damage_packet(packet)
	_sync_controller_stats()
	return res


func _sync_controller_stats() -> void:
	if _encounter_controller == null:
		return
	if not _is_dead:
		_encounter_controller.emit_collective_health()
	if split_generation == 0:
		_encounter_controller.report_boss_armor(armor, max_armor)


func _packet_has_elemental_damage(packet: DamagePacket) -> bool:
	for elem_key in packet.elemental_damage.keys():
		if int(packet.elemental_damage[elem_key]) > 0:
			return true
	return false


func _clone_packet(src: DamagePacket) -> DamagePacket:
	var copy := DamagePacket.new()
	copy.physical_damage = src.physical_damage
	copy.elemental_damage = src.elemental_damage.duplicate()
	copy.primary_element = src.primary_element
	copy.crit_chance = src.crit_chance
	copy.crit_multiplier = src.crit_multiplier
	copy.knockback_dir = src.knockback_dir
	copy.knockback_multiplier = src.knockback_multiplier
	copy.status_procs = src.status_procs.duplicate()
	copy.source = src.source
	copy.is_skill = src.is_skill
	copy.is_dot = src.is_dot
	copy.is_ranged = src.is_ranged
	copy.chain_depth = src.chain_depth
	copy.trigger_hit_stop = src.trigger_hit_stop
	copy.armor_pen = src.armor_pen
	copy.armor_damage_mult = src.armor_damage_mult
	copy.stun_duration = src.stun_duration
	copy.hit_stop_duration = src.hit_stop_duration
	copy.screen_shake_intensity = src.screen_shake_intensity
	return copy


func _play_sfx(sfx_id: StringName) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_id)


func _on_physical_attack_deflected(attacker_node: Node) -> void:
	_armor_rattle_timer = 0.16
	_play_sfx(&"slime_shell_immune")
	_spawn_immune_deflect_vfx()
	_ensure_magic_access_and_hint(attacker_node)


func _on_crystal_armor_broken() -> void:
	if split_generation != 0 or _is_core_exposed or _is_dead:
		return
	_enter_core_exposed()


func _enter_core_exposed() -> void:
	_is_core_exposed = true
	_exposed_timer = maxf(2.0, core_exposed_duration)
	elemental_profile = ProfileExposed
	_sync_armor_overlay_visibility(false)
	if _encounter_controller != null:
		_encounter_controller.report_boss_armor(0, max_armor)
		_encounter_controller.report_boss_armor_broken()

	_play_sfx(&"slime_shell_break")
	_spawn_crystal_shatter_vfx()
	_shake_boss_camera(2.4, 0.22)
	if not _leap_launched:
		_clear_leap_telegraph()
		_enter_cooldown(0.85)

	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	FloatingDamageNumber.spawn_player_callout(
		parent_node,
		global_position + Vector2(0.0, -34.0),
		"CORE EXPOSED!",
		Color(1.0, 0.58, 1.0, 1.0)
	)

	for i in range(2):
		var ang: float = randf() * TAU
		_spawn_mana_orb(global_position + Vector2.RIGHT.rotated(ang) * randf_range(36.0, 58.0))


func _reform_crystal_shell() -> void:
	if _is_dead or split_generation != 0:
		return
	_is_core_exposed = false
	_exposed_timer = 0.0
	elemental_profile = ProfileArmored
	armor = max_armor
	armor_changed.emit(armor, max_armor)
	_sync_armor_overlay_visibility(true)
	_play_sfx(&"slime_shell_immune")
	if _encounter_controller != null:
		_encounter_controller.report_boss_armor(armor, max_armor)

	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	FloatingDamageNumber.spawn_player_callout(
		parent_node,
		global_position + Vector2(0.0, -32.0),
		"SHELL REFORMED",
		Color(0.55, 0.88, 1.0, 1.0)
	)


func _sync_armor_overlay_visibility(animate_in: bool) -> void:
	if not is_instance_valid(armor_overlay):
		return
	var show_armor: bool = (split_generation == 0 and not _is_core_exposed and armor > 0)
	armor_overlay.visible = show_armor
	if show_armor and animate_in:
		var s: float = float((GEN_CONFIG[0] as Dictionary)["scale"])
		armor_overlay.scale = Vector2(s * 1.18, s * 0.78)
		armor_overlay.modulate.a = 0.25
		var oid: int = armor_overlay.get_instance_id()
		var tw := create_tween()
		tw.tween_property(armor_overlay, "scale", Vector2(s, s), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(armor_overlay, "modulate:a", 1.0, 0.20)
		tw.tween_callback(func() -> void:
			var ov := instance_from_id(oid) as CanvasItem
			if is_instance_valid(ov):
				ov.modulate = Color.WHITE
		)


func _sync_visual_overlays(delta: float) -> void:
	var anim_vis := visual as AnimatedSprite2D
	if is_instance_valid(anim_vis) and _slingshot_pull_offset != Vector2.ZERO:
		anim_vis.position = Vector2(_slingshot_pull_offset.x, _base_visual_pos.y - get_elevation_z() + _slingshot_pull_offset.y)
	elif is_instance_valid(anim_vis):
		anim_vis.position.x = lerpf(anim_vis.position.x, 0.0, minf(1.0, delta * 18.0))

	if is_instance_valid(armor_overlay) and is_instance_valid(anim_vis):
		if armor_overlay.visible:
			if armor_overlay.sprite_frames != null and armor_overlay.sprite_frames.has_animation(anim_vis.animation):
				if armor_overlay.animation != anim_vis.animation:
					armor_overlay.animation = anim_vis.animation
				armor_overlay.frame = anim_vis.frame
				armor_overlay.flip_h = anim_vis.flip_h
				armor_overlay.rotation = anim_vis.rotation
				var rattle := Vector2.ZERO
				if _armor_rattle_timer > 0.0:
					rattle = Vector2(randf_range(-2.0, 2.0), randf_range(-1.5, 1.5))
				armor_overlay.position = anim_vis.position + rattle

	if is_instance_valid(_core_glow_node):
		_core_glow_node.visible = (split_generation == 0 and _is_core_exposed)
		if _core_glow_node.visible:
			_core_glow_node.position = Vector2(0.0, -24.0 - get_elevation_z())
			_core_glow_node.set_meta(&"pulse_t", float(_core_glow_node.get_meta(&"pulse_t", 0.0)) + delta * 6.5)
			_core_glow_node.queue_redraw()


func _setup_core_glow_node() -> void:
	_core_glow_node = Node2D.new()
	_core_glow_node.name = "CoreExposedGlow"
	_core_glow_node.z_index = 2
	_core_glow_node.visible = false
	_core_glow_node.set_meta(&"pulse_t", 0.0)
	var gid: int = _core_glow_node.get_instance_id()
	_core_glow_node.draw.connect(func() -> void:
		var node := instance_from_id(gid) as Node2D
		if not is_instance_valid(node):
			return
		var t: float = float(node.get_meta(&"pulse_t", 0.0))
		var pulse: float = 0.5 + 0.5 * sin(t)
		node.draw_circle(Vector2.ZERO, 22.0 + pulse * 6.0, Color(0.92, 0.36, 1.0, 0.14 + pulse * 0.10))
		node.draw_circle(Vector2.ZERO, 12.0 + pulse * 3.0, Color(1.0, 0.72, 1.0, 0.20 + pulse * 0.12))
	)
	add_child(_core_glow_node)


func _ensure_magic_access_and_hint(attacker_node: Node) -> void:
	if _shown_immune_hint:
		return
	_shown_immune_hint = true

	var player: PlayerScript = attacker_node as PlayerScript if (attacker_node is PlayerScript) else _find_player_node()
	if not is_instance_valid(player):
		return

	var pm := get_node_or_null("/root/PromptManager")
	var has_magic := _player_has_magic_offense(player)

	if not has_magic:
		if is_instance_valid(player.skills):
			player.skills.unlock_free_skill(&"force_wave", 1, true)
		player.restore_mp(player.get_max_mp())
		var slot_idx: int = player.skills.get_slot_for_skill(&"force_wave") if is_instance_valid(player.skills) else 0
		var slot_action := StringName("skill_%d" % (maxi(0, slot_idx) + 1))
		if is_instance_valid(pm):
			if pm.has_method("show_unlock_banner"):
				pm.show_unlock_banner(
					&"slime_boss_force_wave_safeguard",
					"Arcane Resonance: Force Wave Unlocked!",
					"Physical attacks bounce off! Cast Force Wave to shatter the Crystal Shell.",
					null,
					slot_action,
					5.2
				)
			if pm.has_method("show_control_hint"):
				pm.show_control_hint(&"slime_boss_magic_hint", [
					{"action": slot_action, "text": "Cast Magic to shatter Crystal Shell"},
				], {"dismiss_on_action": slot_action})
		return

	var magic_action: StringName = _find_slotted_magic_action(player)
	if is_instance_valid(pm):
		if magic_action != &"" and pm.has_method("show_control_hint"):
			pm.show_control_hint(&"slime_boss_magic_hint", [
				{"action": magic_action, "text": "Physical Immune! Use Magic to break Armor"},
			], {"dismiss_on_action": magic_action})
		elif pm.has_method("show_unlock_banner"):
			pm.show_unlock_banner(
				&"slime_boss_magic_hint_banner",
				"Crystal Shell Immune to Physical!",
				"Use Magic Skills or Elemental Weapons to shatter its Armor bar.",
				null,
				&"",
				4.2
			)


func _player_has_magic_offense(player: PlayerScript) -> bool:
	if is_instance_valid(player.skills):
		for sid_var in player.skills.unlocked_ranks.keys():
			var sid := StringName(sid_var)
			var sk: SkillDataScript = SkillDatabaseScript.get_skill(sid)
			if sk != null and sk.kind != SkillDataScript.SkillKind.PASSIVE and sk.element != ElementType.Element.PHYSICAL:
				return true
		for sid_set in player.skills.active_set_skills:
			var sk_set: SkillDataScript = SkillDatabaseScript.get_skill(sid_set)
			if sk_set != null and sk_set.element != ElementType.Element.PHYSICAL:
				return true

	if is_instance_valid(player.equipment):
		var wpn := player.equipment.get_equipped_weapon()
		if wpn != null and wpn.attack_element != ElementType.Element.PHYSICAL and wpn.elemental_bonus_damage > 0:
			return true

	if is_instance_valid(player.stats):
		for elem in ElementType.ELEMENTAL_ONLY:
			if player.stats.get_elemental_damage(elem) > 0:
				return true

	return false


func _find_slotted_magic_action(player: PlayerScript) -> StringName:
	if not is_instance_valid(player.skills):
		return &""
	for i in range(player.skills.assigned_slots.size()):
		var sid: StringName = player.skills.assigned_slots[i]
		if sid == &"":
			continue
		var sk: SkillDataScript = SkillDatabaseScript.get_skill(sid)
		if sk != null and sk.element != ElementType.Element.PHYSICAL:
			return StringName("skill_%d" % (i + 1))
	return &""


func _find_player_node() -> PlayerScript:
	if get_tree() == null:
		return null
	return get_tree().get_first_node_in_group("player") as PlayerScript


func _spawn_immune_deflect_vfx() -> void:
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	if not is_instance_valid(parent_node):
		return
	ElementalHitBurst.spawn(parent_node, global_position + Vector2(randf_range(-10.0, 10.0), -22.0), ElementType.Element.ICE, false)


func _spawn_crystal_shatter_vfx() -> void:
	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	if not is_instance_valid(parent_node):
		return
	ElementalHitBurst.spawn(parent_node, global_position + Vector2(0.0, -24.0), ElementType.Element.ARCANE, true)

	var tex := _get_crystal_shard_texture()
	if tex == null:
		return

	for i in range(8):
		var shard := Sprite2D.new()
		shard.texture = tex
		shard.hframes = 3
		shard.frame = i % 3
		shard.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shard.global_position = global_position + Vector2(randf_range(-14.0, 14.0), -26.0 + randf_range(-10.0, 8.0))
		shard.z_index = 14
		parent_node.add_child(shard)

		var ang: float = (float(i) / 8.0) * TAU + randf_range(-0.22, 0.22)
		var target_pos: Vector2 = shard.global_position + Vector2.RIGHT.rotated(ang) * randf_range(34.0, 58.0) + Vector2(0.0, 10.0)
		var sid: int = shard.get_instance_id()
		var tw := shard.create_tween()
		tw.tween_property(shard, "global_position", target_pos, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(shard, "rotation", randf_range(-4.0, 4.0), 0.42)
		tw.parallel().tween_property(shard, "modulate:a", 0.0, 0.26).set_delay(0.16)
		tw.tween_callback(func() -> void:
			var n := instance_from_id(sid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)


func _get_crystal_shard_texture() -> Texture2D:
	if _crystal_shard_tex != null:
		return _crystal_shard_tex
	if ResourceLoader.exists(CrystalShardTexPath):
		_crystal_shard_tex = load(CrystalShardTexPath) as Texture2D
	else:
		var gpath := ProjectSettings.globalize_path(CrystalShardTexPath)
		if FileAccess.file_exists(gpath):
			var img := Image.load_from_file(gpath)
			if img != null and not img.is_empty():
				_crystal_shard_tex = ImageTexture.create_from_image(img)
	return _crystal_shard_tex


func _maybe_drop_mana_orb(attacker_node: Node) -> void:
	var player: PlayerScript = attacker_node as PlayerScript if (attacker_node is PlayerScript) else _find_player_node()
	if not is_instance_valid(player):
		return
	if player.mp <= 12 and randf() < 0.45:
		_spawn_mana_orb(global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(34.0, 54.0))


func _spawn_mana_orb(world_pos: Vector2) -> void:
	var alive_orbs: Array[WeakRef] = []
	for wr in _active_mana_orbs:
		if wr != null and is_instance_valid(wr.get_ref()):
			alive_orbs.append(wr)
	_active_mana_orbs = alive_orbs
	if _active_mana_orbs.size() >= MAX_ACTIVE_MANA_ORBS:
		return

	var parent_node: Node = get_parent() if is_instance_valid(get_parent()) else self
	if not is_instance_valid(parent_node):
		return

	var orb := Area2D.new()
	orb.name = "SlimeManaOrb"
	orb.global_position = global_position + Vector2(0.0, -14.0)
	orb.z_index = 6
	orb.collision_layer = 0
	orb.collision_mask = 1

	var col := CollisionShape2D.new()
	var cs := CircleShape2D.new()
	cs.radius = 12.0
	col.shape = cs
	orb.add_child(col)

	var orb_id: int = orb.get_instance_id()
	orb.set_meta(&"bob_t", randf() * TAU)
	orb.draw.connect(func() -> void:
		var node := instance_from_id(orb_id) as Node2D
		if not is_instance_valid(node):
			return
		var bob_y: float = sin(float(node.get_meta(&"bob_t", 0.0))) * 2.5
		node.draw_circle(Vector2(0.0, bob_y), 7.0, Color(0.28, 0.78, 1.0, 0.28))
		node.draw_circle(Vector2(0.0, bob_y), 4.2, Color(0.35, 0.88, 1.0, 0.95))
		node.draw_circle(Vector2(-1.0, bob_y - 1.0), 1.8, Color(0.90, 0.98, 1.0, 1.0))
	)
	orb.body_entered.connect(func(body: Node2D) -> void:
		if not (body is PlayerScript):
			return
		var p := body as PlayerScript
		if p.is_dead():
			return
		p.restore_mp(12)
		var am := p.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("play_sfx"):
			am.call("play_sfx", &"gold_pickup")
		var host := p.get_parent() if is_instance_valid(p.get_parent()) else p
		FloatingDamageNumber.spawn_player_callout(host, p.global_position, "+12 MP", Color(0.45, 0.90, 1.0, 1.0))
		var node := instance_from_id(orb_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)

	orb.ready.connect(func() -> void:
		var node := instance_from_id(orb_id) as Node2D
		if not is_instance_valid(node):
			return
		var hop_tw := node.create_tween()
		hop_tw.tween_property(node, "global_position", world_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var life_tw := node.create_tween()
		life_tw.set_loops(140)
		life_tw.tween_callback(func() -> void:
			var n := instance_from_id(orb_id) as Node2D
			if is_instance_valid(n):
				n.set_meta(&"bob_t", float(n.get_meta(&"bob_t", 0.0)) + 0.25)
				n.queue_redraw()
		)
		life_tw.tween_interval(0.10)
	)

	parent_node.call_deferred("add_child", orb)
	_active_mana_orbs.append(weakref(orb))

	if get_tree() != null:
		var expire_timer := get_tree().create_timer(14.0)
		expire_timer.timeout.connect(func() -> void:
			var node := instance_from_id(orb_id) as Node
			if is_instance_valid(node):
				node.queue_free()
		)
