@tool
extends Resource
class_name ElementalProfile
## Defines elemental resistances/weaknesses, status immunities, and innate attack element for an entity.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")

@export var profile_name: String = ""
## Resistance per ElementType.Element (-1.0 = +100% weakness, 0.0 = neutral, 0.5 = 50% resist, 1.0 = immune).
@export var resistances: Dictionary = {}
@export var status_immunities: Array[StatusProcData.StatusType] = []
@export var innate_attack_element: ElementType.Element = ElementType.Element.PHYSICAL
@export var innate_proc: StatusProcData = null


func get_resistance(element: ElementType.Element) -> float:
	return clampf(float(resistances.get(element, 0.0)), -1.0, 1.0)


func get_resistances_map() -> Dictionary:
	var out: Dictionary = {}
	for key in resistances.keys():
		out[key] = clampf(float(resistances[key]), -1.0, 1.0)
	return out


static func create_profile(
	p_name: String,
	p_resistances: Dictionary,
	p_element: ElementType.Element = ElementType.Element.PHYSICAL,
	p_proc: StatusProcData = null,
	p_immunities: Array[StatusProcData.StatusType] = []
) -> ElementalProfile:
	var profile := new()
	profile.profile_name = p_name
	profile.resistances = p_resistances.duplicate()
	profile.innate_attack_element = p_element
	profile.innate_proc = p_proc
	profile.status_immunities = p_immunities.duplicate()
	return profile
