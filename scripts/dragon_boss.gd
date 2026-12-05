extends Enemy

const DragonProjectileScene = preload("res://scenes/dragon_projectile.tscn")

@export var projectile_speed: float = 160.0
@export var projectile_damage: int = 1

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var body_visual: Node2D = $EnemyVisual

var _fired_this_attack: bool = false


func _ready() -> void:
	super._ready()
	attack_range = 110.0
	attack_lunge_speed = 0.0
	attack_hit_radius = 0.0
	if animation_player and animation_player.has_animation("idle"):
		animation_player.play("idle")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead or animation_player == null:
		return

	if absf(velocity.x) > 1.0 and body_visual != null:
		body_visual.scale.x = -1.0 if velocity.x < 0.0 else 1.0

	if _state == AttackState.ATTACK and not _fired_this_attack:
		_fired_this_attack = true
		_fire_projectile()
	elif _state != AttackState.ATTACK:
		_fired_this_attack = false

	var target_anim := "idle"
	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		target_anim = "attack"
	elif velocity.length() > 5.0:
		target_anim = "move"

	if animation_player.has_animation(target_anim) and animation_player.current_animation != target_anim:
		animation_player.play(target_anim)


func _fire_projectile() -> void:
	var dir := _attack_dir
	if is_instance_valid(_target):
		dir = (_target.global_position - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT

	if body_visual != null and absf(dir.x) > 0.05:
		body_visual.scale.x = -1.0 if dir.x < 0.0 else 1.0

	var proj := DragonProjectileScene.instantiate()
	var facing := body_visual.scale.x if body_visual != null else 1.0
	proj.global_position = global_position + Vector2(14.0 * facing, -6.0)
	proj.direction = dir
	proj.speed = projectile_speed
	proj.damage = projectile_damage

	var parent := get_parent()
	if parent != null:
		parent.add_child(proj)
	else:
		get_tree().current_scene.add_child(proj)
