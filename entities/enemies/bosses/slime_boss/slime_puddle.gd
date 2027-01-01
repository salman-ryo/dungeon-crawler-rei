extends Area2D
class_name SlimePuddle
## Temporary bubbling slime hazard left on the arena floor by globules and wall-bounce charges.
## Applies movement slow (0.72x via CHILL) and light periodic DoT while the player is grounded inside.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const PlayerScript = preload("res://entities/player/player.gd")

@export var lifetime: float = 4.5
@export var tick_interval: float = 0.60
@export var tick_damage: int = 3
@export var slow_amount: float = 0.28 # 0.72x move speed

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D

var _elapsed: float = 0.0
var _anim_timer: float = 0.0
var _tick_timer: float = 0.15
var _slow_timer: float = 0.0
var _overlapping_player: PlayerScript = null
var _fading_out: bool = false


func _ready() -> void:
	z_index = -1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	scale = Vector2(0.35, 0.35)
	modulate.a = 0.85
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_anim_timer += delta
	if is_instance_valid(sprite) and _anim_timer >= 0.15:
		_anim_timer = 0.0
		sprite.frame = (sprite.frame + 1) % maxi(1, sprite.hframes)

	if not _fading_out and _elapsed >= maxf(0.5, lifetime - 0.45):
		_fading_out = true
		var pid: int = get_instance_id()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.45)
		tw.tween_callback(func() -> void:
			var n := instance_from_id(pid) as Node
			if is_instance_valid(n):
				n.queue_free()
		)

	if is_instance_valid(_overlapping_player) and not _overlapping_player.is_dead():
		var p_z: float = float(_overlapping_player.call("get_elevation_z")) if _overlapping_player.has_method("get_elevation_z") else 0.0
		if p_z <= 6.0:
			_slow_timer -= delta
			if _slow_timer <= 0.0:
				_slow_timer = 0.20
				if is_instance_valid(_overlapping_player.status_effects):
					_overlapping_player.status_effects.apply_status(StatusProcData.StatusType.CHILL, 0.40, slow_amount)

			_tick_timer -= delta
			if _tick_timer <= 0.0:
				_tick_timer = tick_interval
				var pkt := DamagePacket.create_elemental(ElementType.Element.POISON, tick_damage, Vector2.ZERO, 0.0, self)
				pkt.is_dot = true
				pkt.trigger_hit_stop = false
				if _overlapping_player.has_method("take_damage_packet"):
					_overlapping_player.take_damage_packet(pkt)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript:
		_overlapping_player = body as PlayerScript
		_slow_timer = 0.0
		_tick_timer = 0.10


func _on_body_exited(body: Node2D) -> void:
	if body == _overlapping_player:
		_overlapping_player = null
