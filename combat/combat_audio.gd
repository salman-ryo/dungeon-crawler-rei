extends RefCounted
class_name CombatAudio
## Resolves and plays lightweight, crowd-safe enemy attack impact SFX on the player.
## Physical hits map automatically to Light/Medium/Heavy weight classes via enemy archetype
## and tier; elemental hits route through ELEMENT_HIT_SFX for future drop-in SFX IDs.

enum PhysicalWeight {
	LIGHT = 0,
	MEDIUM = 1,
	HEAVY = 2,
}

const ARCHETYPE_WEIGHT: Dictionary = {
	&"bat": PhysicalWeight.LIGHT,
	&"ladybird": PhysicalWeight.LIGHT,
	&"slime": PhysicalWeight.LIGHT,
	&"mushroom": PhysicalWeight.MEDIUM,
	&"beetle": PhysicalWeight.MEDIUM,
	&"archer": PhysicalWeight.MEDIUM,
	&"ghost": PhysicalWeight.MEDIUM,
	&"mage": PhysicalWeight.MEDIUM,
	&"generic": PhysicalWeight.MEDIUM,
	&"orc": PhysicalWeight.HEAVY,
	&"dragon": PhysicalWeight.HEAVY,
}

const WEIGHT_SFX_IDS: Array[StringName] = [
	&"enemy_hit_light",
	&"enemy_hit_medium",
	&"enemy_hit_heavy",
]

const WEIGHT_PITCH_RANGES: Array[Vector2] = [
	Vector2(1.00, 1.15),
	Vector2(0.94, 1.06),
	Vector2(0.88, 0.98),
]

## Future elemental hit SFX mapping (e.g. Element.LIGHTNING -> &"enemy_hit_lightning").
## Leaving an element unmapped keeps elemental impact audio silent until dedicated assets are added.
const ELEMENT_HIT_SFX: Dictionary = {}


static func play_player_hit_sfx(
	packet: DamagePacket,
	result: DamageResult,
	player_max_hp: int
) -> void:
	if packet == null or result == null or packet.is_dot or result.total_damage <= 0:
		return

	var am := _get_audio_manager()
	if am == null:
		return

	if packet.primary_element != ElementType.Element.PHYSICAL:
		var elem_sfx: StringName = ELEMENT_HIT_SFX.get(packet.primary_element, &"")
		if elem_sfx != &"":
			am.call("play_sfx", elem_sfx)
			return
		# Elemental-affinity enemies (e.g. SlimeAcid, SlimeEmber, BatNight) still deal
		# physical melee/contact hits. Until dedicated elemental SFX are added, play the
		# physical weight impact for melee/contact attacks and keep elemental ranged silent.
		if packet.is_ranged:
			return

	var source: Node = packet.source if is_instance_valid(packet.source) else null
	var weight: int = _resolve_physical_weight(source)
	var tier: int = _resolve_enemy_tier(source)

	# Promote mini-bosses/bosses one weight step so heavy elites feel distinct without new assets.
	if tier >= EnemyVariantData.Tier.MINI_BOSS and weight < PhysicalWeight.HEAVY:
		weight += 1

	var clamped_weight: int = clampi(weight, 0, WEIGHT_SFX_IDS.size() - 1)
	var sfx_id: StringName = WEIGHT_SFX_IDS[clamped_weight]
	var overrides: Dictionary = _build_physical_overrides(clamped_weight, tier, result.total_damage, player_max_hp)
	am.call("play_sfx", sfx_id, overrides)


static func _resolve_physical_weight(source: Node) -> int:
	if not is_instance_valid(source):
		return PhysicalWeight.MEDIUM

	var arch: StringName = _extract_archetype(source)
	if ARCHETYPE_WEIGHT.has(arch):
		return int(ARCHETYPE_WEIGHT[arch])
	return PhysicalWeight.MEDIUM


static func _extract_archetype(source: Node) -> StringName:
	if not is_instance_valid(source):
		return &"generic"

	var cached: Variant = source.get("_archetype")
	if cached is StringName and cached != &"":
		return cached

	var explicit_arch: Variant = source.get("ai_archetype")
	if explicit_arch is StringName and explicit_arch != &"":
		return explicit_arch

	var key: String = ""
	if source.has_method("get_enemy_id"):
		key = str(source.call("get_enemy_id")).to_lower()
	elif source.get("enemy_id") is StringName and source.get("enemy_id") != &"":
		key = str(source.get("enemy_id")).to_lower()
	if key.is_empty() and not source.scene_file_path.is_empty():
		key = source.scene_file_path.get_file().get_basename().to_lower()

	for arch_key in ARCHETYPE_WEIGHT.keys():
		var token: String = str(arch_key)
		if token != "generic" and key.contains(token):
			return arch_key
	if key.contains("goblin_archer"):
		return &"archer"
	return &"generic"


static func _resolve_enemy_tier(source: Node) -> int:
	if not is_instance_valid(source):
		return EnemyVariantData.Tier.NORMAL
	if source.is_in_group("bosses"):
		return EnemyVariantData.Tier.MINI_BOSS
	var vd: Variant = source.get("variant_data")
	if vd is EnemyVariantData:
		return (vd as EnemyVariantData).tier
	return EnemyVariantData.Tier.NORMAL


static func _build_physical_overrides(weight: int, tier: int, damage: int, player_max_hp: int) -> Dictionary:
	var vol_offset: float = 0.0
	var pitch_scale_mult: float = 1.0

	if tier == EnemyVariantData.Tier.ELITE:
		vol_offset += 1.0
		pitch_scale_mult *= 0.95
	elif tier >= EnemyVariantData.Tier.MINI_BOSS:
		vol_offset += 2.0
		pitch_scale_mult *= 0.90

	var heavy_threshold: int = maxi(4, int(roundf(float(maxi(1, player_max_hp)) * 0.15)))
	if damage >= heavy_threshold:
		vol_offset += 0.8
		pitch_scale_mult *= 0.96
	elif damage <= 3:
		vol_offset -= 1.5
		pitch_scale_mult *= 1.04

	if is_equal_approx(vol_offset, 0.0) and is_equal_approx(pitch_scale_mult, 1.0):
		return {}

	var base_vol: float = -11.0
	var base_pitch: Vector2 = WEIGHT_PITCH_RANGES[clampi(weight, 0, WEIGHT_PITCH_RANGES.size() - 1)]
	return {
		"volume_db": clampf(base_vol + vol_offset, -14.5, -8.5),
		"pitch_min": clampf(base_pitch.x * pitch_scale_mult, 0.74, 1.20),
		"pitch_max": clampf(base_pitch.y * pitch_scale_mult, 0.80, 1.28),
	}


static func _get_audio_manager() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null or loop.root == null:
		return null
	return loop.root.get_node_or_null("AudioManager")
