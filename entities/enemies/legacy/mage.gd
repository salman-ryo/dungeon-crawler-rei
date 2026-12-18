extends "res://entities/enemies/enemy.gd"


func _ready() -> void:
	attack_mode = AttackMode.RANGED
	projectile_style = EnemyProjectile.Style.ENERGY_ORB
	if elemental_profile == null:
		elemental_profile = load("res://data/combat/profiles/arcane_affinity.tres")
	super._ready()
	move_speed = 65.0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
