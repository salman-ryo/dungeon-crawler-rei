extends Area2D
class_name SlimeGlobuleProjectile
## Lobbed crystal-slime globule with 2.5D parabolic height arc and ground shadow.
## Deals direct elemental/gel damage on mid-air/impact hit and spawns a SlimePuddle upon landing.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const ElementalHitBurst = preload("res://combat/vfx/elemental_hit_burst.gd")
const SlimePuddleScene = preload("res://entities/enemies/bosses/slime_boss/slime_puddle.tscn")
const PlayerScript = preload("res://entities/player/player.gd")

@export var damage: int = 11
@export var element: ElementType.Element = ElementType.Element.POISON
@export var arc_peak: float = 30.0
@export var flight_duration: float = 0.70
@export var spawn_puddle_on_land: bool = true

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
@onready var shadow_node: Node2D = get_node_or_null("Shadow") as Node2D

var _start_pos: Vector2 = Vector2.ZERO
var _target_pos: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _anim_timer: float = 0.0
var _z_height: float = 0.0
var _puddle_parent: Node = null
var _finished: bool = false


func setup_lob(
	p_start: Vector2,
	p_target: Vector2,
	p_flight_duration: float,
	p_damage: int,
	p_element: ElementType.Element = ElementType.Element.POISON,
	p_puddle_parent: Node = null,
	p_spawn_puddle: bool = true,
	p_arc_peak: float = 30.0
) -> void:
	_start_pos = p_start
	_target_pos = p_target
	global_position = p_start
	flight_duration = maxf(0.25, p_flight_duration)
	damage = maxi(1, p_damage)
	element = p_element
	_puddle_parent = p_puddle_parent
	spawn_puddle_on_land = p_spawn_puddle
	arc_peak = p_arc_peak
	var diff: Vector2 = p_target - p_start
	_dir = diff.normalized() if diff.length_squared() > 1.0 else Vector2.RIGHT


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if is_instance_valid(shadow_node):
		var sid: int = shadow_node.get_instance_id()
		shadow_node.draw.connect(func() -> void:
			var n := instance_from_id(sid) as Node2D
			if not is_instance_valid(n):
				return
			n.draw_circle(Vector2.ZERO, 4.5, Color(0.04, 0.05, 0.12, 0.38))
		)
		shadow_node.queue_redraw()


func _physics_process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	_anim_timer += delta
	if is_instance_valid(sprite) and _anim_timer >= 0.09:
		_anim_timer = 0.0
		sprite.frame = (sprite.frame + 1) % maxi(1, sprite.hframes)

	var t: float = clampf(_elapsed / flight_duration, 0.0, 1.0)
	global_position = _start_pos.lerp(_target_pos, t)
	_z_height = sin(t * PI) * arc_peak + (1.0 - t) * 12.0

	if is_instance_valid(sprite):
		sprite.position.y = -_z_height

	if t >= 1.0:
		_land_and_pop()


func _on_body_entered(body: Node2D) -> void:
	if _finished:
		return
	if body is Enemy:
		return
	if body is PlayerScript:
		var p := body as PlayerScript
		if p.is_dead():
			return
		var p_z: float = float(p.call("get_elevation_z")) if p.has_method("get_elevation_z") else 0.0
		if _z_height > p_z + 20.0:
			return
		var pkt := DamagePacket.create_elemental(element, damage, _dir, 0.85, self)
		pkt.is_ranged = true
		pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.CHILL, 0.45, 0.25, 2.0))
		if p.has_method("take_damage_packet"):
			p.take_damage_packet(pkt)
		_land_and_pop()
	elif body is StaticBody2D or (body is TileMapLayer and body.name != "WaterLayer"):
		# Pull puddle back slightly away from wall collision face
		global_position -= _dir * 8.0
		_land_and_pop()


func _land_and_pop() -> void:
	if _finished:
		return
	_finished = true
	var host: Node = _puddle_parent if is_instance_valid(_puddle_parent) else get_parent()
	if is_instance_valid(host):
		ElementalHitBurst.spawn(host, global_position, element, false)
		if spawn_puddle_on_land:
			var puddle := SlimePuddleScene.instantiate() as Node2D
			if puddle != null:
				puddle.global_position = global_position
				host.call_deferred("add_child", puddle)
	queue_free()
