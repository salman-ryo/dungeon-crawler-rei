extends Node
class_name StatusEffectComponent
## Reusable component managing elemental status effects (Burn, Chill, Freeze, Shock, Poison, Arcane Mark).

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const DamageResult = preload("res://scripts/combat/damage_result.gd")

signal status_applied(status_type: StatusProcData.StatusType, stacks: int, duration: float)
signal status_removed(status_type: StatusProcData.StatusType)
signal dot_ticked(status_type: StatusProcData.StatusType, damage: int)
signal arcane_mark_detonated(bonus_damage: int)

const TICK_INTERVAL_BURN: float = 0.5
const TICK_INTERVAL_POISON: float = 0.75

class ActiveStatus:
	var type: StatusProcData.StatusType
	var remaining: float
	var duration: float
	var potency: float
	var stacks: int = 1
	var tick_accum: float = 0.0

	func _init(p_type: StatusProcData.StatusType, p_dur: float, p_potency: float) -> void:
		type = p_type
		duration = maxf(0.1, p_dur)
		remaining = duration
		potency = p_potency

var _statuses: Dictionary = {} # StatusProcData.StatusType -> ActiveStatus
var _owner_node: Node = null


func setup(owner_node: Node) -> void:
	_owner_node = owner_node


func _process(delta: float) -> void:
	if _statuses.is_empty():
		return

	var to_remove: Array[StatusProcData.StatusType] = []
	for key in _statuses.keys():
		var status: ActiveStatus = _statuses[key]
		status.remaining -= delta

		if status.type == StatusProcData.StatusType.BURN:
			status.tick_accum += delta
			while status.tick_accum >= TICK_INTERVAL_BURN and status.remaining > -0.05:
				status.tick_accum -= TICK_INTERVAL_BURN
				_apply_dot(ElementType.Element.FIRE, StatusProcData.StatusType.BURN, int(roundf(status.potency * float(status.stacks))))
		elif status.type == StatusProcData.StatusType.POISON:
			status.tick_accum += delta
			while status.tick_accum >= TICK_INTERVAL_POISON and status.remaining > -0.05:
				status.tick_accum -= TICK_INTERVAL_POISON
				_apply_dot(ElementType.Element.POISON, StatusProcData.StatusType.POISON, int(roundf(status.potency * float(status.stacks))))

		if status.remaining <= 0.0:
			to_remove.append(key)

	for key in to_remove:
		_statuses.erase(key)
		status_removed.emit(key)


func apply_proc(proc: StatusProcData, immunities: Array[StatusProcData.StatusType] = []) -> void:
	if proc == null or proc.status_type == StatusProcData.StatusType.NONE:
		return
	if proc.status_type in immunities:
		if proc.status_type == StatusProcData.StatusType.FREEZE and not (StatusProcData.StatusType.CHILL in immunities):
			apply_status(StatusProcData.StatusType.CHILL, proc.duration, 0.5)
		return
	apply_status(proc.status_type, proc.duration, proc.potency)


func apply_status(p_type: StatusProcData.StatusType, duration: float, potency: float = 4.0) -> void:
	if p_type == StatusProcData.StatusType.NONE:
		return

	if _statuses.has(p_type):
		var existing: ActiveStatus = _statuses[p_type]
		existing.duration = maxf(existing.duration, duration)
		existing.remaining = maxf(existing.remaining, duration)
		existing.potency = maxf(existing.potency, potency)
		var max_stacks: int = _get_max_stacks(p_type)
		if existing.stacks < max_stacks:
			existing.stacks += 1
		status_applied.emit(p_type, existing.stacks, existing.remaining)
		return

	var created := ActiveStatus.new(p_type, duration, potency)
	_statuses[p_type] = created
	status_applied.emit(p_type, created.stacks, created.remaining)


