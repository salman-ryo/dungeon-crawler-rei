@tool
extends Resource
class_name AttackStepData
## Defines a single strike in a weapon's attack combo pattern.

enum MotionType {
	SLASH_CW,
	SLASH_CCW,
	THRUST,
	JUMP_SLAM,
	OVERHEAD_SLAM,
	CROSS_SLASH,
	SUPER_THRUST,
	SPIN_CLEAVE,
}

@export var motion_type: MotionType = MotionType.SLASH_CW
## Legacy single-phase duration kept for compatibility; FSM prefers startup/active/recovery.
@export var duration: float = 0.12
@export var recovery_delay: float = 0.05
@export var combo_window: float = 0.55
@export var swing_arc: float = 2.6
@export var thrust_distance: float = 14.0
@export var lunge_speed: float = 0.0
@export var lunge_duration: float = 0.0
@export var damage_multiplier: float = 1.0
@export var knockback_multiplier: float = 1.0
@export var jump_height: float = 24.0
@export var slam_radius: float = 52.0

@export_group("FSM Phases & Hitbox")
@export var startup_duration: float = 0.11
@export var active_duration: float = 0.12
@export var recovery_duration: float = 0.16
@export var hit_arc_deg: float = 110.0
@export var hit_radius: float = 52.0
@export var armor_damage_mult: float = 1.0
@export var hit_stop_duration: float = 0.04
@export var screen_shake_intensity: float = 0.0
@export var multi_hit_count: int = 1
@export var multi_hit_interval: float = 0.055
@export var stun_duration: float = 0.0
@export var forward_step_distance: float = 0.0

@export_group("Vertical Reach (2.5D Z)")
## Lower bound of the attack hitbox in pixels (relative to caster_z if relative_to_caster_z is true).
@export var hit_z_min: float = 0.0
## Upper bound of the attack hitbox in pixels (basic ground swings miss high-flying enemies).
@export var hit_z_max: float = 22.0
## When true, [hit_z_min, hit_z_max] shifts upward with the attacker's jump height.
@export var relative_to_caster_z: bool = true


static func create_step(
	p_motion: MotionType,
	p_duration: float,
	p_recovery: float,
	p_swing_arc: float = 2.6,
	p_thrust_dist: float = 14.0,
	p_lunge_speed: float = 0.0,
	p_lunge_duration: float = 0.0,
	p_dmg_mult: float = 1.0,
	p_kb_mult: float = 1.0,
	p_combo_window: float = 0.55,
	p_jump_height: float = 24.0,
	p_slam_radius: float = 52.0
) -> AttackStepData:
	var step := new()
	step.motion_type = p_motion
	step.duration = p_duration
	step.recovery_delay = p_recovery
	step.startup_duration = p_duration * 0.35
	step.active_duration = p_duration * 0.65
	step.recovery_duration = p_recovery
	step.swing_arc = p_swing_arc
	step.hit_arc_deg = rad_to_deg(p_swing_arc) if p_swing_arc > 0.0 else 75.0
	step.hit_radius = p_slam_radius
	step.thrust_distance = p_thrust_dist
	step.lunge_speed = p_lunge_speed
	step.lunge_duration = p_lunge_duration
	step.damage_multiplier = p_dmg_mult
	step.knockback_multiplier = p_kb_mult
	step.combo_window = p_combo_window
	step.jump_height = p_jump_height
	step.slam_radius = p_slam_radius
	return step


static func create_arcuz_step(
	p_motion: MotionType,
	p_startup: float,
	p_active: float,
	p_recovery: float,
	p_hit_arc_deg: float,
	p_hit_radius: float,
	p_dmg_mult: float,
	p_armor_mult: float,
	p_kb_mult: float,
	p_hit_stop: float,
	p_shake: float = 0.0,
	p_multi_hit: int = 1,
	p_multi_interval: float = 0.055,
	p_stun: float = 0.0,
	p_forward_step: float = 0.0,
	p_thrust_dist: float = 14.0
) -> AttackStepData:
	var step := new()
	step.motion_type = p_motion
	step.startup_duration = p_startup
	step.active_duration = p_active
	step.recovery_duration = p_recovery
	step.duration = p_startup + p_active
	step.recovery_delay = p_recovery
	step.hit_arc_deg = p_hit_arc_deg
	step.hit_radius = p_hit_radius
	step.swing_arc = deg_to_rad(clampf(p_hit_arc_deg, 45.0, 220.0))
	step.damage_multiplier = p_dmg_mult
	step.armor_damage_mult = p_armor_mult
	step.knockback_multiplier = p_kb_mult
	step.hit_stop_duration = p_hit_stop
	step.screen_shake_intensity = p_shake
	step.multi_hit_count = maxi(1, p_multi_hit)
	step.multi_hit_interval = p_multi_interval
	step.stun_duration = p_stun
	step.forward_step_distance = p_forward_step
	step.thrust_distance = p_thrust_dist
	step.slam_radius = p_hit_radius
	if p_forward_step > 0.0 and p_active > 0.0:
		step.lunge_speed = p_forward_step / p_active
		step.lunge_duration = p_active
	return step
