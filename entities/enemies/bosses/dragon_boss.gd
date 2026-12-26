extends "res://entities/enemies/enemy.gd"

const DragonProjectileScene = preload("res://entities/enemies/bosses/dragon_projectile.tscn")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var body_visual: Node2D = $EnemyVisual
@onready var east_visual: Node2D = $EnemyVisual/EastVisual
@onready var south_visual: Node2D = $EnemyVisual/SouthVisual

var _fired_this_attack: bool = false
var _facing_dir: String = "east"


func _ready() -> void:
	projectile_speed = 245.0
	projectile_damage = 12
	if elemental_profile == null:
		elemental_profile = load("res://data/combat/profiles/dragon_boss_profile.tres")
	add_to_group("bosses")
	super._ready()
	attack_range = 110.0
	attack_lunge_speed = 0.0
	attack_hit_radius = 0.0
	_apply_facing("east")
	if animation_player and animation_player.has_animation("idle_east"):
		animation_player.play("idle_east")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead or animation_player == null:
		return

	_update_facing_from_vector(velocity)

	if _state == AttackState.ATTACK and not _fired_this_attack:
		_fired_this_attack = true
		_fire_projectile()
	elif _state != AttackState.ATTACK:
		_fired_this_attack = false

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


func _fire_projectile() -> void:
	var dir := _attack_dir
	if is_instance_valid(_target):
		dir = EnemyArchetypeAI.compute_aim_direction(global_position, _target, projectile_speed, 0.45)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT

	_update_facing_from_vector(dir * 10.0)

	var proj := DragonProjectileScene.instantiate()
	var spawn_offset := Vector2(0.0, 4.0) if _facing_dir == "south" else Vector2(14.0 * body_visual.scale.x, -6.0)
	proj.global_position = global_position + spawn_offset
	proj.direction = dir
	proj.speed = projectile_speed
	proj.damage = projectile_damage

	var parent := get_parent()
	if parent != null:
		parent.add_child(proj)
	else:
		get_tree().current_scene.add_child(proj)
