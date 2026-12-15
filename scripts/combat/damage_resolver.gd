extends RefCounted
class_name DamageResolver
## Pure static damage calculation pipeline: crit roll, DEF, elemental resist/weakness, and proc rolls.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const DamageResult = preload("res://scripts/combat/damage_result.gd")


static func resolve(
	packet: DamagePacket,
	target_defense: int = 0,
	target_resistances: Dictionary = {},
	target_immunities: Array[StatusProcData.StatusType] = [],
	target_damage_taken_mult: float = 1.0
) -> DamageResult:
	var result := DamageResult.new()
	if packet == null:
		return result

	result.primary_element = packet.primary_element

	var is_crit: bool = (not packet.is_dot) and packet.crit_chance > 0.0 and randf() < clampf(packet.crit_chance, 0.0, 1.0)
	result.was_crit = is_crit
	var crit_mult: float = maxf(1.0, packet.crit_multiplier) if is_crit else 1.0
	var taken_mult: float = maxf(0.1, target_damage_taken_mult)

	var total: int = 0
	var dominant_dmg: int = 0
	var dominant_elem: ElementType.Element = packet.primary_element
	var had_any_input: bool = false
	var all_immune: bool = true

	if packet.physical_damage > 0:
		had_any_input = true
		var raw_phys: float = float(packet.physical_damage) * crit_mult * taken_mult
		var phys_resist: float = clampf(float(target_resistances.get(ElementType.Element.PHYSICAL, 0.0)), -1.0, 1.0)
		if phys_resist >= 1.0:
			result.breakdown[ElementType.Element.PHYSICAL] = 0
		else:
			all_immune = false
			var eff_def: int = maxi(0, int(roundf(float(maxi(0, target_defense)) * (1.0 - clampf(packet.armor_shred_pct, 0.0, 1.0)))))
			var mitigated: int = maxi(1, int(roundf(raw_phys)) - eff_def)
			if phys_resist != 0.0:
				mitigated = maxi(1, int(roundf(float(mitigated) * (1.0 - phys_resist))))
			result.breakdown[ElementType.Element.PHYSICAL] = mitigated
			total += mitigated
			if mitigated >= dominant_dmg:
				dominant_dmg = mitigated
				dominant_elem = ElementType.Element.PHYSICAL

	for elem_key in packet.elemental_damage.keys():
		var raw_amount: int = int(packet.elemental_damage[elem_key])
		if raw_amount <= 0:
			continue
		had_any_input = true
		var element: ElementType.Element = elem_key as ElementType.Element
		var resist: float = clampf(float(target_resistances.get(element, 0.0)), -1.0, 1.0)
		if resist >= 1.0:
			result.breakdown[element] = 0
			continue
		all_immune = false
		var scaled: float = float(raw_amount) * crit_mult * taken_mult * (1.0 - resist)
		var final_elem: int = maxi(1, int(roundf(scaled)))
		result.breakdown[element] = final_elem
		total += final_elem
		if final_elem > dominant_dmg or (packet.physical_damage <= 0 and dominant_dmg == 0):
			dominant_dmg = final_elem
			dominant_elem = element

	result.total_damage = total
	result.primary_element = dominant_elem

	if had_any_input and all_immune:
		result.effectiveness = DamageResult.Effectiveness.IMMUNE
	else:
		var dom_resist: float = float(target_resistances.get(dominant_elem, 0.0))
		if dom_resist <= -0.15:
			result.effectiveness = DamageResult.Effectiveness.WEAK
		elif dom_resist >= 0.15:
			result.effectiveness = DamageResult.Effectiveness.RESISTED
		else:
			result.effectiveness = DamageResult.Effectiveness.NEUTRAL

	if not packet.is_dot and total > 0:
		for proc in packet.status_procs:
			if proc == null or proc.status_type == StatusProcData.StatusType.NONE:
				continue
			if proc.status_type in target_immunities:
				continue
			var elem_for_status: ElementType.Element = StatusProcData.get_element_for_status(proc.status_type)
			var elem_resist: float = clampf(float(target_resistances.get(elem_for_status, 0.0)), -1.0, 1.0)
			if elem_resist >= 1.0:
				continue
			var effective_chance: float = clampf(proc.chance * (1.0 - elem_resist * 0.5), 0.0, 1.0)
			if randf() < effective_chance:
				result.applied_statuses.append(proc)

	return result
