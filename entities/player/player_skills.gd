extends Node
class_name PlayerSkills
## Manages learned skill ranks, 4-slot active hotbar assignment, cooldowns, and passive modifiers.

const SkillData = preload("res://skills/skill_data.gd")
const SkillDatabase = preload("res://skills/skill_database.gd")
const PlayerProgression = preload("res://entities/player/player_progression.gd")
const StatsComponent = preload("res://components/stats_component.gd")
const StatModifier = preload("res://components/stat_modifier.gd")

const SLOT_COUNT: int = 4
const SLOT_KEYS: Array[String] = ["1", "2", "3", "4"]

signal skills_changed
signal slots_changed
signal cooldowns_updated
signal skill_cast(slot_index: int, skill_id: StringName, rank: int)

var unlocked_ranks: Dictionary = {}
var assigned_slots: Array[StringName] = [&"", &"", &"", &""]
var active_set_skills: Array[StringName] = []

var _cooldowns: Dictionary = {}
var _active_buffs: Dictionary = {}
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
		var gate_dash: bool = _should_gate_initial_dash()
		if not gate_dash:
			unlocked_ranks[&"dash"] = 1
			assigned_slots = [&"dash", &"", &"", &""]

	var dev_node := get_node_or_null("/root/DevTools")
	if is_instance_valid(dev_node) and dev_node.has_signal(&"quest_gate_bypass_changed"):
		if not dev_node.quest_gate_bypass_changed.is_connected(_on_dev_bypass_changed):
			dev_node.quest_gate_bypass_changed.connect(_on_dev_bypass_changed)

	_scrub_non_active_slots()
	_sync_passive_modifiers()
	skills_changed.emit()
	slots_changed.emit()


func _should_gate_initial_dash() -> bool:
	var dev_node := get_node_or_null("/root/DevTools")
	if is_instance_valid(dev_node) and dev_node.has_method("should_bypass_quest_gates") and bool(dev_node.should_bypass_quest_gates()):
		return false
	var flags_node := get_node_or_null("/root/StoryFlags")
	if is_instance_valid(flags_node) and flags_node.has_method("has_flag"):
		if bool(flags_node.has_flag(&"opening_ambush_cleared")) or bool(flags_node.has_flag(&"dash_unlocked")) or bool(flags_node.has_flag(&"opening_tutorial_done")):
			return false
	return true


func _on_dev_bypass_changed(enabled: bool) -> void:
	if enabled and not is_unlocked(&"dash"):
		unlock_free_skill(&"dash", 1, true)


## Grants or upgrades a skill without consuming SP (used for story/tutorial unlocks).
func unlock_free_skill(skill_id: StringName, rank: int = 1, auto_assign: bool = true) -> bool:
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null:
		return false
	var target_rank: int = clampi(rank, 1, skill.max_rank)
	var current_rank: int = int(unlocked_ranks.get(skill_id, 0))
	if current_rank >= target_rank and (not auto_assign or get_slot_for_skill(skill_id) != -1):
		return false
	if current_rank < target_rank:
		unlocked_ranks[skill_id] = target_rank
	if auto_assign and (skill.kind == SkillData.SkillKind.ACTIVE or skill.kind == SkillData.SkillKind.SET_BONUS):
		if get_slot_for_skill(skill_id) == -1:
			for i in range(SLOT_COUNT):
				if assigned_slots[i] == &"":
					assigned_slots[i] = skill_id
					slots_changed.emit()
					break
	_sync_passive_modifiers()
	skills_changed.emit()
	return true


func update_cooldowns(delta: float) -> void:
	tick_buffs(delta)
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
	if skill_id in active_set_skills:
		return 1
	return int(unlocked_ranks.get(skill_id, 0))


func sync_set_bonuses(set_skills: Array[StringName]) -> void:
	if active_set_skills == set_skills:
		return
	active_set_skills = set_skills.duplicate()
	skills_changed.emit()


