extends RefCounted
class_name SkillExecutor
## Executes active and set-bonus skills for the Player.

const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const SkillProjectile = preload("res://skills/skill_projectile.gd")
const SkillOrbitOrbs = preload("res://skills/skill_orbit_orbs.gd")
const SkillStormWisp = preload("res://skills/skill_storm_wisp.gd")
const SkillSingularity = preload("res://skills/skill_singularity.gd")
const SkillMeteorStorm = preload("res://skills/skill_meteor_storm.gd")
const SkillGlacialPrison = preload("res://skills/skill_glacial_prison.gd")
const SkillDimensionSever = preload("res://skills/skill_dimension_sever.gd")
const SkillData = preload("res://skills/skill_data.gd")
const SkillDatabase = preload("res://skills/skill_database.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const DamagePacket = preload("res://combat/damage_packet.gd")
const DungeonPropHelper = preload("res://world/props/dungeon_prop.gd")


static func execute_at(player: Node2D, skill_id: StringName, rank: int, target_world_pos: Vector2) -> bool:
	if not is_instance_valid(player):
		return false

	var crit: float = player.stats.get_crit_chance() if is_instance_valid(player.stats) else 0.0
	var intl: int = player.progression.intelligence if is_instance_valid(player.progression) else 0

	match skill_id:
		&"abyssal_singularity":
			var vortex := SkillSingularity.new()
			vortex.global_position = target_world_pos
			var skill: SkillData = SkillDatabase.get_skill(skill_id)
			var r: float = skill.target_radius if skill != null and skill.target_radius > 0.0 else 88.0
			vortex.setup(player, rank, r, intl, crit)
			_spawn_node(player, vortex)
			return true

		&"starfall_cataclysm":
			var storm := SkillMeteorStorm.new()
			storm.global_position = target_world_pos
			var skill: SkillData = SkillDatabase.get_skill(skill_id)
			var r: float = skill.target_radius if skill != null and skill.target_radius > 0.0 else 78.0
			storm.setup(player, rank, r, intl, crit)
			_spawn_node(player, storm)
			return true

		&"glacial_prison":
			var prison := SkillGlacialPrison.new()
			prison.global_position = target_world_pos
			var skill: SkillData = SkillDatabase.get_skill(skill_id)
			var r: float = skill.target_radius if skill != null and skill.target_radius > 0.0 else 72.0
			prison.setup(player, rank, r, intl, crit)
			_spawn_node(player, prison)
			return true

	var dir_to_target: Vector2 = target_world_pos - player.global_position
	return execute(player, skill_id, rank, dir_to_target)


static func execute(player: Node2D, skill_id: StringName, rank: int, input_dir: Vector2) -> bool:
	if not is_instance_valid(player):
		return false

	var atk: int = player.stats.get_attack_damage() if is_instance_valid(player.stats) else 10
	var crit: float = player.stats.get_crit_chance() if is_instance_valid(player.stats) else 0.0
	var intl: int = player.progression.intelligence if is_instance_valid(player.progression) else 0
	var aspd: float = player.stats.get_attack_speed() if is_instance_valid(player.stats) else 1.0
	var skills = player.get("skills")

	var weapon_elem: ElementType.Element = ElementType.Element.PHYSICAL
	if player.get("equipment") != null and is_instance_valid(player.equipment):
		var wpn = player.equipment.get_equipped_weapon()
		if wpn != null and wpn.attack_element != ElementType.Element.PHYSICAL:
			weapon_elem = wpn.attack_element

	var dir: Vector2 = input_dir.normalized() if input_dir != Vector2.ZERO else player.facing_dir
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT

	match skill_id:
		# =====================================================================
		# BRANCH 1: MOBILITY & SURVIVAL
		# =====================================================================
		&"sprint":
			if not is_instance_valid(skills):
				return false
			# Arcuz 2 spec: 10s buff, 1.5x - 2.0x move speed and attack animation speed.
			var dur: float = 10.0
			var boost: float = clampf(0.50 + 0.25 * float(rank - 1), 0.50, 1.0)
			skills.apply_buff(&"sprint", dur, {
				"move_pct": boost,
				"aspd_pct": boost,
			})
			_spawn_ring(player, 0, 28.0, 0.25, Color(0.38, 0.92, 0.65, 0.9), 0.0, ElementType.Element.PHYSICAL, 0.0)
			AudioManager.play_sfx(&"player_dash")
			return true

		&"deflection":
			if not is_instance_valid(skills):
				return false
			var dur: float = 1.5 + 0.5 * float(rank)
			var pb_window: float = 0.25 + 0.10 * float(rank)
			var now_sec: float = float(Time.get_ticks_msec()) * 0.001
			skills.apply_buff(&"deflection", dur, {"perfect_until": now_sec + pb_window})
			_spawn_ring(player, 0, 32.0, 0.3, Color(0.45, 0.72, 0.98, 0.95), 0.0, ElementType.Element.PHYSICAL, 0.0)
			AudioManager.play_sfx(&"level_up", {"pitch_min": 1.15, "pitch_max": 1.25, "volume_db": -8.0})
			return true

		# =====================================================================
		# BRANCH 2: COMBAT TACTICS & FINESSE
		# =====================================================================
		&"backstab":
			var target: Node2D = _find_nearest_enemy(player, 180.0)
			var dest: Vector2 = player.global_position + dir * 48.0
			if is_instance_valid(target):
				var t_facing = target.get("facing_dir")
				var behind_dir: Vector2 = -(t_facing as Vector2).normalized() if (t_facing is Vector2 and (t_facing as Vector2) != Vector2.ZERO) else (player.global_position - target.global_position).normalized()
				dest = _find_safe_backstab_pos(player, target.global_position, behind_dir, 22.0)
				player.global_position = dest
				player.facing_dir = (target.global_position - player.global_position).normalized()
			else:
				player.global_position = dest

			var strikes: int = 1 if rank == 1 else (3 if rank == 2 else 6)
			var mult_per: float = 1.6 if rank == 1 else (0.9 if rank == 2 else 0.75)
			var dmg_per: int = maxi(2, int(roundf(float(atk) * mult_per)))
			var total_dur: float = 0.14 + float(strikes) * 0.07
			var combat = player.get("_combat")
			if combat != null and combat.has_method("enter_skill_state"):
				combat.enter_skill_state(total_dur, true)
			if player.get("_invincibility_timer") != null:
				player.set("_invincibility_timer", maxf(float(player.get("_invincibility_timer")), total_dur))

			var player_id: int = player.get_instance_id()
			for i in range(strikes):
				var delay: float = float(i) * 0.07
				var t := player.get_tree().create_timer(delay)
				t.timeout.connect(func() -> void:
					var p := instance_from_id(player_id) as Node2D
					if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
						return
					var ring := _spawn_ring(p, dmg_per, 34.0, 0.16, Color(0.95, 0.32, 0.48, 0.95), 0.6, weapon_elem, clampf(crit + 0.25, 0.0, 1.0))
					ring.global_position = p.global_position + Vector2(0, -10) + p.facing_dir * 12.0
					AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.1, "pitch_max": 1.3})
				)
			return true

		&"berserk":
			if not is_instance_valid(skills):
				return false
			# Arcuz 2 spec: 10s buff, 2.0x outgoing physical dmg & 2.0x incoming dmg taken (in player.gd).
			var dur: float = 10.0
			skills.apply_buff(&"berserk", dur, {"atk_pct": 1.0, "def_pct": -0.50})
			_spawn_ring(player, 0, 38.0, 0.3, Color(0.96, 0.2, 0.22, 0.95), 0.0, ElementType.Element.PHYSICAL, 0.0)
			AudioManager.play_sfx(&"level_up", {"pitch_min": 0.7, "pitch_max": 0.85})
			return true

		&"divine_blessing":
			if not is_instance_valid(skills):
				return false
			var dur: float = 3.0 + float(rank) * 2.0
			var shred: float = 0.15 + 0.15 * float(rank)
			skills.apply_buff(&"divine_blessing", dur, {"armor_shred": shred})
			_spawn_ring(player, 0, 44.0, 0.35, Color(1.0, 0.86, 0.34, 0.95), 0.0, ElementType.Element.PHYSICAL, 0.0)
			AudioManager.play_sfx(&"level_up")
			return true

		# =====================================================================
		# BRANCH 3: WEAPON MASTERY & BLADE ARTS
		# =====================================================================
		&"sword_lunge":
			# Arcuz 2 spec: dash forward ~140px over 180ms, piercing 1.3x ATK, pass-through & brief i-frames.
			var dmg: int = maxi(1, int(roundf(float(atk) * (1.3 + float(rank - 1) * 0.25))))
			var lunge_dist: float = 140.0
			var lunge_dur: float = 0.18
			var combat = player.get("_combat")
			if combat != null and combat.has_method("enter_skill_state"):
				combat.enter_skill_state(lunge_dur + 0.04, false)
			if player.get("_invincibility_timer") != null:
				player.set("_invincibility_timer", maxf(float(player.get("_invincibility_timer")), lunge_dur))
			if player.has_method("enable_temp_pass_through"):
				player.enable_temp_pass_through(lunge_dur)
			var hit_ids: Dictionary = {}
			var prop_hit_ids: Array[int] = []
			var player_id: int = player.get_instance_id()
			var start_pos: Vector2 = player.global_position
			var tw := player.create_tween()
			tw.tween_method(func(t: float) -> void:
				var p := instance_from_id(player_id) as CharacterBody2D
				if not is_instance_valid(p):
					return
				var target_pos: Vector2 = start_pos + dir * (lunge_dist * t)
				p.velocity = (target_pos - p.global_position) / maxf(p.get_physics_process_delta_time(), 0.016)
				p.move_and_slide()
				for e in p.get_tree().get_nodes_in_group("enemies"):
					if not is_instance_valid(e) or not (e is Node2D):
						continue
					var eid: int = e.get_instance_id()
					if hit_ids.has(eid):
						continue
					if e.has_method("is_dead") and e.is_dead():
						continue
					var reach_bonus: float = float(e.call("get_reach_bonus")) if e.has_method("get_reach_bonus") else 0.0
					if (e as Node2D).global_position.distance_to(p.global_position) <= 28.0 + reach_bonus:
						hit_ids[eid] = true
						if e.has_method("take_damage_packet"):
							var pkt := DamagePacket.create_physical(dmg, dir, 1.1, p)
							pkt.primary_element = weapon_elem
							pkt.crit_chance = crit
							pkt.is_skill = true
							e.take_damage_packet(pkt)
						elif e.has_method("take_damage"):
							e.take_damage(dmg, dir, 1.1)
				DungeonPropHelper.hit_destructibles_in_area(p.get_tree(), p.global_position, 28.0, dmg, dir, -1.0, prop_hit_ids)
			, 0.0, 1.0, lunge_dur)
			AudioManager.play_sfx(&"sword_swing")
			_chain_final_blow(player, &"sword_final_blow", dir, atk, aspd, lunge_dur)
			return true

		&"axe_reaper":
			# Arcuz 2 spec: Phase 1 Leap (280ms, super-armor) -> Phase 2 360° Slam (80px, 2.0x ATK, 2.5x armor/poise, 90ms hit-stop).
			var dmg: int = maxi(1, int(roundf(float(atk) * (2.0 + float(rank - 1) * 0.35))))
			var leap_dur: float = 0.28
			var slam_radius: float = 80.0
			var combat = player.get("_combat")
			if combat != null and combat.has_method("enter_skill_state"):
				combat.enter_skill_state(leap_dur + 0.14, true)
			var sprite_node := player.get_node_or_null("CharacterSprite") as AnimatedSprite2D
			var base_sy: float = sprite_node.position.y if is_instance_valid(sprite_node) else -14.0
			var player_id: int = player.get_instance_id()
			var leap_tw := player.create_tween()
			leap_tw.tween_method(func(t: float) -> void:
				var p := instance_from_id(player_id) as CharacterBody2D
				if not is_instance_valid(p):
					return
				var sp := p.get_node_or_null("CharacterSprite") as AnimatedSprite2D
				if is_instance_valid(sp):
					sp.position.y = base_sy - sin(t * PI) * 28.0
				p.velocity = dir * 130.0
				p.move_and_slide()
			, 0.0, 1.0, leap_dur)
			leap_tw.tween_callback(func() -> void:
				var p := instance_from_id(player_id) as Node2D
				if not is_instance_valid(p):
					return
				var sp := p.get_node_or_null("CharacterSprite") as AnimatedSprite2D
				if is_instance_valid(sp):
					sp.position.y = base_sy
				var ring := _spawn_ring(p, dmg, slam_radius, 0.30, Color(0.96, 0.38, 0.26, 1.0), 2.5, weapon_elem, crit)
				ring.global_position = p.global_position
				for e in p.get_tree().get_nodes_in_group("enemies"):
					if not is_instance_valid(e) or not (e is Node2D):
						continue
					var reach_bonus: float = float(e.call("get_reach_bonus")) if e.has_method("get_reach_bonus") else 0.0
					if (e as Node2D).global_position.distance_to(p.global_position) <= slam_radius + reach_bonus:
						if e.has_method("take_damage_packet"):
							var kb: Vector2 = ((e as Node2D).global_position - p.global_position).normalized()
							var pkt := DamagePacket.create_physical(dmg, kb, 2.5, p)
							pkt.armor_damage_mult = 2.5
							pkt.hit_stop_duration = 0.090
							pkt.screen_shake_intensity = 3.5
							pkt.stun_duration = 0.45
							pkt.is_skill = true
							pkt.crit_chance = crit
							e.take_damage_packet(pkt)
				AudioManager.play_sfx(&"sword_enemy_hit", {"pitch_min": 0.62, "pitch_max": 0.74, "volume_db": -8.0})
			)
			AudioManager.play_sfx(&"player_dash", {"pitch_min": 0.85, "pitch_max": 0.95})
			_chain_final_blow(player, &"axe_final_blow", dir, atk, aspd, leap_dur + 0.05)
			return true

		&"falchion_flurry":
			var hits: int = 2 + rank
			var dmg_each: int = maxi(2, int(roundf(float(atk) * (0.75 + 0.1 * float(rank)))))
			var player_id: int = player.get_instance_id()
			for i in range(hits):
				var t := player.get_tree().create_timer(float(i) * 0.08)
				t.timeout.connect(func() -> void:
					var p := instance_from_id(player_id) as Node2D
					if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
						return
					var ring := _spawn_ring(p, dmg_each, 36.0, 0.16, Color(0.36, 0.92, 0.84, 0.95), 0.7, weapon_elem, crit)
					ring.global_position = p.global_position + Vector2(0, -10) + dir * 14.0
					AudioManager.play_sfx(&"sword_swing", {"pitch_min": 1.15, "pitch_max": 1.35})
				)
			_chain_final_blow(player, &"falchion_final_blow", dir, atk, aspd, float(hits) * 0.08)
			return true

		&"hurricane", &"blade_storm":
			# Arcuz 2 spec: continuous 360° spin (64px radius) for 2.0s, ticks every 0.2s at 0.5x ATK, 60% move speed.
			var spin_dur: float = 2.0
			var tick_interval: float = 0.2
			var ticks: int = int(roundf(spin_dur / tick_interval))
			var radius: float = 64.0
			var dmg_each: int = maxi(1, int(roundf(float(atk) * 0.5)))
			if is_instance_valid(skills):
				skills.apply_buff(&"blade_storm_spin", spin_dur, {})
			var player_id: int = player.get_instance_id()
			for i in range(ticks):
				var t := player.get_tree().create_timer(float(i) * tick_interval)
				t.timeout.connect(func() -> void:
					var p := instance_from_id(player_id) as Node2D
					if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
						return
					var col: Color = Color(1.0, 0.34, 0.38, 0.90) if skill_id == &"blade_storm" else Color(1.0, 0.64, 0.28, 0.90)
					_spawn_ring(p, dmg_each, radius, 0.16, col, 0.9, weapon_elem, crit)
					AudioManager.play_sfx(&"sword_swing", {"pitch_min": 0.95, "pitch_max": 1.15})
				)
			return true

		&"dimension_sever":
			var sever := SkillDimensionSever.new()
			sever.setup(player, rank, atk, intl, crit, dir, weapon_elem)
			_spawn_node(player, sever)
			return true

		# =====================================================================
		# BRANCH 4: ARCANE & ELEMENTAL ARTS
		# =====================================================================
		&"force_wave":
			var base_dmg: int = 16 if rank == 1 else (24 if rank == 2 else 34)
			var dmg: int = base_dmg + intl * (rank + 1)
			var wave := SkillProjectile.new()
			wave.global_position = player.global_position + Vector2(0, -12) + dir * 10.0
			wave.setup(dir, 230.0, dmg, Color(0.42, 0.68, 1.0, 1.0), true, 16.0, 1.2, 0.9)
			wave.element = ElementType.Element.ARCANE
			wave.crit_chance = crit
			wave.source_node = player
			_spawn_node(player, wave)
			AudioManager.play_sfx(&"player_dash")
			return true

		&"force_globe":
			var radius: float = 60.0 + float(rank - 1) * 11.0
			var base_dmg: int = 22 if rank == 1 else (32 if rank == 2 else 44)
			var dmg: int = base_dmg + intl * (rank + 1)
			var ring := _spawn_ring(player, dmg, radius, 0.36, Color(0.58, 0.48, 1.0, 1.0), 2.4, ElementType.Element.ARCANE, crit)
			ring.status_procs = [StatusProcData.create_proc(StatusProcData.StatusType.ARCANE_MARK, 0.5, float(8 + intl), 4.0)]
			AudioManager.play_sfx(&"level_up")
			return true

		&"elemental_wave":
			var elem: ElementType.Element = weapon_elem if weapon_elem != ElementType.Element.PHYSICAL else ElementType.Element.FIRE
			var col: Color = ElementType.get_color(elem)
			var base_dmg: int = 18 if rank == 1 else (26 if rank == 2 else 36)
			var dmg: int = base_dmg + intl * (rank + 1)
			var st_type: StatusProcData.StatusType = StatusProcData.get_default_status_for_element(elem)
			for angle_deg in [-20.0, 0.0, 20.0]:
				var spread_dir: Vector2 = dir.rotated(deg_to_rad(angle_deg))
				var proj := SkillProjectile.new()
				proj.global_position = player.global_position + Vector2(0, -12) + spread_dir * 10.0
				proj.setup(spread_dir, 210.0, dmg, col, true, 14.0, 1.1, 0.85)
				proj.element = elem
				proj.crit_chance = crit
				proj.source_node = player
				if st_type != StatusProcData.StatusType.NONE:
					proj.status_procs = [StatusProcData.create_proc(st_type, 0.4, float(5 + intl), 3.0)]
				_spawn_node(player, proj)
			AudioManager.play_sfx(&"sword_swing")
			return true

		&"fire_elemental":
			var orbs := SkillOrbitOrbs.new()
			orbs.target_node = player
			orbs.orb_count = 3
			orbs.orbit_radius = 48.0
			orbs.hit_cooldown = 0.50
			orbs.duration = 4.0 + float(rank) * 2.0
			orbs.damage_per_hit = 8 + rank * 4 + intl
			orbs.element = ElementType.Element.FIRE
			orbs.orb_color = Color(1.0, 0.42, 0.16, 1.0)
			orbs.status_proc = StatusProcData.create_proc(StatusProcData.StatusType.BURN, 0.65, float(5 + rank * 2), 3.0)
			_spawn_node(player, orbs)
			AudioManager.play_sfx(&"level_up")
			return true

		&"summon_storm":
			var wisp := SkillStormWisp.new()
			wisp.owner_node = player
			wisp.global_position = player.global_position + Vector2(0, -24)
			wisp.duration = 5.0 + float(rank) * 2.0
			wisp.damage = 14 + rank * 6 + intl * 2
			wisp.strike_interval = 0.85 - 0.12 * float(rank - 1)
			wisp.shock_chance = 0.35 + 0.15 * float(rank)
			_spawn_node(player, wisp)
			AudioManager.play_sfx(&"level_up")
			return true

		&"guardian":
			if not is_instance_valid(skills):
				return false
			var dur: float = 6.0 + float(rank) * 2.0
			var cap: int = (35 if rank == 1 else (55 if rank == 2 else 80)) + intl * (rank + 1)
			skills.apply_buff(&"guardian", dur, {"shield_hp": cap})
			var barrier := SkillOrbitOrbs.new()
			barrier.target_node = player
			barrier.is_barrier = true
			barrier.orbit_radius = 20.0
			barrier.duration = dur
			barrier.orb_color = Color(0.45, 0.88, 1.0, 1.0)
			_spawn_node(player, barrier)
			AudioManager.play_sfx(&"level_up")
			return true

		# =====================================================================
		# SET BONUS SKILLS
		# =====================================================================
		&"poison_orbs":
			var orbs := SkillOrbitOrbs.new()
			orbs.target_node = player
			orbs.orb_count = 3
			orbs.orbit_radius = 30.0
			orbs.duration = 8.0
			orbs.damage_per_hit = 10 + intl
			orbs.element = ElementType.Element.POISON
			orbs.orb_color = Color(0.4, 0.9, 0.35, 1.0)
			orbs.status_proc = StatusProcData.create_proc(StatusProcData.StatusType.POISON, 0.7, float(6 + intl), 4.0)
			_spawn_node(player, orbs)
			AudioManager.play_sfx(&"level_up")
			return true

		&"chain_lightning":
			return _execute_chain_lightning(player, 24 + intl * 3, 4)

	return false