func try_detonate_arcane_mark(is_skill_or_finisher: bool) -> int:
	if not is_skill_or_finisher or not _statuses.has(StatusProcData.StatusType.ARCANE_MARK):
		return 0
	var mark: ActiveStatus = _statuses[StatusProcData.StatusType.ARCANE_MARK]
	var bonus: int = maxi(4, int(roundf(mark.potency * float(mark.stacks))))
	_statuses.erase(StatusProcData.StatusType.ARCANE_MARK)
	status_removed.emit(StatusProcData.StatusType.ARCANE_MARK)
	arcane_mark_detonated.emit(bonus)
	return bonus


func has_status(p_type: StatusProcData.StatusType) -> bool:
	return _statuses.has(p_type)


func get_active_types() -> Array[StatusProcData.StatusType]:
	var out: Array[StatusProcData.StatusType] = []
	for key in _statuses.keys():
		out.append(key as StatusProcData.StatusType)
	return out


func is_stunned() -> bool:
	return _statuses.has(StatusProcData.StatusType.FREEZE)


func get_move_speed_multiplier() -> float:
	if is_stunned():
		return 0.0
	if _statuses.has(StatusProcData.StatusType.CHILL):
		var chill: ActiveStatus = _statuses[StatusProcData.StatusType.CHILL]
		var slow_amount: float = clampf(chill.potency if chill.potency > 0.0 and chill.potency < 1.0 else 0.35, 0.1, 0.85)
		return clampf(1.0 - slow_amount, 0.15, 1.0)
	return 1.0


func get_attack_speed_multiplier() -> float:
	if is_stunned():
		return 0.0
	if _statuses.has(StatusProcData.StatusType.CHILL):
		return 0.7
	return 1.0


func get_damage_taken_multiplier() -> float:
	if _statuses.has(StatusProcData.StatusType.SHOCK):
		var shock: ActiveStatus = _statuses[StatusProcData.StatusType.SHOCK]
		var amp: float = shock.potency if shock.potency > 0.0 and shock.potency < 1.0 else 0.15
		return 1.0 + amp
	return 1.0


func get_active_tint(base_color: Color = Color.WHITE) -> Color:
	if _statuses.has(StatusProcData.StatusType.FREEZE):
		return base_color * Color(0.55, 0.92, 1.35, 1.0)
	if _statuses.has(StatusProcData.StatusType.CHILL):
		return base_color * Color(0.72, 0.95, 1.25, 1.0)
	if _statuses.has(StatusProcData.StatusType.POISON):
		return base_color * Color(0.75, 1.2, 0.72, 1.0)
	if _statuses.has(StatusProcData.StatusType.BURN):
		return base_color * Color(1.25, 0.82, 0.68, 1.0)
	if _statuses.has(StatusProcData.StatusType.SHOCK):
		return base_color * Color(1.25, 1.2, 0.75, 1.0)
	if _statuses.has(StatusProcData.StatusType.ARCANE_MARK):
		return base_color * Color(1.12, 0.82, 1.25, 1.0)
	return base_color


func clear_all() -> void:
	if _statuses.is_empty():
		return
	var keys := _statuses.keys()
	_statuses.clear()
	for key in keys:
		status_removed.emit(key as StatusProcData.StatusType)


func _get_max_stacks(p_type: StatusProcData.StatusType) -> int:
	match p_type:
		StatusProcData.StatusType.BURN:
			return 3
		StatusProcData.StatusType.POISON:
			return 5
		StatusProcData.StatusType.ARCANE_MARK:
			return 2
	return 1


func _apply_dot(element: ElementType.Element, p_type: StatusProcData.StatusType, dmg: int) -> void:
	if not is_instance_valid(_owner_node) or dmg <= 0:
		return
	var packet := DamagePacket.create_elemental(element, dmg, Vector2.ZERO, 0.0, self, false)
	packet.is_dot = true
	packet.trigger_hit_stop = false
	if _owner_node.has_method("take_damage_packet"):
		var res: DamageResult = _owner_node.take_damage_packet(packet)
		if res != null and res.total_damage > 0:
			dot_ticked.emit(p_type, res.total_damage)
