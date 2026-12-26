extends Node
## Global LootManager autoload handling two-stage percentile loot rolls,
## tier-based default tables, optional per-enemy/bonus overrides,
## rarity-tiered TreasureChest drops for monsters/bosses, and direct ItemDrop spawns for props.

const LootTableScript = preload("res://loot/loot_table.gd")
const LootEntryScript = preload("res://loot/loot_entry.gd")
const ItemDataScript = preload("res://items/item_data.gd")
const ItemRollerScript = preload("res://items/item_roller.gd")
const ItemDropScene = preload("res://items/item_drop.tscn")
const TreasureChestScene = preload("res://items/treasure_chest.tscn")

enum SourceTier {
	NORMAL,
	ELITE,
	MINI_BOSS,
	BOSS,
}

const DEFAULT_TABLE_PATHS: Dictionary = {
	SourceTier.NORMAL: "res://data/loot/tier_normal.tres",
	SourceTier.ELITE: "res://data/loot/tier_elite.tres",
	SourceTier.MINI_BOSS: "res://data/loot/tier_mini_boss.tres",
	SourceTier.BOSS: "res://data/loot/tier_boss.tres",
}

var _tables_by_tier: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	reload_default_tables()


func reload_default_tables() -> void:
	_tables_by_tier.clear()
	for tier_key in DEFAULT_TABLE_PATHS.keys():
		var path: String = String(DEFAULT_TABLE_PATHS[tier_key])
		if ResourceLoader.exists(path):
			var tbl := load(path) as LootTableScript
			if tbl != null:
				_tables_by_tier[tier_key] = tbl


func get_table_for_tier(tier: SourceTier) -> LootTableScript:
	return _tables_by_tier.get(tier, null) as LootTableScript


