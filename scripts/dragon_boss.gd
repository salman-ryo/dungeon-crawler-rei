extends Enemy

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var body_visual: Node2D = $EnemyVisual


func _ready() -> void:
	super._ready()
	if animation_player and animation_player.has_animation("idle"):
		animation_player.play("idle")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead or animation_player == null:
		return

	if absf(velocity.x) > 1.0 and body_visual != null:
		body_visual.scale.x = -1.0 if velocity.x < 0.0 else 1.0

	var target_anim := "idle"
	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		target_anim = "attack"
	elif velocity.length() > 5.0:
		target_anim = "move"

	if animation_player.has_animation(target_anim) and animation_player.current_animation != target_anim:
		animation_player.play(target_anim)
