extends RefCounted
class_name ItemRoller
## Helper for rolling optional bonus affixes onto newly dropped/rewarded equipment
## without mutating the source .tres resource on disk.

const ItemData = preload("res://items/item_data.gd")
const ItemAffixData = preload("res://items/item_affix_data.gd")
const RarityConfig = preload("res://items/rarity_config.gd")
const StatModifier = preload("res://components/stat_modifier.gd")


## Returns a duplicated ItemData with bonus affixes rolled for its fixed rarity.
## Set items and non-equipment are returned as-is (fixed bonuses per Arcuz 2 style).
static func roll_item_copy(base_item: ItemData, rng: RandomNumberGenerator = null) -> ItemData:
	if base_item == null:
		return null
	if base_item.get_effective_category() != ItemData.ItemCategory.EQUIPMENT or base_item.is_set_item():
		return base_item

	var roll_range: Vector2i = RarityConfig.get_affix_roll_range(int(base_item.rarity))
	if roll_range.y <= 0:
		return base_item

	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var count: int = gen.randi_range(roll_range.x, roll_range.y)
	var pool: Array[ItemAffixData] = build_default_affix_pool(int(base_item.rarity))
	if pool.is_empty():
		return base_item

	var copy: ItemData = base_item.duplicate(true) as ItemData
	if copy == null:
		return base_item
	copy.bonus_affixes = []

	for _i in range(count):
		if pool.is_empty():
			break
		var pick_idx: int = gen.randi_range(0, pool.size() - 1)
		copy.bonus_affixes.append(pool[pick_idx])
		pool.remove_at(pick_idx)
	return copy


## Builds the default non-elemental affix pool for rolled drops.
## Elemental damage/procs are intentionally excluded here — elements are added via gems.
static func build_default_affix_pool(rarity: int) -> Array[ItemAffixData]:
	var scale: float = 1.0 + float(maxi(0, rarity - 1)) * 0.45
	var pool: Array[ItemAffixData] = []
	pool.append(_make_affix(&"keen", "Keen", StatModifier.Stat.CRIT_CHANCE, StatModifier.Op.FLAT, snappedf(0.03 * scale, 0.01), 1))
	pool.append(_make_affix(&"mighty", "Mighty", StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, roundf(2.0 * scale), 1))
	pool.append(_make_affix(&"sturdy", "Sturdy", StatModifier.Stat.DEFENSE, StatModifier.Op.FLAT, roundf(2.0 * scale), 1))
	pool.append(_make_affix(&"vital", "Vital", StatModifier.Stat.MAX_HP, StatModifier.Op.FLAT, roundf(10.0 * scale), 1))
	pool.append(_make_affix(&"swift", "Swift", StatModifier.Stat.MOVE_SPEED, StatModifier.Op.FLAT, roundf(6.0 * scale), 1))
	if rarity >= int(ItemData.Rarity.RARE):
		pool.append(_make_affix(&"quick", "Quick", StatModifier.Stat.ATTACK_SPEED, StatModifier.Op.FLAT, snappedf(0.08 * scale, 0.01), 2))
		pool.append(_make_affix(&"arcane", "Focused", StatModifier.Stat.MAX_MP, StatModifier.Op.FLAT, roundf(12.0 * scale), 2))
	if rarity >= int(ItemData.Rarity.EPIC):
		pool.append(_make_affix(&"relentless", "Relentless", StatModifier.Stat.ATTACK_DAMAGE, StatModifier.Op.FLAT, roundf(4.0 * scale), 3))
	return pool


static func _make_affix(
	affix_id: StringName,
	affix_label: String,
	stat: StatModifier.Stat,
	op: StatModifier.Op,
	value: float,
	min_rarity: int
) -> ItemAffixData:
	var mod := StatModifier.new()
	mod.stat = stat
	mod.op = op
	mod.value = value
	var affix := ItemAffixData.new()
	affix.id = affix_id
	affix.label = affix_label
	affix.modifier = mod
	affix.min_rarity = min_rarity
	return affix
