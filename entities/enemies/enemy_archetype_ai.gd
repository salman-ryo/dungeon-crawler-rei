extends RefCounted
class_name EnemyArchetypeAI
## Stateless helper encapsulating monster archetype profiles, rarity aggro scaling,
## A* path/steering navigation, melee flank slots, ranged kiting, and predictive aiming.

const EnemyVariantData = preload("res://entities/enemies/enemy_variant_data.gd")
const EnemyProjectile = preload("res://entities/enemies/enemy_projectile.gd")
const PlayerScript = preload("res://entities/player/player.gd")


static func resolve_archetype(enemy: Node) -> StringName:
	if not is_instance_valid(enemy):
		return &"generic"
	if "ai_archetype" in enemy:
		var explicit_arch: StringName = enemy.get("ai_archetype")
		if explicit_arch != &"":
			return explicit_arch

	var key: String = ""
	if enemy.has_method("get_enemy_id"):
		key = str(enemy.call("get_enemy_id")).to_lower()
	if key.is_empty() and not enemy.scene_file_path.is_empty():
		key = enemy.scene_file_path.get_file().get_basename().to_lower()

	if key.contains("bat"):
		return &"bat"
	if key.contains("slime"):
		return &"slime"
	if key.contains("rhino_beetle") or key.contains("stag_beetle"):
		return &"beetle"
	if key.contains("mushroom"):
		return &"mushroom"
	if key.contains("goblin_archer") or key.contains("archer"):
		return &"archer"
	if key.contains("ghost"):
		return &"ghost"
	if key.contains("ladybird"):
		return &"ladybird"
	if key.contains("mage"):
		return &"mage"
	if key.contains("orc"):
		return &"orc"
	if key.contains("dragon"):
		return &"dragon"
	return &"generic"


static func get_default_patrol_radius(archetype: StringName) -> float:
	match archetype:
		&"bat", &"ladybird":
			return 54.0
		&"slime":
			return 46.0
		&"archer", &"ghost":
			return 42.0
		&"mushroom":
			return 26.0
		&"beetle", &"orc":
			return 30.0
	return 38.0


static func get_rarity_profile(enemy: Node) -> Dictionary:
	var tier: int = EnemyVariantData.Tier.NORMAL
	if is_instance_valid(enemy):
		if enemy.is_in_group("bosses"):
			tier = EnemyVariantData.Tier.MINI_BOSS
		elif "variant_data" in enemy and enemy.get("variant_data") != null:
			var vd: EnemyVariantData = enemy.get("variant_data") as EnemyVariantData
			if vd != null:
				tier = vd.tier

	match tier:
		EnemyVariantData.Tier.ELEMENTAL_VARIANT:
			return {
				"detect_mult": 1.18,
				"leash_radius": 320.0,
				"memory": 4.5,
				"rally_radius": 90.0,
				"lead_factor": 0.25,
				"proj_speed_mult": 1.08,
				"volley_count": 1,
			}
		EnemyVariantData.Tier.ELITE:
			return {
				"detect_mult": 1.42,
				"leash_radius": 420.0,
				"memory": 7.0,
				"rally_radius": 135.0,
				"lead_factor": 0.55,
				"proj_speed_mult": 1.15,
				"volley_count": 2,
			}
		EnemyVariantData.Tier.MINI_BOSS:
			return {
				"detect_mult": 1.80,
				"leash_radius": 780.0,
				"memory": 12.0,
				"rally_radius": 190.0,
				"lead_factor": 0.72,
				"proj_speed_mult": 1.22,
				"volley_count": 2,
			}
		_:
			return {
				"detect_mult": 1.0,
				"leash_radius": 250.0,
				"memory": 3.2,
				"rally_radius": 60.0,
				"lead_factor": 0.0,
				"proj_speed_mult": 1.0,
				"volley_count": 1,
			}


static func get_projectile_speed_for_style(style: int, configured_speed: float, speed_mult: float = 1.0) -> float:
	var base: float = configured_speed
	if base <= 0.0:
		match style:
			EnemyProjectile.Style.ARROW:
				base = 235.0
			EnemyProjectile.Style.THROWN_AXE:
				base = 215.0
			_:
				base = 195.0
	return base * maxf(0.5, speed_mult)


static func compute_aim_direction(
	shooter_pos: Vector2,
	target: Node2D,
	proj_speed: float,
	lead_factor: float
) -> Vector2:
	if not is_instance_valid(target):
		return Vector2.RIGHT
	var target_pos: Vector2 = target.global_position
	if lead_factor > 0.01 and target is CharacterBody2D:
		var t_vel: Vector2 = (target as CharacterBody2D).velocity
		var dist: float = shooter_pos.distance_to(target_pos)
		var travel_t: float = clampf(dist / maxf(80.0, proj_speed), 0.0, 0.55)
		target_pos += t_vel * travel_t * clampf(lead_factor, 0.0, 1.0)
	var dir: Vector2 = target_pos - shooter_pos
	return dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT


static func has_clear_los(
	world: World2D,
	from_pos: Vector2,
	to_pos: Vector2,
	ignore_water: bool = true
) -> bool:
	if world == null or world.direct_space_state == null:
		return true
	if from_pos.distance_squared_to(to_pos) < 16.0:
		return true
	var space := world.direct_space_state
	var excluded: Array[RID] = []
	for _attempt in range(6):
		var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.exclude = excluded
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider: Object = hit.get("collider")
		if collider == null:
			return true
		var col_node := collider as Node
		if col_node.is_in_group("enemies") or (col_node is PlayerScript):
			excluded.append(hit.get("rid"))
			continue
		if ignore_water and col_node is TileMapLayer and col_node.name == "WaterLayer":
			excluded.append(hit.get("rid"))
			continue
		return false
	return true


