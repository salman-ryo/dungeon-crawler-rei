extends Enemy

const DragonProjectileScene = preload("res://scenes/dragon_projectile.tscn")

const EAST_TEXTURES := {
	"torso": preload("res://assets/spritesheets/characters/enemies/dragon_boss/east/dragon_torso_east.png"),
	"head": preload("res://assets/spritesheets/characters/enemies/dragon_boss/east/dragon_head_east.png"),
	"wing": preload("res://assets/spritesheets/characters/enemies/dragon_boss/east/dragon_wing_east.png"),
	"legs": preload("res://assets/spritesheets/characters/enemies/dragon_boss/east/dragon_legs_east.png"),
	"tail": preload("res://assets/spritesheets/characters/enemies/dragon_boss/east/dragon_tail_east.png"),
}

const SOUTH_TEXTURES := {
	"torso": preload("res://assets/spritesheets/characters/enemies/dragon_boss/south/dragon_torso_south.png"),
	"head": preload("res://assets/spritesheets/characters/enemies/dragon_boss/south/dragon_head_south.png"),
	"wing": preload("res://assets/spritesheets/characters/enemies/dragon_boss/south/dragon_wing_south.png"),
	"legs": preload("res://assets/spritesheets/characters/enemies/dragon_boss/south/dragon_legs_south.png"),
	"tail": preload("res://assets/spritesheets/characters/enemies/dragon_boss/south/dragon_tail_south.png"),
}

@export var projectile_speed: float = 160.0
@export var projectile_damage: int = 1

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var body_visual: Node2D = $EnemyVisual
@onready var torso_sprite: Sprite2D = $EnemyVisual/Torso
@onready var head_sprite: Sprite2D = $EnemyVisual/Torso/HeadPivot/Head
@onready var wing_sprite: Sprite2D = $EnemyVisual/Torso/WingPivot/Wing
@onready var legs_sprite: Sprite2D = $EnemyVisual/Legs
@onready var tail_sprite: Sprite2D = $EnemyVisual/Torso/TailPivot/Tail
@onready var wing_pivot_2: Node2D = get_node_or_null("EnemyVisual/Torso/WingPivot2")

var _fired_this_attack: bool = false
var _facing_dir: String = "east"


func _ready() -> void:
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
	var tex := SOUTH_TEXTURES if dir_name == "south" else EAST_TEXTURES

	torso_sprite.texture = tex["torso"]
	head_sprite.texture = tex["head"]
	wing_sprite.texture = tex["wing"]
	legs_sprite.texture = tex["legs"]
	tail_sprite.texture = tex["tail"]

	if wing_pivot_2 != null:
		wing_pivot_2.visible = (dir_name == "south")

	if dir_name == "south":
		torso_sprite.position = Vector2(0, 0)
		torso_sprite.z_index = 1
		head_sprite.position = Vector2(0, -9)
		head_sprite.z_index = 2
		wing_sprite.position = Vector2(-9, -4)
		wing_sprite.z_index = 0
		legs_sprite.position = Vector2(0, 4)
		legs_sprite.z_index = 0
		tail_sprite.position = Vector2(0, 10)
		tail_sprite.z_index = -1
	else:
		torso_sprite.position = Vector2(0, 0)
		torso_sprite.z_index = 1
		head_sprite.position = Vector2(10, -7.940229)
		head_sprite.z_index = 2
		wing_sprite.position = Vector2(-3, -8.564864)
		wing_sprite.z_index = 2
		legs_sprite.position = Vector2(0, 4)
		legs_sprite.z_index = 0
		tail_sprite.position = Vector2(-12, 2)
		tail_sprite.z_index = 0


func _fire_projectile() -> void:
	var dir := _attack_dir
	if is_instance_valid(_target):
		dir = (_target.global_position - global_position).normalized()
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
