@tool
extends Resource
class_name AttackStepData
## Defines a single strike in a weapon's attack combo pattern.

enum MotionType {
	SLASH_CW,
	SLASH_CCW,
	THRUST,
	JUMP_SLAM,
}

@export var motion_type: MotionType = MotionType.SLASH_CW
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
	step.swing_arc = p_swing_arc
	step.thrust_distance = p_thrust_dist
	step.lunge_speed = p_lunge_speed
	step.lunge_duration = p_lunge_duration
	step.damage_multiplier = p_dmg_mult
	step.knockback_multiplier = p_kb_mult
	step.combo_window = p_combo_window
	step.jump_height = p_jump_height
	step.slam_radius = p_slam_radius
	return step