## Rolls raw loot entries (used by direct ItemDrop callers such as destructible props).
## Returns Array of {"item": ItemData, "quantity": int}.
func roll_loot(
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if drop_chance_multiplier <= 0.0:
		return results
	var table: LootTableScript = override_table if override_table != null else get_table_for_tier(tier)

	if table != null:
		var effective_chance: float = clampf(table.drop_chance_percent * drop_chance_multiplier, 0.0, 100.0)
		var lo_rolls: int = maxi(0, table.min_rolls)
		var hi_rolls: int = maxi(lo_rolls, table.max_rolls)
		var roll_count: int = _rng.randi_range(lo_rolls, hi_rolls)

		for _i in range(roll_count):
			if _rng.randf() * 100.0 > effective_chance:
				continue
			var rolled_rarity: int = table.roll_rarity(_rng)
			var picked: LootEntryScript = table.pick_entry_for_rarity(rolled_rarity, _rng)
			if picked != null and picked.item != null:
				results.append(_build_drop_dict(picked))

		for entry in table.guaranteed_or_bonus_entries:
			_try_roll_independent_entry(entry, drop_chance_multiplier, results)

	for entry in extra_entries:
		_try_roll_independent_entry(entry, drop_chance_multiplier, results)

	return results


## Rolls treasure chest drops where each chest holds 1 item matched to its chest rarity.
## Non-boss monsters drop at most 1 chest; bosses (or max_chests > 1 / 0) can drop multiple chests.
## Returns Array of {"chest_rarity": int, "item": ItemData, "quantity": int}.
func roll_chest_drops(
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0,
	max_chests: int = -1
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if drop_chance_multiplier <= 0.0:
		return results

	var effective_max: int = max_chests
	if effective_max < 0:
		effective_max = 0 if tier == SourceTier.BOSS else 1 # 0 = unlimited (boss multi-chest)

	var table: LootTableScript = override_table if override_table != null else get_table_for_tier(tier)

	# 1. Independent extra/guaranteed entries (each gets its own chest, synced to item rarity).
	var independent_drops: Array[Dictionary] = []
	for entry in extra_entries:
		_try_roll_independent_entry(entry, drop_chance_multiplier, independent_drops)
	if table != null:
		for entry in table.guaranteed_or_bonus_entries:
			_try_roll_independent_entry(entry, drop_chance_multiplier, independent_drops)

	for d in independent_drops:
		if effective_max > 0 and results.size() >= effective_max:
			break
		var ind_item: ItemDataScript = d.get("item", null) as ItemDataScript
		if ind_item == null:
			continue
		results.append({
			"chest_rarity": clampi(int(ind_item.rarity), 0, int(ItemDataScript.Rarity.LEGENDARY)),
			"item": ind_item,
			"quantity": int(d.get("quantity", 1)),
		})

	if table == null or (effective_max > 0 and results.size() >= effective_max):
		return results

	# 2. Pooled Chest Rarity -> Tier-Matched Item rolls.
	var effective_chance: float = clampf(table.drop_chance_percent * drop_chance_multiplier, 0.0, 100.0)
	var lo_rolls: int = maxi(0, table.min_rolls)
	var hi_rolls: int = maxi(lo_rolls, table.max_rolls)
	var roll_count: int = _rng.randi_range(lo_rolls, hi_rolls)

	if effective_max == 1:
		# Single-chest enemy: roll up to `roll_count` attempts and upgrade to the best chest rarity hit.
		var best_chest_rarity: int = -1
		for _i in range(roll_count):
			if _rng.randf() * 100.0 <= effective_chance:
				best_chest_rarity = maxi(best_chest_rarity, table.roll_rarity(_rng))
		if best_chest_rarity >= 0:
			var chest_dict := _roll_chest_for_rarity(table, best_chest_rarity)
			if not chest_dict.is_empty():
				results.append(chest_dict)
	else:
		for _i in range(roll_count):
			if effective_max > 0 and results.size() >= effective_max:
				break
			if _rng.randf() * 100.0 > effective_chance:
				continue
			var chest_rarity: int = table.roll_rarity(_rng)
			var chest_dict := _roll_chest_for_rarity(table, chest_rarity)
			if not chest_dict.is_empty():
				results.append(chest_dict)

	return results


func _roll_chest_for_rarity(table: LootTableScript, chest_rarity: int) -> Dictionary:
	var picked: LootEntryScript = table.pick_entry_for_chest_rarity(chest_rarity, _rng)
	if picked == null or picked.item == null:
		return {}
	var drop_dict: Dictionary = _build_drop_dict(picked)
	var rolled_item: ItemDataScript = drop_dict.get("item", null) as ItemDataScript
	if rolled_item == null:
		return {}
	return {
		"chest_rarity": clampi(int(rolled_item.rarity), 0, int(ItemDataScript.Rarity.LEGENDARY)),
		"item": rolled_item,
		"quantity": int(drop_dict.get("quantity", 1)),
	}


## Spawns physical TreasureChest nodes for defeated enemies/bosses.
func spawn_chests_for_enemy(
	parent_node: Node,
	world_pos: Vector2,
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0,
	max_chests: int = -1
) -> int:
	if not is_instance_valid(parent_node):
		return 0
	var chest_drops: Array[Dictionary] = roll_chest_drops(
		tier,
		override_table,
		extra_entries,
		drop_chance_multiplier,
		max_chests
	)
	if chest_drops.is_empty():
		return 0

	var count: int = chest_drops.size()
	var base_angle: float = _rng.randf() * TAU
	var spawned: int = 0

	for i in range(count):
		var d: Dictionary = chest_drops[i]
		var item: ItemDataScript = d.get("item", null) as ItemDataScript
		var qty: int = int(d.get("quantity", 1))
		var chest_rarity: int = int(d.get("chest_rarity", 0))
		if item == null or qty <= 0:
			continue

		var chest := TreasureChestScene.instantiate() as Node2D
		if chest == null:
			continue
		chest.position = world_pos

		var scatter_offset: Vector2 = Vector2.INF
		if count > 1:
			var ang: float = base_angle + (float(i) / float(count)) * TAU + _rng.randf_range(-0.22, 0.22)
			var dist: float = _rng.randf_range(22.0, 32.0)
			scatter_offset = Vector2(cos(ang) * dist, sin(ang) * dist * 0.78)

		if chest.has_method("setup"):
			chest.call("setup", chest_rarity, item, qty, scatter_offset)
		parent_node.call_deferred("add_child", chest)
		spawned += 1

	return spawned


## Spawns direct ItemDrop pickups onto the ground (used by destructible props).
func spawn_direct_loot(
	parent_node: Node,
	world_pos: Vector2,
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0
) -> int:
	if not is_instance_valid(parent_node):
		return 0
	var drops: Array[Dictionary] = roll_loot(tier, override_table, extra_entries, drop_chance_multiplier)
	var spawned: int = 0
	for d in drops:
		var item: ItemDataScript = d.get("item", null) as ItemDataScript
		var qty: int = int(d.get("quantity", 1))
		if item == null or qty <= 0:
			continue
		var drop := ItemDropScene.instantiate() as Node2D
		if drop == null:
			continue
		drop.position = world_pos
		if drop.has_method("setup"):
			drop.call("setup", item, qty)
		parent_node.call_deferred("add_child", drop)
		spawned += 1
	return spawned


## Backwards-compatible enemy loot entry point: spawns TreasureChests.
func spawn_loot_for_enemy(
	parent_node: Node,
	world_pos: Vector2,
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0
) -> int:
	return spawn_chests_for_enemy(parent_node, world_pos, tier, override_table, extra_entries, drop_chance_multiplier)


func _try_roll_independent_entry(entry: Variant, mult: float, out_results: Array[Dictionary]) -> void:
	if not (entry is LootEntryScript):
		return
	var le := entry as LootEntryScript
	if le.item == null:
		return
	var chance: float = clampf(le.drop_chance_percent * maxf(0.0, mult), 0.0, 100.0)
	if chance >= 100.0 or (_rng.randf() * 100.0 <= chance):
		out_results.append(_build_drop_dict(le))


func _build_drop_dict(entry: LootEntryScript) -> Dictionary:
	var drop_item: ItemDataScript = entry.item
	if entry.roll_affixes and drop_item != null:
		drop_item = ItemRollerScript.roll_item_copy(drop_item, _rng)
	return {
		"item": drop_item,
		"quantity": entry.roll_quantity(_rng),
	}
