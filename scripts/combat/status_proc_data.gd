@tool
extends Resource
class_name StatusProcData
## Defines an on-hit status effect chance, potency, and duration.

const ElementType = preload("res://scripts/combat/element_type.gd")

enum StatusType {
	NONE,
	BURN,
	CHILL,
	FREEZE,
	SHOCK,
	POISON,
	ARCANE_MARK,
}

@export var status_type: StatusType = StatusType.NONE
@export_range(0.0, 1.0, 0.05) var chance: float = 0.25
@export var potency: float = 4.0
@export var duration: float = 3.0


static func create_proc(
	p_type: StatusType,
	p_chance: float = 0.25,
	p_potency: float = 4.0,
	p_duration: float = 3.0
) -> StatusProcData:
	var proc := new()
	proc.status_type = p_type
	proc.chance = clampf(p_chance, 0.0, 1.0)
	proc.potency = maxf(0.0, p_potency)
	proc.duration = maxf(0.1, p_duration)
	return proc


static func get_default_status_for_element(element: ElementType.Element) -> StatusType:
	match element:
		ElementType.Element.FIRE:
			return StatusType.BURN
		ElementType.Element.ICE:
			return StatusType.CHILL
		ElementType.Element.LIGHTNING:
			return StatusType.SHOCK
		ElementType.Element.POISON:
			return StatusType.POISON
		ElementType.Element.ARCANE:
			return StatusType.ARCANE_MARK
	return StatusType.NONE


static func get_element_for_status(p_type: StatusType) -> ElementType.Element:
	match p_type:
		StatusType.BURN:
			return ElementType.Element.FIRE
		StatusType.CHILL, StatusType.FREEZE:
			return ElementType.Element.ICE
		StatusType.SHOCK:
			return ElementType.Element.LIGHTNING
		StatusType.POISON:
			return ElementType.Element.POISON
		StatusType.ARCANE_MARK:
			return ElementType.Element.ARCANE
	return ElementType.Element.PHYSICAL


static func get_label(p_type: StatusType) -> String:
	match p_type:
		StatusType.BURN:
			return "Burn"
		StatusType.CHILL:
			return "Chill"
		StatusType.FREEZE:
			return "Freeze"
		StatusType.SHOCK:
			return "Shock"
		StatusType.POISON:
			return "Poison"
		StatusType.ARCANE_MARK:
			return "Arcane Mark"
	return ""
