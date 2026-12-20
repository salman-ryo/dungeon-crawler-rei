extends Node
class_name StatsComponent
## Manages base attributes and source-keyed modifiers to compute effective stats.

const StatModifier = preload("res://components/stat_modifier.gd")
const ElementType = preload("res://combat/element_type.gd")

signal stats_changed
signal max_hp_changed(new_max_hp: int, old_max_hp: int)
signal max_mp_changed(new_max_mp: int, old_max_mp: int)

@export var base_max_hp: int = 25
@export var base_max_mp: int = 20
@export var base_attack_damage: int = 0
@export var base_move_speed: float = 120.0
@export var base_defense: int = 0
@export var base_attack_speed: float = 0.90
@export var base_crit_chance: float = 0.0
@export var base_max_weight: float = 50.0
@export var base_armor_pen: float = 0.0

var _modifiers_by_source: Dictionary = {}
var _effective_stats: Dictionary = {}


func _ready() -> void:
	recalculate()


func set_base_stats(
	max_hp: int,
	attack_damage: int,
	move_speed: float,
	defense: int = 0,
	attack_speed: float = 1.0,
	crit_chance: float = 0.0,
	max_mp: int = 20
) -> void:
	base_max_hp = max_hp
	base_max_mp = max_mp
	base_attack_damage = attack_damage
	base_move_speed = move_speed
	base_defense = defense
	base_attack_speed = attack_speed
	base_crit_chance = crit_chance
	recalculate()


func set_modifiers(source: StringName, modifiers: Array[StatModifier]) -> void:
	var valid_mods: Array[StatModifier] = []
	for mod in modifiers:
		if mod != null:
			valid_mods.append(mod)

	if valid_mods.is_empty():
		clear_modifiers(source)
		return

	_modifiers_by_source[source] = valid_mods
	recalculate()


func clear_modifiers(source: StringName) -> void:
	if not _modifiers_by_source.has(source):
		return
	_modifiers_by_source.erase(source)
	recalculate()


func get_stat(stat: StatModifier.Stat) -> float:
	if _effective_stats.is_empty():
		recalculate()
	return float(_effective_stats.get(stat, _get_base_stat(stat)))


func get_int_stat(stat: StatModifier.Stat) -> int:
	return int(roundf(get_stat(stat)))


func get_max_hp() -> int:
	return maxi(1, get_int_stat(StatModifier.Stat.MAX_HP))


func get_max_mp() -> int:
	return maxi(0, get_int_stat(StatModifier.Stat.MAX_MP))


func get_attack_damage() -> int:
	return maxi(1, get_int_stat(StatModifier.Stat.ATTACK_DAMAGE))


func get_move_speed() -> float:
	return maxf(0.0, get_stat(StatModifier.Stat.MOVE_SPEED))


func get_defense() -> int:
	return maxi(0, get_int_stat(StatModifier.Stat.DEFENSE))


func get_attack_speed() -> float:
	return maxf(0.1, get_stat(StatModifier.Stat.ATTACK_SPEED))


func get_crit_chance() -> float:
	return clampf(get_stat(StatModifier.Stat.CRIT_CHANCE), 0.0, 1.0)


func get_max_weight() -> float:
	return maxf(1.0, get_stat(StatModifier.Stat.MAX_WEIGHT))


func get_armor_pen() -> float:
	return maxf(0.0, get_stat(StatModifier.Stat.ARMOR_PEN))


func get_elemental_damage(element: ElementType.Element) -> int:
	match element:
		ElementType.Element.FIRE:
			return maxi(0, get_int_stat(StatModifier.Stat.FIRE_DAMAGE))
		ElementType.Element.ICE:
			return maxi(0, get_int_stat(StatModifier.Stat.ICE_DAMAGE))
		ElementType.Element.LIGHTNING:
			return maxi(0, get_int_stat(StatModifier.Stat.LIGHTNING_DAMAGE))
		ElementType.Element.POISON:
			return maxi(0, get_int_stat(StatModifier.Stat.POISON_DAMAGE))
		ElementType.Element.ARCANE:
			return maxi(0, get_int_stat(StatModifier.Stat.ARCANE_DAMAGE))
	return 0


