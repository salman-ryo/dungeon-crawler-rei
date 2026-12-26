extends RefCounted
class_name SkillChainReactions
## Shared helpers for Phase 4 Mythic payoffs: Glacial Prison shatter shards and Chain Detonation explosions.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const SkillAoeRing = preload("res://skills/skill_aoe_ring.gd")
const SkillProjectile = preload("res://skills/skill_projectile.gd")
const HitFeedback = preload("res://components/hit_feedback.gd")

const MAX_CHAIN_DEPTH: int = 3


static func shatter_frozen_enemy(enemy_node: Node2D) -> void:
	if not is_instance_valid(enemy_node):
		return
	if bool(enemy_node.get_meta(&"glacial_shattered", false)):
		return
	if not enemy_node.has_meta(&"glacial_prison_shatter"):
		return

	var meta_val: Variant = enemy_node.get_meta(&"glacial_prison_shatter")
	enemy_node.set_meta(&"glacial_shattered", true)
	enemy_node.remove_meta(&"glacial_prison_shatter")
	if not (meta_val is Dictionary):
		return
	var data := meta_val as Dictionary
	var rank: int = clampi(int(data.get("rank", 1)), 1, 3)
	var intl: int = int(data.get("intl", 0))
	var crit: float = float(data.get("crit", 0.0))
	var src_id: int = int(data.get("source_id", 0))
	var src_node: Node = instance_from_id(src_id) as Node if src_id != 0 else null
	var parent_node := enemy_node.get_parent()
	if not is_instance_valid(parent_node):
		return

	var origin: Vector2 = enemy_node.global_position + Vector2(0.0, -10.0)
	var shard_dmg: int = 14 + rank * 7 + intl * 2
	var base_ang: float = randf() * TAU
	for i in range(6):
		var ang: float = base_ang + float(i) * (TAU / 6.0)
		var dir := Vector2(cos(ang), sin(ang))
		var shard := SkillProjectile.new()
		shard.global_position = origin + dir * 6.0
		shard.setup(dir, 250.0, shard_dmg, Color(0.55, 0.94, 1.0, 1.0), true, 12.0, 0.85, 0.55)
		shard.element = ElementType.Element.ICE
		shard.crit_chance = crit
		shard.source_node = src_node
		shard.status_procs = [StatusProcData.create_proc(StatusProcData.StatusType.CHILL, 0.70, 0.40, 2.5)]
		parent_node.add_child(shard)

	var flash_ring := SkillAoeRing.new()
	flash_ring.global_position = origin
	flash_ring.setup(0, 36.0, 0.22, Color(0.62, 0.95, 1.0, 1.0), 0.0)
	parent_node.add_child(flash_ring)

	AudioManager.play_sfx(&"skill_ice_shatter")


static func trigger_chain_detonation(
	origin_world_pos: Vector2,
	player_node: Node,
	enemy_max_hp: int,
	trigger_status: StatusProcData.StatusType,
	next_chain_depth: int,
	spawn_parent: Node
) -> void:
	if next_chain_depth > MAX_CHAIN_DEPTH:
		return
	if not is_instance_valid(player_node) or not is_instance_valid(spawn_parent):
		return
	var skills = player_node.get("skills")
	if not is_instance_valid(skills) or not skills.has_method("get_rank"):
		return
	var rank: int = int(skills.call("get_rank", &"chain_detonation"))
	if rank <= 0:
		return

	var intl: int = int(player_node.progression.intelligence) if player_node.get("progression") != null and is_instance_valid(player_node.progression) else 0
	var crit: float = float(player_node.stats.get_crit_chance()) if player_node.get("stats") != null and is_instance_valid(player_node.stats) else 0.0

	var hp_ratio: float = 0.18 + float(rank - 1) * 0.06
	var depth_scale: float = pow(0.85, float(maxi(0, next_chain_depth - 1)))
	var blast_dmg: int = maxi(8, int(roundf((float(maxi(20, enemy_max_hp)) * hp_ratio + float(intl * (rank + 1))) * depth_scale)))
	var blast_radius: float = 56.0 + float(rank - 1) * 8.0

	var elem: ElementType.Element = StatusProcData.get_element_for_status(trigger_status)
	if elem == ElementType.Element.PHYSICAL:
		elem = ElementType.Element.ARCANE
	var spread_status: StatusProcData.StatusType = trigger_status
	if spread_status == StatusProcData.StatusType.NONE:
		spread_status = StatusProcData.StatusType.ARCANE_MARK

	var ring := SkillAoeRing.new()
	ring.global_position = origin_world_pos
	ring.setup(blast_dmg, blast_radius, 0.28, ElementType.get_color(elem).lightened(0.18), 1.4)
	ring.element = elem
	ring.crit_chance = crit
	ring.source_node = player_node
	ring.chain_depth = next_chain_depth
	ring.status_procs = [StatusProcData.create_proc(spread_status, 0.50 + 0.15 * float(rank), float(5 + rank * 2), 3.2)]
	spawn_parent.call_deferred("add_child", ring)

	var tree := spawn_parent.get_tree()
	if tree != null:
		var vp := spawn_parent.get_viewport()
		var cam := vp.get_camera_2d() if vp != null else null
		HitFeedback.shake_camera(tree, cam, 1.4, 0.10)

	AudioManager.play_sfx(&"skill_chain_blast")
