extends Enemy

@onready var animation_tree: AnimationTree = $AnimationTree
@onready var body_visual: Node2D = $EnemyVisual

var _playback: AnimationNodeStateMachinePlayback = null


func _ready() -> void:
	super._ready()
	if animation_tree != null:
		animation_tree.active = true
		_playback = animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if _playback != null:
			_playback.travel("idle")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _is_dead or _playback == null:
		return

	if absf(velocity.x) > 1.0 and body_visual != null:
		body_visual.scale.x = -1.0 if velocity.x < 0.0 else 1.0

	if _state == AttackState.WINDUP or _state == AttackState.ATTACK:
		_playback.travel("attack")
	elif velocity.length() > 5.0:
		_playback.travel("move")
	else:
		_playback.travel("idle")