func is_weapon_requirement_met(skill_id: StringName) -> bool:
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	if skill == null:
		return true
	if not is_instance_valid(_player) or _player.get("equipment") == null:
		return true
	var eq = _player.equipment
	var wpn = eq.get_equipped_weapon()
	var has_shield: bool = eq.has_method("has_shield_equipped") and eq.has_shield_equipped()
	var is_dw: bool = is_unlocked(&"dual_wield") and eq.has_method("is_dual_wielding") and eq.is_dual_wielding()

	# Specific Arcuz 2 signature skill gates:
	if skill_id == &"sword_lunge":
		return wpn != null and wpn.weapon_type == 0 and has_shield # Sword + Shield
	if skill_id == &"axe_reaper":
		return wpn != null and wpn.weapon_type == 1 and has_shield # Axe + Shield
	if skill_id == &"backstab":
		return is_dw # Dual Wield exclusive

	if skill.required_weapon_type == SkillData.WeaponReq.ANY:
		return true
	match skill.required_weapon_type:
		SkillData.WeaponReq.SWORD:
			return wpn != null and (wpn.weapon_type == 0 or wpn.weapon_type == 5) # SWORD or GREATSWORD
		SkillData.WeaponReq.AXE:
			return wpn != null and wpn.weapon_type == 1 # WeaponData.WeaponType.AXE
		SkillData.WeaponReq.FALCHION:
			return wpn != null and wpn.weapon_type == 2 # WeaponData.WeaponType.FALCHION
		SkillData.WeaponReq.DUAL_WIELD:
			return is_dw
		SkillData.WeaponReq.SHIELD:
			return has_shield
	return true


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
	return 0.0


func get_max_mp_bonus() -> int:
	return 0


func get_hp_regen_per_second() -> float:
	var rank: int = get_rank(&"inner_strength")
	if rank <= 0:
		return 0.0
	return float(rank) * 0.8


func get_mp_regen_per_second() -> float:
	var rank: int = get_rank(&"inner_strength")
	return 0.5 + float(rank) * 1.2


func get_inventory_bonus_slots() -> int:
	var rank: int = get_rank(&"heroic_stamina")
	return rank * 4


func get_enlightenment_bonus() -> int:
	return get_rank(&"enlightenment") * 5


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

	var sp_cost: int = skill.get_sp_cost(current_rank + 1)
	if _progression.skill_points < sp_cost:
		return {"ok": false, "reason": "Need %d SP." % sp_cost, "sp_cost": sp_cost}

	return {"ok": true, "reason": "Learn / Upgrade (%d SP)" % sp_cost, "sp_cost": sp_cost}


func learn_skill(skill_id: StringName) -> bool:
	var check: Dictionary = can_learn_skill(skill_id)
	if not bool(check.get("ok", false)):
		return false

	var sp_cost: int = int(check.get("sp_cost", 1))
	if not _progression.spend_skill_point(sp_cost):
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
	if skill == null or (skill.kind != SkillData.SkillKind.ACTIVE and skill.kind != SkillData.SkillKind.SET_BONUS) or not is_unlocked(skill_id):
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
	if skill == null or (skill.kind != SkillData.SkillKind.ACTIVE and skill.kind != SkillData.SkillKind.SET_BONUS):
		return false
	if not is_weapon_requirement_met(skill_id):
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

	_finalize_skill_cast(slot_index, skill_id, skill, rank)
	return true


func try_cast_slot_at(slot_index: int, target_world_pos: Vector2) -> bool:
	if not can_cast_slot(slot_index):
		return false

	var skill_id: StringName = get_slot_skill(slot_index)
	var skill: SkillData = SkillDatabase.get_skill(skill_id)
	var rank: int = get_rank(skill_id)

	if is_instance_valid(_player) and _player.has_method("execute_skill_at"):
		var executed: bool = _player.execute_skill_at(skill_id, rank, target_world_pos)
		if not executed:
			return false
	elif is_instance_valid(_player) and _player.has_method("execute_skill"):
		var executed: bool = _player.execute_skill(skill_id, rank)
		if not executed:
			return false

	_finalize_skill_cast(slot_index, skill_id, skill, rank)
	return true


func _finalize_skill_cast(slot_index: int, skill_id: StringName, skill: SkillData, rank: int) -> void:
	if skill.mp_cost > 0 and is_instance_valid(_player) and _player.has_method("spend_mp"):
		_player.spend_mp(skill.mp_cost)

	var cd: float = get_effective_cooldown(skill_id)
	if cd > 0.0:
		_cooldowns[skill_id] = cd
		cooldowns_updated.emit()

	skill_cast.emit(slot_index, skill_id, rank)


func apply_buff(buff_id: StringName, duration: float, data: Dictionary = {}) -> void:
	_active_buffs[buff_id] = {
		"remaining": maxf(0.05, duration),
		"data": data,
	}
	_sync_buff_modifiers()


func remove_buff(buff_id: StringName) -> void:
	if _active_buffs.erase(buff_id):
		_sync_buff_modifiers()


func has_buff(buff_id: StringName) -> bool:
	return _active_buffs.has(buff_id)