static func _chain_final_blow(player: Node2D, final_blow_id: StringName, dir: Vector2, atk: int, aspd: float, extra_delay: float = 0.16) -> void:
	var skills = player.get("skills")
	if not is_instance_valid(skills) or skills.get_rank(final_blow_id) <= 0:
		return
	var player_id: int = player.get_instance_id()
	var t := player.get_tree().create_timer(extra_delay)
	t.timeout.connect(func() -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p) or (p.has_method("is_dead") and p.is_dead()):
			return
		var combat = p.get("_combat")
		if combat != null and combat.has_method("trigger_final_blow_chain"):
			combat.trigger_final_blow_chain(final_blow_id, dir, atk, aspd)
	)


static func _execute_chain_lightning(player: Node2D, dmg: int, max_jumps: int) -> bool:
	var enemies := player.get_tree().get_nodes_in_group("enemies")
	var hit_nodes: Array[Node2D] = []
	var origin: Vector2 = player.global_position + Vector2(0, -12)
	var line := Line2D.new()
	line.width = 2.5
	line.default_color = Color(0.65, 0.9, 1.0, 0.95)
	line.z_index = 10
	line.add_point(origin)

	var curr_pos: Vector2 = origin
	for _jump in range(max_jumps):
		var best: Node2D = null
		var best_dist: float = 140.0
		for e in enemies:
			if not is_instance_valid(e) or not (e is Node2D) or e in hit_nodes:
				continue
			if e.has_method("is_dead") and e.is_dead():
				continue
			var d: float = curr_pos.distance_to((e as Node2D).global_position)
			if d < best_dist:
				best_dist = d
				best = e as Node2D
		if best == null:
			break
		hit_nodes.append(best)
		var target_pos: Vector2 = best.global_position + Vector2(0, -8)
		line.add_point((curr_pos + target_pos) * 0.5 + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)))
		line.add_point(target_pos)
		curr_pos = target_pos
		if best.has_method("take_damage_packet"):
			var pkt := DamagePacket.create_elemental(ElementType.Element.LIGHTNING, dmg, Vector2.ZERO, 0.2, player, true)
			pkt.add_proc(StatusProcData.create_proc(StatusProcData.StatusType.SHOCK, 0.55, 0.2, 2.5))
			best.take_damage_packet(pkt)
		elif best.has_method("take_damage"):
			best.take_damage(dmg, Vector2.ZERO)

	_spawn_node(player, line)
	var line_id: int = line.get_instance_id()
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func() -> void:
		var node := instance_from_id(line_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)
	AudioManager.play_sfx(&"level_up")
	return true


