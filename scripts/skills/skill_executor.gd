extends RefCounted
class_name SkillExecutor
## Executes active skills for the Player.

const SkillAoeRing = preload("res://scripts/skills/skill_aoe_ring.gd")
const SkillProjectile = preload("res://scripts/skills/skill_projectile.gd")


static func execute(player: Node2D, skill_id: StringName, rank: int, input_dir: Vector2) -> bool:
	if not is_instance_valid(player):
		return false

	var atk: int = player.stats.get_attack_damage() if is_instance_valid(player.stats) else 10
	var intl: int = player.progression.intelligence if is_instance_valid(player.progression) else 0
	var dir: Vector2 = input_dir.normalized() if input_dir != Vector2.ZERO else player.facing_dir

	match skill_id:
		&"whirlwind_slash":
			var radius: float = 42.0 + float(maxi(0, rank - 1)) * 6.0
			var mult: float = 1.5 + float(maxi(0, rank - 1)) * 0.4
			var ring := SkillAoeRing.new()
			ring.global_position = player.global_position + Vector2(0, -10)
			ring.setup(int(roundf(float(atk) * mult)), radius, 0.28, Color(1.0, 0.62, 0.28, 1.0), 1.6)
			_spawn_node(player, ring)
			AudioManager.play_sfx(&"sword_swing")
			return true

		&"arcane_bolt":
			var base_dmg: int = 14 if rank == 1 else (20 if rank == 2 else 28)
			var dmg: int = base_dmg + intl * (rank + 1)
			var proj := SkillProjectile.new()
			proj.global_position = player.global_position + Vector2(0, -12) + dir * 10.0
			proj.setup(dir, 240.0, dmg, Color(0.38, 0.68, 1.0, 1.0), false, 12.0, 0.8, 1.1)
			_spawn_node(player, proj)
			AudioManager.play_sfx(&"player_dash")
			return true

		&"shockwave_thrust":
			var mult: float = 1.8 if rank == 1 else (2.2 if rank == 2 else 2.7)
			var dmg: int = int(roundf(float(atk) * mult))
			var wave := SkillProjectile.new()
			wave.global_position = player.global_position + Vector2(0, -12) + dir * 12.0
			wave.setup(dir, 210.0, dmg, Color(1.0, 0.36, 0.36, 1.0), true, 16.0, 1.7, 0.85)
			_spawn_node(player, wave)
			AudioManager.play_sfx(&"sword_swing")
			return true

		&"frost_nova":
			var radius: float = 58.0 + float(maxi(0, rank - 1)) * 8.0
			var dmg: int = 12 + (rank * 6) + intl * 2
			var slow_dur: float = 2.0 + float(maxi(0, rank - 1)) * 0.5
			var ring := SkillAoeRing.new()
			ring.global_position = player.global_position + Vector2(0, -10)
			ring.setup(dmg, radius, 0.36, Color(0.55, 0.92, 1.0, 1.0), 1.2, 0.45, slow_dur)
			_spawn_node(player, ring)
			AudioManager.play_sfx(&"level_up")
			return true

		&"phantom_strike":
			if player._is_dashing:
				return false
			player._start_dash(input_dir, 360.0)
			var mult: float = 1.8 if rank == 1 else (2.2 if rank == 2 else 2.7)
			var dmg: int = int(roundf(float(atk) * mult))
			var player_id: int = player.get_instance_id()
			var timer := player.get_tree().create_timer(player.dash_duration)
			timer.timeout.connect(func() -> void:
				var p := instance_from_id(player_id) as Node2D
				if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
					return
				var ring := SkillAoeRing.new()
				ring.global_position = p.global_position + Vector2(0, -10)
				ring.setup(dmg, 44.0, 0.24, Color(0.72, 0.56, 1.0, 1.0), 1.8)
				_spawn_node(p, ring)
				AudioManager.play_sfx(&"sword_swing")
			)
			return true

		&"tempest_rush":
			if player._is_dashing:
				return false
			player._start_dash(input_dir, 400.0)
			var mult: float = 2.0 if rank == 1 else (2.5 if rank == 2 else 3.1)
			var radius: float = 64.0 + float(maxi(0, rank - 1)) * 8.0
			var dmg: int = int(roundf(float(atk) * mult))
			var player_id: int = player.get_instance_id()
			var timer := player.get_tree().create_timer(player.dash_duration)
			timer.timeout.connect(func() -> void:
				var p := instance_from_id(player_id) as Node2D
				if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
					return
				var ring := SkillAoeRing.new()
				ring.global_position = p.global_position + Vector2(0, -10)
				ring.setup(dmg, radius, 0.3, Color(0.42, 0.95, 0.88, 1.0), 2.0)
				_spawn_node(p, ring)
				AudioManager.play_sfx(&"level_up")
			)
			return true

		&"executioner":
			var mult: float = 2.5 if rank == 1 else (3.0 if rank == 2 else 3.6)
			var radius: float = 52.0 + float(maxi(0, rank - 1)) * 6.0
			var ring := SkillAoeRing.new()
			ring.global_position = player.global_position + Vector2(0, -10) + dir * 14.0
			ring.setup(int(roundf(float(atk) * mult)), radius, 0.25, Color(1.0, 0.24, 0.28, 1.0), 2.4)
			_spawn_node(player, ring)
			AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.78, "pitch_max": 0.88})
			return true

		&"arcane_surge":
			var base_dmg: int = 28 if rank == 1 else (38 if rank == 2 else 50)
			var dmg: int = base_dmg + intl * (rank + 3)
			var radius: float = 72.0 if rank == 1 else (80.0 if rank == 2 else 90.0)
			var ring := SkillAoeRing.new()
			ring.global_position = player.global_position + Vector2(0, -10)
			ring.setup(dmg, radius, 0.4, Color(0.5, 0.72, 1.0, 1.0), 1.8)
			_spawn_node(player, ring)
			AudioManager.play_sfx(&"level_up")
			return true

	return false


static func _spawn_node(player: Node2D, node: Node2D) -> void:
	var parent_node := player.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(node)
	else:
		player.add_child(node)