func get_elemental_resistance(element: ElementType.Element) -> float:
	var all_res: float = get_stat(StatModifier.Stat.ALL_RESIST)
	var specific: float = 0.0
	match element:
		ElementType.Element.FIRE:
			specific = get_stat(StatModifier.Stat.FIRE_RESIST)
		ElementType.Element.ICE:
			specific = get_stat(StatModifier.Stat.ICE_RESIST)
		ElementType.Element.LIGHTNING:
			specific = get_stat(StatModifier.Stat.LIGHTNING_RESIST)
		ElementType.Element.POISON:
			specific = get_stat(StatModifier.Stat.POISON_RESIST)
		ElementType.Element.ARCANE:
			specific = get_stat(StatModifier.Stat.ARCANE_RESIST)
		ElementType.Element.PHYSICAL:
			return 0.0
	return clampf(all_res + specific, -1.0, 0.9)


func get_all_resistances() -> Dictionary:
	var map: Dictionary = {}
	for elem in ElementType.ELEMENTAL_ONLY:
		var res: float = get_elemental_resistance(elem)
		if absf(res) > 0.001:
			map[elem] = res
	return map


func recalculate() -> void:
	var old_max_hp: int = int(roundf(float(_effective_stats.get(StatModifier.Stat.MAX_HP, base_max_hp))))
	var old_max_mp: int = int(roundf(float(_effective_stats.get(StatModifier.Stat.MAX_MP, base_max_mp))))
	var flat_totals: Dictionary = {}
	var percent_totals: Dictionary = {}

	for stat_key in StatModifier.Stat.values():
		flat_totals[stat_key] = 0.0
		percent_totals[stat_key] = 0.0

	for source in _modifiers_by_source.keys():
		var mods: Array = _modifiers_by_source[source]
		for mod in mods:
			if mod is StatModifier:
				var stat_mod: StatModifier = mod as StatModifier
				if stat_mod.op == StatModifier.Op.FLAT:
					flat_totals[stat_mod.stat] = float(flat_totals[stat_mod.stat]) + stat_mod.value
				else:
					percent_totals[stat_mod.stat] = float(percent_totals[stat_mod.stat]) + stat_mod.value

	for stat_key in StatModifier.Stat.values():
		var base_val: float = _get_base_stat(stat_key)
		var flat_val: float = float(flat_totals[stat_key])
		var pct_val: float = float(percent_totals[stat_key])
		_effective_stats[stat_key] = (base_val + flat_val) * maxf(0.0, 1.0 + pct_val)

	var new_max_hp: int = get_max_hp()
	if new_max_hp != old_max_hp:
		max_hp_changed.emit(new_max_hp, old_max_hp)
	var new_max_mp: int = get_max_mp()
	if new_max_mp != old_max_mp:
		max_mp_changed.emit(new_max_mp, old_max_mp)
	stats_changed.emit()


func _get_base_stat(stat: StatModifier.Stat) -> float:
	match stat:
		StatModifier.Stat.MAX_HP:
			return float(base_max_hp)
		StatModifier.Stat.ATTACK_DAMAGE:
			return float(base_attack_damage)
		StatModifier.Stat.MOVE_SPEED:
			return base_move_speed
		StatModifier.Stat.DEFENSE:
			return float(base_defense)
		StatModifier.Stat.ATTACK_SPEED:
			return base_attack_speed
		StatModifier.Stat.CRIT_CHANCE:
			return base_crit_chance
		StatModifier.Stat.MAX_MP:
			return float(base_max_mp)
		StatModifier.Stat.MAX_WEIGHT:
			return base_max_weight
		StatModifier.Stat.ARMOR_PEN:
			return base_armor_pen
	return 0.0