static func _find_safe_backstab_pos(player: Node2D, target_pos: Vector2, behind_dir: Vector2, offset: float) -> Vector2:
	var candidate: Vector2 = target_pos + behind_dir * offset
	var space_state := player.get_world_2d().direct_space_state if player.get_world_2d() != null else null
	if space_state == null:
		return candidate
	var query := PhysicsPointQueryParameters2D.new()
	query.collision_mask = 1 # World / wall tilemap layer
	query.position = candidate
	if space_state.intersect_point(query, 1).is_empty():
		return candidate
	# Fallback: try angles around the target to avoid teleporting into a wall.
	for deg in [45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var alt: Vector2 = target_pos + behind_dir.rotated(deg_to_rad(deg)) * offset
		query.position = alt
		if space_state.intersect_point(query, 1).is_empty():
			return alt
	return target_pos


static func _find_nearest_enemy(player: Node2D, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in player.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var d: float = player.global_position.distance_to((e as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = e as Node2D
	return best


static func _spawn_ring(
	player: Node2D,
	dmg: int,
	radius: float,
	duration: float,
	color: Color,
	kb_mult: float,
	elem: ElementType.Element,
	crit_chance: float
) -> SkillAoeRing:
	var ring := SkillAoeRing.new()
	ring.global_position = player.global_position + Vector2(0, -10)
	ring.setup(dmg, radius, duration, color, kb_mult)
	ring.element = elem
	ring.crit_chance = crit_chance
	ring.source_node = player
	_spawn_node(player, ring)
	return ring


static func _spawn_node(player: Node2D, node: Node) -> void:
	var parent_node := player.get_parent()
	if is_instance_valid(parent_node):
		parent_node.add_child(node)
	else:
		player.add_child(node)
