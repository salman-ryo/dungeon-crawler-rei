extends RefCounted
class_name DamageResult
## Output returned by DamageResolver and take_damage_packet() for VFX, UI, and logging.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")

enum Effectiveness {
	NEUTRAL,
	WEAK,
	RESISTED,
	IMMUNE,
}

var total_damage: int = 0
var breakdown: Dictionary = {} # ElementType.Element -> int
var primary_element: ElementType.Element = ElementType.Element.PHYSICAL
var was_crit: bool = false
var effectiveness: Effectiveness = Effectiveness.NEUTRAL
var applied_statuses: Array[StatusProcData] = []
var target_killed: bool = false
