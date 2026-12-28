@tool
extends RefCounted
class_name RarityConfig
## Centralized configuration for item rarity tiers, override tags, colors, compose slots,
## bonus affix counts, loot beam visuals, and stat modifier formatting.

const StatModifier = preload("res://components/stat_modifier.gd")

const COLOR_COMMON := Color(0.90, 0.92, 0.96, 1.0)
const COLOR_UNCOMMON := Color(0.45, 0.92, 0.56, 1.0)
const COLOR_RARE := Color(0.45, 0.72, 1.00, 1.0)
const COLOR_EPIC := Color(0.86, 0.50, 1.00, 1.0)
const COLOR_LEGENDARY := Color(1.00, 0.72, 0.30, 1.0)

const COLOR_SET_BADGE := Color(0.30, 0.90, 0.85, 1.0)
const COLOR_QUEST := Color(1.00, 0.85, 0.40, 1.0)
const COLOR_KEY := Color(1.00, 0.78, 0.28, 1.0)


static func get_rarity_name(rarity: int) -> String:
	match rarity:
		0:
			return "Common"
		1:
			return "Uncommon"
		2:
			return "Rare"
		3:
			return "Epic"
		4:
			return "Legendary"
	return "Common"


static func get_rarity_color(rarity: int) -> Color:
	match rarity:
		0:
			return COLOR_COMMON
		1:
			return COLOR_UNCOMMON
		2:
			return COLOR_RARE
		3:
			return COLOR_EPIC
		4:
			return COLOR_LEGENDARY
	return COLOR_COMMON


static func get_slot_bg_color(rarity: int, is_selected: bool = false) -> Color:
	var base := Color(0.095, 0.115, 0.18, 0.96)
	var rc := get_rarity_color(rarity)
	var tint_weight: float = 0.08 if rarity <= 0 else 0.24
	var col := base.lerp(Color(rc.r, rc.g, rc.b, 0.96), tint_weight)
	return col.lightened(0.12) if is_selected else col


static func get_default_compose_slots(rarity: int) -> int:
	match rarity:
		0:
			return 1
		1:
			return 2
		2:
			return 3
		3:
			return 4
		4:
			return 5
	return 1


static func get_default_affix_slots(rarity: int) -> int:
	match rarity:
		0:
			return 0
		1:
			return 1
		2:
			return 2
		3:
			return 2
		4:
			return 3
	return 0


static func get_affix_roll_range(rarity: int) -> Vector2i:
	match rarity:
		0:
			return Vector2i(0, 0)
		1:
			return Vector2i(1, 1)
		2:
			return Vector2i(1, 2)
		3:
			return Vector2i(2, 2)
		4:
			return Vector2i(2, 3)
	return Vector2i(0, 0)


static func get_loot_beam_height(rarity: int) -> float:
	match rarity:
		0:
			return 0.0
		1:
			return 10.0
		2:
			return 20.0
		3:
			return 30.0
		4:
			return 42.0
	return 0.0


static func get_loot_drop_sfx(rarity: int) -> StringName:
	match rarity:
		0:
			return &"loot_drop_common"
		1:
			return &"loot_drop_uncommon"
		2:
			return &"loot_drop_rare"
		3:
			return &"loot_drop_epic"
		4:
			return &"loot_drop_legendary"
	return &"loot_drop_common"


static func get_chest_name(rarity: int) -> String:
	match rarity:
		0:
			return "Wooden Chest"
		1:
			return "Emerald Chest"
		2:
			return "Sapphire Chest"
		3:
			return "Amethyst Chest"
		4:
			return "Royal Chest"
	return "Wooden Chest"


static func get_chest_tier_slug(rarity: int) -> String:
	match rarity:
		0:
			return "common"
		1:
			return "uncommon"
		2:
			return "rare"
		3:
			return "epic"
		4:
			return "legendary"
	return "common"


static func get_chest_closed_texture_path(rarity: int) -> String:
	return "res://assets/art/props/treasure_chest/%s/closed.png" % get_chest_tier_slug(rarity)


static func get_chest_open_texture_path(rarity: int) -> String:
	return "res://assets/art/props/treasure_chest/%s/open.png" % get_chest_tier_slug(rarity)


static func get_chest_beam_height(rarity: int) -> float:
	match rarity:
		0:
			return 0.0
		1:
			return 12.0
		2:
			return 22.0
		3:
			return 32.0
		4:
			return 44.0
	return 0.0


static func get_stat_label(stat: StatModifier.Stat) -> String:
	match stat:
		StatModifier.Stat.MAX_HP:
			return "Max HP"
		StatModifier.Stat.ATTACK_DAMAGE:
			return "ATK"
		StatModifier.Stat.MOVE_SPEED:
			return "SPD"
		StatModifier.Stat.DEFENSE:
			return "DEF"
		StatModifier.Stat.ATTACK_SPEED:
			return "ATK SPD"
		StatModifier.Stat.CRIT_CHANCE:
			return "Crit"
		StatModifier.Stat.MAX_MP:
			return "Max MP"
		StatModifier.Stat.FIRE_DAMAGE:
			return "Fire DMG"
		StatModifier.Stat.ICE_DAMAGE:
			return "Ice DMG"
		StatModifier.Stat.LIGHTNING_DAMAGE:
			return "Lightning DMG"
		StatModifier.Stat.POISON_DAMAGE:
			return "Poison DMG"
		StatModifier.Stat.ARCANE_DAMAGE:
			return "Arcane DMG"
		StatModifier.Stat.FIRE_RESIST:
			return "Fire RES"
		StatModifier.Stat.ICE_RESIST:
			return "Ice RES"
		StatModifier.Stat.LIGHTNING_RESIST:
			return "Lightning RES"
		StatModifier.Stat.POISON_RESIST:
			return "Poison RES"
		StatModifier.Stat.ARCANE_RESIST:
			return "Arcane RES"
		StatModifier.Stat.ALL_RESIST:
			return "All RES"
		StatModifier.Stat.MAX_WEIGHT:
			return "Max Weight"
	return "Stat"


static func format_modifier(mod: StatModifier) -> String:
	if mod == null:
		return ""
	var sign_str: String = "+" if mod.value >= 0.0 else ""
	var stat_name: String = get_stat_label(mod.stat)
	var is_percent_stat: bool = (
		mod.op == StatModifier.Op.PERCENT
		or mod.stat == StatModifier.Stat.CRIT_CHANCE
		or mod.stat == StatModifier.Stat.FIRE_RESIST
		or mod.stat == StatModifier.Stat.ICE_RESIST
		or mod.stat == StatModifier.Stat.LIGHTNING_RESIST
		or mod.stat == StatModifier.Stat.POISON_RESIST
		or mod.stat == StatModifier.Stat.ARCANE_RESIST
		or mod.stat == StatModifier.Stat.ALL_RESIST
	)
	if is_percent_stat:
		var pct_val: float = mod.value * 100.0 if absf(mod.value) <= 2.0 and mod.op == StatModifier.Op.FLAT else mod.value
		return "%s%d%% %s" % [sign_str, int(roundf(pct_val)), stat_name]
	if is_equal_approx(mod.value, roundf(mod.value)):
		return "%s%d %s" % [sign_str, int(roundf(mod.value)), stat_name]
	return "%s%.1f %s" % [sign_str, mod.value, stat_name]