static func has_clear_shot_corridor(
	world: World2D,
	from_pos: Vector2,
	to_pos: Vector2,
	half_width: float = 6.0,
	ignore_water: bool = true
) -> bool:
	var diff: Vector2 = to_pos - from_pos
	if diff.length_squared() < 16.0:
		return true
	if not has_clear_los(world, from_pos, to_pos, ignore_water):
		return false
	var perp: Vector2 = Vector2(-diff.y, diff.x).normalized() * half_width
	return (
		has_clear_los(world, from_pos + perp, to_pos + perp * 0.5, ignore_water)
		and has_clear_los(world, from_pos - perp, to_pos - perp * 0.5, ignore_water)
	)


static func find_ranged_vantage_point(
	world: World2D,
	shooter_pos: Vector2,
	target_pos: Vector2,
	min_r: float,
	max_r: float,
	nav_grid: Variant,
	room_origin: Vector2,
	is_flying: bool,
	prefer_sign: float = 1.0
) -> Vector2:
	var from_target: Vector2 = shooter_pos - target_pos
	var dist: float = from_target.length()
	var base_ang: float = from_target.angle() if dist > 1.0 else 0.0
	var ideal_r: float = clampf(dist, min_r + 16.0, max_r - 18.0)
	var s: float = 1.0 if prefer_sign >= 0.0 else -1.0
	var angle_offsets: Array[float] = [0.45 * s, -0.45 * s, 0.90 * s, -0.90 * s, 1.40 * s, -1.40 * s, 2.0 * s, -2.0 * s]
	for rad in [ideal_r, clampf(ideal_r * 0.78, min_r + 8.0, max_r - 12.0)]:
		for off in angle_offsets:
			var candidate: Vector2 = target_pos + Vector2.RIGHT.rotated(base_ang + off) * rad
			if nav_grid != null and nav_grid.has_method("is_local_pos_walkable"):
				if not bool(nav_grid.call("is_local_pos_walkable", candidate - room_origin, is_flying)):
					continue
			if has_clear_shot_corridor(world, candidate + Vector2(0.0, -6.0), target_pos + Vector2(0.0, -6.0), 6.0, true):
				return candidate
	return target_pos


static func compute_flank_destination(
	enemy_iid: int,
	player_pos: Vector2,
	enemy_pos: Vector2,
	ring_dist: float,
	nav_grid: Variant,
	room_origin: Vector2,
	is_flying: bool
) -> Vector2:
	var from_player: Vector2 = enemy_pos - player_pos
	var base_angle: float = from_player.angle() if from_player.length_squared() > 1.0 else 0.0
	var slot_index: int = ( absi(enemy_iid) % 5 ) - 2 # -2, -1, 0, +1, +2
	var flank_angle: float = base_angle + float(slot_index) * 0.55
	var desired: Vector2 = player_pos + Vector2.RIGHT.rotated(flank_angle) * ring_dist
	if nav_grid != null and nav_grid.has_method("is_local_pos_walkable"):
		if not bool(nav_grid.call("is_local_pos_walkable", desired - room_origin, is_flying)):
			return player_pos
	return desired


static func compute_kite_direction(
	world: World2D,
	my_pos: Vector2,
	player_pos: Vector2,
	nav_grid: Variant,
	room_origin: Vector2,
	is_flying: bool,
	preferred_sign: float
) -> Vector2:
	var away: Vector2 = (my_pos - player_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	var s: float = 1.0 if preferred_sign >= 0.0 else -1.0
	var candidate_angles: Array[float] = [0.0, 0.55 * s, -0.55 * s, 1.15 * s, -1.15 * s]
	for ang in candidate_angles:
		var dir: Vector2 = away.rotated(ang)
		var probe: Vector2 = my_pos + dir * 24.0
		if nav_grid != null and nav_grid.has_method("is_local_pos_walkable"):
			if not bool(nav_grid.call("is_local_pos_walkable", probe - room_origin, is_flying)):
				continue
		if has_clear_los(world, my_pos + Vector2(0.0, -6.0), probe + Vector2(0.0, -6.0), is_flying):
			return dir
	return away


static func steer_around_obstacles(
	world: World2D,
	from_pos: Vector2,
	desired_dir: Vector2,
	probe_dist: float,
	is_flying: bool,
	prefer_sign: float = 1.0
) -> Vector2:
	if desired_dir == Vector2.ZERO:
		return Vector2.ZERO
	var base: Vector2 = desired_dir.normalized()
	var origin: Vector2 = from_pos + Vector2(0.0, -6.0)
	if has_clear_los(world, origin, origin + base * probe_dist, is_flying):
		return base
	var s: float = 1.0 if prefer_sign >= 0.0 else -1.0
	for ang in [0.45 * s, -0.45 * s, 0.9 * s, -0.9 * s, 1.35 * s, -1.35 * s]:
		var candidate: Vector2 = base.rotated(ang)
		if has_clear_los(world, origin, origin + candidate * probe_dist, is_flying):
			return candidate
	return base
