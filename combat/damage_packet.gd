extends RefCounted
class_name DamagePacket
## Structured payload representing a single hit (melee, skill, projectile, or contact).

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")

var physical_damage: int = 0
var elemental_damage: Dictionary = {} # ElementType.Element -> int
var primary_element: ElementType.Element = ElementType.Element.PHYSICAL
var crit_chance: float = 0.0
var crit_multiplier: float = 1.5
var knockback_dir: Vector2 = Vector2.ZERO
var knockback_multiplier: float = 1.0
var status_procs: Array[StatusProcData] = []
var source: Node = null
var is_skill: bool = false
var is_dot: bool = false
var is_ranged: bool = false
var chain_depth: int = 0
var trigger_hit_stop: bool = true
var armor_pen: float = 0.0
var armor_damage_mult: float = 1.0
var stun_duration: float = 0.0
var hit_stop_duration: float = -1.0
var screen_shake_intensity: float = 0.0


static func create_physical(
	amount: int,
	p_knockback_dir: Vector2 = Vector2.ZERO,
	p_knockback_mult: float = 1.0,
	p_source: Node = null
) -> DamagePacket:
	var packet := new()
	packet.physical_damage = maxi(0, amount)
	packet.primary_element = ElementType.Element.PHYSICAL
	packet.knockback_dir = p_knockback_dir
	packet.knockback_multiplier = p_knockback_mult
	packet.source = p_source
	return packet


static func create_elemental(
	element: ElementType.Element,
	amount: int,
	p_knockback_dir: Vector2 = Vector2.ZERO,
	p_knockback_mult: float = 1.0,
	p_source: Node = null,
	p_is_skill: bool = false
) -> DamagePacket:
	var packet := new()
	if element == ElementType.Element.PHYSICAL:
		packet.physical_damage = maxi(0, amount)
	else:
		packet.elemental_damage[element] = maxi(0, amount)
	packet.primary_element = element
	packet.knockback_dir = p_knockback_dir
	packet.knockback_multiplier = p_knockback_mult
	packet.source = p_source
	packet.is_skill = p_is_skill
	return packet


func add_elemental(element: ElementType.Element, amount: int) -> void:
	if amount <= 0:
		return
	if element == ElementType.Element.PHYSICAL:
		physical_damage += amount
		return
	elemental_damage[element] = int(elemental_damage.get(element, 0)) + amount
	if physical_damage <= 0 and primary_element == ElementType.Element.PHYSICAL:
		primary_element = element


func add_proc(proc: StatusProcData) -> void:
	if proc != null and proc.status_type != StatusProcData.StatusType.NONE:
		status_procs.append(proc)


func get_total_raw_damage() -> int:
	var total: int = maxi(0, physical_damage)
	for val in elemental_damage.values():
		total += maxi(0, int(val))
	return total
