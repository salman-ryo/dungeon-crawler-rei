extends Node
class_name PlayerSkills
## Manages learned skill ranks, 4-slot active hotbar assignment, cooldowns, and passive modifiers.

const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillDatabase = preload("res://scripts/skills/skill_database.gd")
const PlayerProgression = preload("res://scripts/player/player_progression.gd")
const StatsComponent = preload("res://scripts/components/stats_component.gd")
const StatModifier = preload("res://scripts/components/stat_modifier.gd")

const SLOT_COUNT: int = 4
const SLOT_KEYS: Array[String] = ["R", "E", "Q", "F"]

signal skills_changed
signal slots_changed
signal cooldowns_updated
signal skill_cast(slot_index: int, skill_id: StringName, rank: int)

var unlocked_ranks: Dictionary = {}
var assigned_slots: Array[StringName] = [&"", &"", &"", &""]

var _cooldowns: Dictionary = {}
var _player: Node = null
var _progression: PlayerProgression = null
var _stats: StatsComponent = null
var _initialized: bool = false


func setup(player_node: Node, progression_node: PlayerProgression, stats_node: StatsComponent) -> void:
	_player = player_node
	_progression = progression_node
	_stats = stats_node

	if not _initialized:
		_initialized = true
		unlocked_ranks[&"dash"] = 1
		assigned_slots = [&"dash", &"", &"", &""]

	_sync_passive_modifiers()
	skills_changed.emit()
	slots_changed.emit()


func update_cooldowns(delta: float) -> void:
	if _cooldowns.is_empty():
		return

	var changed: bool = false
	var finished: Array[StringName] = []
	for skill_id in _cooldowns.keys():
		var rem: float = float(_cooldowns[skill_id]) - delta
		if rem <= 0.0:
			finished.append(skill_id)
		else:
			_cooldowns[skill_id] = rem
		changed = true

	for skill_id in finished:
		_cooldowns.erase(skill_id)

	if changed:
		cooldowns_updated.emit()


func get_rank(skill_id: StringName) -> int:
	return int(unlocked_ranks.get(skill_id, 0))


func is_unlocked(skill_id: StringName) -> bool:
	return get_rank(skill_id) > 0


func get_slot_skill(slot_index: int) -> StringName:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return &""
	return assigned_slots[slot_index]


func get_slot_for_skill(skill_id: StringName) -> int:
	for i in range(SLOT_COUNT):
		if assigned_slots[i] == skill_id:
			return i
	return -1


func get_cooldown_remaining(skill_id: StringName) -> float:
	return maxf(0.0, float(_cooldowns.get(skill_id, 0.0)))


func get_effective_cooldown(skill_id: StringName) -> float:
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null:
		return 0.0
	var rank: int = maxi(1, get_rank(skill_id))
	var base_cd: float = skill.get_cooldown(rank)
	var cdr: float = clampf(get_cooldown_reduction(), 0.0, 0.6)
	return maxf(0.1, base_cd * (1.0 - cdr))


func get_cooldown_reduction() -> float:
	var fleet_rank: int = get_rank(&"fleet_foot")
	return float(fleet_rank) * 0.10


func get_max_mp_bonus() -> int:
	var mana_rank: int = get_rank(&"mana_flow")
	match mana_rank:
		1:
			return 15
		2:
			return 30
		3:
			return 50
	return 0


func get_mp_regen_per_second() -> float:
	var mana_rank: int = get_rank(&"mana_flow")
	match mana_rank:
		1:
			return 1.5
		2:
			return 3.0
		3:
			return 5.0
	return 0.5


func can_learn_skill(skill_id: StringName) -> Dictionary:
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null:
		return {"ok": false, "reason": "Unknown skill."}

	var current_rank: int = get_rank(skill_id)
	if current_rank >= skill.max_rank:
		return {"ok": false, "reason": "Max rank reached."}

	if not is_instance_valid(_progression):
		return {"ok": false, "reason": "No progression."}

	if _progression.level < skill.required_level:
		return {"ok": false, "reason": "Requires LV %d." % skill.required_level}

	if skill.prerequisite_id != &"":
		var pre_rank: int = get_rank(skill.prerequisite_id)
		if pre_rank < skill.prerequisite_rank:
			var pre_skill: SkillData = SkillDatabase.get_skill(skill.prerequisite_id)
			var pre_name: String = pre_skill.display_name if pre_skill != null else String(skill.prerequisite_id)
			return {"ok": false, "reason": "Requires %s R%d." % [pre_name, skill.prerequisite_rank]}

	if _progression.skill_points <= 0:
		return {"ok": false, "reason": "Need 1 SP."}

	return {"ok": true, "reason": "Learn / Upgrade (1 SP)"}


