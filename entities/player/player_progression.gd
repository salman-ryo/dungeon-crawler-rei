extends Node
class_name PlayerProgression
## Manages player level, EXP, skill points (for future skill tree), attribute points, and core RPG attributes.

const StatsComponent = preload("res://components/stats_component.gd")
const StatModifier = preload("res://components/stat_modifier.gd")

enum Attribute {
	STR,
	AGI,
	VIT,
	INT,
}

signal exp_changed(current_exp: int, exp_to_next: int)
signal level_up(new_level: int, skill_points_gained: int, attribute_points_gained: int)
signal skill_points_changed(points: int)
signal attribute_points_changed(points: int)
signal attributes_changed
signal gold_changed(gold: int)

@export var starting_level: int = 1
@export var starting_skill_points: int = 1
@export var starting_attribute_points: int = 0
@export var skill_points_per_level: int = 1
@export var attribute_points_per_level: int = 5
@export var base_exp_to_level: int = 50

@export_group("Starting Attributes")
@export var starting_strength: int = 5
@export var starting_agility: int = 5
@export var starting_vitality: int = 5
@export var starting_intelligence: int = 5

@export_group("Per-Level Innate Growth")
@export var level_hp_growth: int = 10
@export var level_mp_growth: int = 4
@export var level_atk_growth: int = 1

var level: int = 1
var current_exp: int = 0
var exp_to_next_level: int = 50
var skill_points: int = 1
var attribute_points: int = 0
var gold: int = 0

var strength: int = 5
var agility: int = 5
var vitality: int = 5
var intelligence: int = 5
var external_all_attr_bonus: int = 0

var _stats: StatsComponent = null
var _initialized: bool = false


func setup(stats_component: StatsComponent) -> void:
	_stats = stats_component
	if not _initialized:
		_initialized = true
		level = maxi(1, starting_level)
		current_exp = 0
		exp_to_next_level = _calc_exp_for_level(level)
		skill_points = maxi(0, starting_skill_points)
		attribute_points = maxi(0, starting_attribute_points)
		strength = maxi(1, starting_strength)
		agility = maxi(1, starting_agility)
		vitality = maxi(1, starting_vitality)
		intelligence = maxi(1, starting_intelligence)
	_sync_stats()
	exp_changed.emit(current_exp, exp_to_next_level)
	skill_points_changed.emit(skill_points)
	attribute_points_changed.emit(attribute_points)
	attributes_changed.emit()
	gold_changed.emit(gold)


func gain_exp(amount: int) -> void:
	if amount <= 0:
		return

	current_exp += amount
	var leveled: bool = false
	while current_exp >= exp_to_next_level:
		current_exp -= exp_to_next_level
		level += 1
		exp_to_next_level = _calc_exp_for_level(level)
		skill_points += skill_points_per_level
		attribute_points += attribute_points_per_level
		leveled = true
		level_up.emit(level, skill_points_per_level, attribute_points_per_level)
		skill_points_changed.emit(skill_points)
		attribute_points_changed.emit(attribute_points)

	if leveled:
		_sync_stats()

	exp_changed.emit(current_exp, exp_to_next_level)


func allocate_attribute(attr: Attribute) -> bool:
	if attribute_points <= 0:
		return false

	attribute_points -= 1
	match attr:
		Attribute.STR:
			strength += 1
		Attribute.AGI:
			agility += 1
		Attribute.VIT:
			vitality += 1
		Attribute.INT:
			intelligence += 1

	_sync_stats()
	attribute_points_changed.emit(attribute_points)
	attributes_changed.emit()
	return true


func spend_skill_point(amount: int = 1) -> bool:
	if amount <= 0 or skill_points < amount:
		return false
	skill_points -= amount
	skill_points_changed.emit(skill_points)
	return true


func add_skill_points(amount: int) -> void:
	if amount <= 0:
		return
	skill_points += amount
	skill_points_changed.emit(skill_points)


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int, play_sfx: bool = true) -> bool:
	if amount <= 0 or gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	if play_sfx:
		var am := get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("play_sfx"):
			am.play_sfx(&"gold_spend")
	return true


func set_external_attribute_bonus(bonus: int) -> void:
	var clamped: int = maxi(0, bonus)
	if external_all_attr_bonus == clamped:
		return
	external_all_attr_bonus = clamped
	_sync_stats()
	attributes_changed.emit()


func get_attribute(attr: Attribute) -> int:
	match attr:
		Attribute.STR:
			return strength + external_all_attr_bonus
		Attribute.AGI:
			return agility + external_all_attr_bonus
		Attribute.VIT:
			return vitality + external_all_attr_bonus
		Attribute.INT:
			return intelligence + external_all_attr_bonus
	return 0