func get_buff_data(buff_id: StringName) -> Dictionary:
	var entry: Dictionary = _active_buffs.get(buff_id, {})
	return entry.get("data", {})


func tick_buffs(delta: float) -> void:
	if _active_buffs.is_empty():
		return
	var expired: Array[StringName] = []
	for buff_id in _active_buffs.keys():
		var entry: Dictionary = _active_buffs[buff_id]
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		if rem <= 0.0:
			expired.append(buff_id)
		else:
			entry["remaining"] = rem
	if not expired.is_empty():
		for buff_id in expired:
			_active_buffs.erase(buff_id)
		_sync_buff_modifiers()


func _sync_buff_modifiers() -> void:
	if not is_instance_valid(_stats):
		return
	var mods: Array[StatModifier] = []

	if _active_buffs.has(&"sprint"):
		var d: Dictionary = get_buff_data(&"sprint")
		mods.append(_make_mod(StatModifier.Stat.MOVE_SPEED, StatModifier.Op.PERCENT, float(d.get("move_pct", 0.25))))
		mods.append(_make_mod(StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.PERCENT, float(d.get("aspd_pct", 0.15))))

	if _active_buffs.has(&"battle_frenzy"):
		var d: Dictionary = get_buff_data(&"battle_frenzy")
		mods.append(_make_mod(StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.PERCENT, float(d.get("aspd_pct", 0.25))))
		mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.PERCENT, float(d.get("atk_pct", 0.20))))

	if _active_buffs.has(&"berserk"):
		var d: Dictionary = get_buff_data(&"berserk")
		mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.PERCENT, float(d.get("atk_pct", 1.0))))
		mods.append(_make_mod(StatModifier.Stat.DEFENSE, StatModifier.Op.PERCENT, float(d.get("def_pct", -0.50))))

	_stats.set_modifiers(&"skill_buffs", mods)


func _sync_passive_modifiers() -> void:
	if is_instance_valid(_progression) and _progression.has_method("set_external_attribute_bonus"):
		_progression.set_external_attribute_bonus(get_enlightenment_bonus())

	if not is_instance_valid(_stats):
		return

	var mods: Array[StatModifier] = []

	var dw_rank: int = get_rank(&"dual_wield")
	if dw_rank > 0:
		mods.append(_make_mod(StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.PERCENT, 0.10 + float(dw_rank - 1) * 0.05))
		mods.append(_make_mod(StatModifier.Stat.DEFENSE, StatModifier.Op.PERCENT, -0.15))

	_stats.set_modifiers(&"skills", mods)


func _make_mod(stat: StatModifier.Stat, op: StatModifier.Op, value: float) -> StatModifier:
	var mod := StatModifier.new()
	mod.stat = stat
	mod.op = op
	mod.value = value
	return mod


func export_save_data() -> Dictionary:
	var ranks_out: Dictionary = {}
	for k in unlocked_ranks.keys():
		var r: int = int(unlocked_ranks[k])
		if r > 0:
			ranks_out[String(k)] = r
	var slots_out: Array[String] = []
	for s in assigned_slots:
		slots_out.append(String(s))
	return {
		"unlocked_ranks": ranks_out,
		"assigned_slots": slots_out,
	}


func import_save_data(data: Dictionary) -> void:
	_initialized = true
	unlocked_ranks.clear()
	var saved_ranks: Dictionary = data.get("unlocked_ranks", {})
	for k in saved_ranks.keys():
		unlocked_ranks[StringName(String(k))] = int(saved_ranks[k])
	if unlocked_ranks.is_empty() and not _should_gate_initial_dash():
		unlocked_ranks[&"dash"] = 1

	var saved_slots: Array = data.get("assigned_slots", [])
	assigned_slots = [&"", &"", &"", &""]
	for i in range(mini(SLOT_COUNT, saved_slots.size())):
		assigned_slots[i] = StringName(String(saved_slots[i]))
	_scrub_non_active_slots()


func _scrub_non_active_slots() -> void:
	for i in range(SLOT_COUNT):
		var sid: StringName = assigned_slots[i]
		if sid == &"":
			continue
		var sk: SkillData = SkillDatabase.get_skill(sid)
		if sk == null or (sk.kind != SkillData.SkillKind.ACTIVE and sk.kind != SkillData.SkillKind.SET_BONUS):
			assigned_slots[i] = &""

	_cooldowns.clear()
	_active_buffs.clear()
	_sync_buff_modifiers()
	_sync_passive_modifiers()
	skills_changed.emit()
	slots_changed.emit()
	cooldowns_updated.emit()