func learn_skill(skill_id: StringName) -> bool:
	var check: Dictionary = can_learn_skill(skill_id)
	if not bool(check.get("ok", false)):
		return false

	if not _progression.spend_skill_point(1):
		return false

	var new_rank: int = get_rank(skill_id) + 1
	unlocked_ranks[skill_id] = new_rank

	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill != null and skill.kind == SkillData.SkillKind.ACTIVE and get_slot_for_skill(skill_id) == -1:
		for i in range(SLOT_COUNT):
			if assigned_slots[i] == &"":
				assigned_slots[i] = skill_id
				slots_changed.emit()
				break

	_sync_passive_modifiers()
	skills_changed.emit()
	return true


func assign_slot(slot_index: int, skill_id: StringName) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false

	if skill_id == &"":
		assigned_slots[slot_index] = &""
		slots_changed.emit()
		return true

	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null or skill.kind != SkillData.SkillKind.ACTIVE or not is_unlocked(skill_id):
		return false

	var existing_slot: int = get_slot_for_skill(skill_id)
	if existing_slot == slot_index:
		return true

	if existing_slot != -1:
		assigned_slots[existing_slot] = assigned_slots[slot_index]

	assigned_slots[slot_index] = skill_id
	slots_changed.emit()
	return true


func can_cast_slot(slot_index: int) -> bool:
	var skill_id: StringName = get_slot_skill(slot_index)
	if skill_id == &"":
		return false
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null or skill.kind != SkillData.SkillKind.ACTIVE:
		return false
	if get_cooldown_remaining(skill_id) > 0.0:
		return false
	if is_instance_valid(_player) and _player.has_method("has_mp"):
		if not _player.has_mp(skill.mp_cost):
			return false
	return true


func try_cast_slot(slot_index: int) -> bool:
	if not can_cast_slot(slot_index):
		return false

	var skill_id: StringName = get_slot_skill(slot_index)
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	var rank: int = get_rank(skill_id)

	if is_instance_valid(_player) and _player.has_method("execute_skill"):
		var executed: bool = _player.execute_skill(skill_id, rank)
		if not executed:
			return false

	if skill.mp_cost > 0 and is_instance_valid(_player) and _player.has_method("spend_mp"):
		_player.spend_mp(skill.mp_cost)

	var cd: float = get_effective_cooldown(skill_id)
	if cd > 0.0:
		_cooldowns[skill_id] = cd
		cooldowns_updated.emit()

	skill_cast.emit(slot_index, skill_id, rank)
	return true


func _sync_passive_modifiers() -> void:
	if not is_instance_valid(_stats):
		return

	var mods: Array[StatModifier] = []

	var fleet_rank: int = get_rank(&"fleet_foot")
	if fleet_rank > 0:
		mods.append(_make_mod(StatModifier.Stat.MOVE_SPEED, StatModifier.Op.FLAT, float(fleet_rank) * 8.0))

	var weapon_rank: int = get_rank(&"weapon_mastery")
	if weapon_rank > 0:
		var atk_bonus: float = 3.0 if weapon_rank == 1 else (6.0 if weapon_rank == 2 else 10.0)
		mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, atk_bonus))
		mods.append(_make_mod(StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.PERCENT, float(weapon_rank) * 0.05))

	var shadow_rank: int = get_rank(&"shadow_step")
	if shadow_rank > 0:
		var crit_bonus: float = 0.03 if shadow_rank == 1 else (0.06 if shadow_rank == 2 else 0.10)
		mods.append(_make_mod(StatModifier.Stat.MOVE_SPEED, StatModifier.Op.FLAT, float(shadow_rank) * 10.0))
		mods.append(_make_mod(StatModifier.Stat.CRIT_CHANCE, StatModifier.Op.FLAT, crit_bonus))

	var cry_rank: int = get_rank(&"battle_cry")
	if cry_rank > 0:
		var cry_atk: float = 5.0 if cry_rank == 1 else (10.0 if cry_rank == 2 else 16.0)
		mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, cry_atk))
		mods.append(_make_mod(StatModifier.Stat.DEFENSE, StatModifier.Op.FLAT, float(cry_rank)))

	var iron_rank: int = get_rank(&"iron_will")
	if iron_rank > 0:
		var hp_bonus: float = 20.0 if iron_rank == 1 else (40.0 if iron_rank == 2 else 70.0)
		mods.append(_make_mod(StatModifier.Stat.MAX_HP, StatModifier.Op.FLAT, hp_bonus))
		mods.append(_make_mod(StatModifier.Stat.DEFENSE, StatModifier.Op.FLAT, float(iron_rank) * 2.0))

	_stats.set_modifiers(&"skills", mods)


func _make_mod(stat: StatModifier.Stat, op: StatModifier.Op, value: float) -> StatModifier:
	var mod := StatModifier.new()
	mod.stat = stat
	mod.op = op
	mod.value = value
	return mod
