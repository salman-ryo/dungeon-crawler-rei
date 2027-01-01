extends RefCounted
class_name SlimeEncounterController
## Shared encounter coordinator for Crystallis and all 1->2->4->8 split slimes.
## Tracks collective HP across living slimes + unspawned split descendants and
## emits `encounter_cleared` only when the final Gen 3 normal slime is defeated.

signal collective_health_changed(current_hp: int, max_hp: int)
signal collective_armor_changed(current_armor: int, max_armor: int)
signal collective_armor_broken
signal wave_changed(alive_count: int, max_generation_seen: int)
signal encounter_cleared(final_slime: Node)

const COLLECTIVE_MAX_HP: int = 1118 # 450 + 2*120 + 4*55 + 8*26
const PENDING_DESCENDANT_HP: Dictionary = {
	0: 668, # 2*120 + 4*55 + 8*26
	1: 214, # 2*55 + 4*26
	2: 52,  # 2*26
	3: 0,
}

var active_slimes: Array[WeakRef] = []
var max_generation_seen: int = 0
var is_cleared: bool = false
var _last_reported_hp: int = COLLECTIVE_MAX_HP


func register_slime(slime: Node) -> void:
	if not is_instance_valid(slime):
		return
	for wr in active_slimes:
		if wr != null and wr.get_ref() == slime:
			return
	active_slimes.append(weakref(slime))
	var gen: int = int(slime.get("split_generation")) if "split_generation" in slime else 0
	max_generation_seen = maxi(max_generation_seen, gen)
	_prune_invalid()
	wave_changed.emit(active_slimes.size(), max_generation_seen)
	emit_collective_health()


func unregister_for_split(slime: Node) -> void:
	_remove_slime(slime)
	_prune_invalid()
	wave_changed.emit(active_slimes.size(), max_generation_seen)
	emit_collective_health()


## Called when a slime dies and will NOT split further (Gen 3), or if an unexpected death occurs.
## Returns true if this was the final living slime of the entire encounter.
func on_slime_killed(slime: Node, emit_clear_now: bool = true) -> bool:
	_remove_slime(slime)
	_prune_invalid()
	wave_changed.emit(active_slimes.size(), max_generation_seen)
	emit_collective_health()
	if active_slimes.is_empty() and not is_cleared:
		is_cleared = true
		if emit_clear_now:
			encounter_cleared.emit(slime)
		return true
	return false


func finalize_encounter_clear(final_slime: Node) -> void:
	is_cleared = true
	encounter_cleared.emit(final_slime)


func get_alive_count() -> int:
	_prune_invalid()
	return active_slimes.size()


func get_collective_current_hp() -> int:
	if is_cleared:
		return 0
	_prune_invalid()
	var total: int = 0
	for wr in active_slimes:
		var s := wr.get_ref() as Node
		if not is_instance_valid(s):
			continue
		if bool(s.get("_is_dead")):
			continue
		var cur: int = maxi(0, int(s.get("hp")))
		var gen: int = clampi(int(s.get("split_generation")), 0, 3)
		total += cur + int(PENDING_DESCENDANT_HP.get(gen, 0))
	return clampi(total, 0, COLLECTIVE_MAX_HP)


func emit_collective_health() -> void:
	var cur: int = get_collective_current_hp()
	_last_reported_hp = cur
	collective_health_changed.emit(cur, COLLECTIVE_MAX_HP)


func report_boss_armor(current_armor: int, max_armor: int) -> void:
	collective_armor_changed.emit(current_armor, max_armor)


func report_boss_armor_broken() -> void:
	collective_armor_broken.emit()


func _remove_slime(slime: Node) -> void:
	var kept: Array[WeakRef] = []
	for wr in active_slimes:
		if wr == null:
			continue
		var ref := wr.get_ref() as Node
		if is_instance_valid(ref) and ref != slime:
			kept.append(wr)
	active_slimes = kept


func _prune_invalid() -> void:
	var kept: Array[WeakRef] = []
	for wr in active_slimes:
		if wr == null:
			continue
		var ref := wr.get_ref() as Node
		if is_instance_valid(ref) and not bool(ref.get("_is_dead")):
			kept.append(wr)
	active_slimes = kept