static func get_attribute_label(attr: Attribute) -> String:
	match attr:
		Attribute.STR:
			return "STR"
		Attribute.AGI:
			return "AGI"
		Attribute.VIT:
			return "VIT"
		Attribute.INT:
			return "INT"
	return ""


static func get_attribute_hint(attr: Attribute) -> String:
	match attr:
		Attribute.STR:
			return "+2 ATK, +2 WT"
		Attribute.AGI:
			return "+3 SPD, +2% ASPD, +1% CRIT"
		Attribute.VIT:
			return "+15 Max HP, +1 DEF"
		Attribute.INT:
			return "+6 Max MP, +1% CRIT, +Skill DMG"
	return ""


func _calc_exp_for_level(lv: int) -> int:
	return maxi(10, base_exp_to_level * lv)


func _sync_stats() -> void:
	if not is_instance_valid(_stats):
		return

	var mods: Array[StatModifier] = []
	var lv_bonus: int = maxi(0, level - 1)
	if lv_bonus > 0:
		if level_hp_growth > 0:
			mods.append(_make_mod(StatModifier.Stat.MAX_HP, StatModifier.Op.FLAT, float(lv_bonus * level_hp_growth)))
		if level_mp_growth > 0:
			mods.append(_make_mod(StatModifier.Stat.MAX_MP, StatModifier.Op.FLAT, float(lv_bonus * level_mp_growth)))
		if level_atk_growth > 0:
			mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, float(lv_bonus * level_atk_growth)))

	var eff_str: int = strength + external_all_attr_bonus
	var eff_agi: int = agility + external_all_attr_bonus
	var eff_vit: int = vitality + external_all_attr_bonus
	var eff_int: int = intelligence + external_all_attr_bonus

	if eff_str > 0:
		mods.append(_make_mod(StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, float(eff_str) * 2.0))
		mods.append(_make_mod(StatModifier.Stat.MAX_WEIGHT, StatModifier.Op.FLAT, float(eff_str) * 2.0))
	if eff_agi > 0:
		mods.append(_make_mod(StatModifier.Stat.MOVE_SPEED, StatModifier.Op.FLAT, float(eff_agi) * 3.0))
		mods.append(_make_mod(StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.PERCENT, float(eff_agi) * 0.02))
		mods.append(_make_mod(StatModifier.Stat.CRIT_CHANCE, StatModifier.Op.FLAT, float(eff_agi) * 0.01))
	if eff_vit > 0:
		mods.append(_make_mod(StatModifier.Stat.MAX_HP, StatModifier.Op.FLAT, float(eff_vit) * 15.0))
		mods.append(_make_mod(StatModifier.Stat.DEFENSE, StatModifier.Op.FLAT, float(eff_vit)))
	if eff_int > 0:
		mods.append(_make_mod(StatModifier.Stat.MAX_MP, StatModifier.Op.FLAT, float(eff_int) * 6.0))
		mods.append(_make_mod(StatModifier.Stat.CRIT_CHANCE, StatModifier.Op.FLAT, float(eff_int) * 0.01))

	_stats.set_modifiers(&"attributes", mods)


func _make_mod(stat: StatModifier.Stat, op: StatModifier.Op, value: float) -> StatModifier:
	var mod := StatModifier.new()
	mod.stat = stat
	mod.op = op
	mod.value = value
	return mod


func export_save_data() -> Dictionary:
	return {
		"level": level,
		"current_exp": current_exp,
		"exp_to_next_level": exp_to_next_level,
		"skill_points": skill_points,
		"attribute_points": attribute_points,
		"gold": gold,
		"strength": strength,
		"agility": agility,
		"vitality": vitality,
		"intelligence": intelligence,
	}


func import_save_data(data: Dictionary) -> void:
	_initialized = true
	level = maxi(1, int(data.get("level", starting_level)))
	current_exp = maxi(0, int(data.get("current_exp", 0)))
	exp_to_next_level = maxi(10, int(data.get("exp_to_next_level", _calc_exp_for_level(level))))
	skill_points = maxi(0, int(data.get("skill_points", starting_skill_points)))
	attribute_points = maxi(0, int(data.get("attribute_points", starting_attribute_points)))
	gold = maxi(0, int(data.get("gold", 0)))
	strength = maxi(1, int(data.get("strength", starting_strength)))
	agility = maxi(1, int(data.get("agility", starting_agility)))
	vitality = maxi(1, int(data.get("vitality", starting_vitality)))
	intelligence = maxi(1, int(data.get("intelligence", starting_intelligence)))
	_sync_stats()
	exp_changed.emit(current_exp, exp_to_next_level)
	skill_points_changed.emit(skill_points)
	attribute_points_changed.emit(attribute_points)
	attributes_changed.emit()
	gold_changed.emit(gold)
