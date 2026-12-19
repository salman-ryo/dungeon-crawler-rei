extends Node
## Global LootManager autoload handling two-stage percentile loot rolls,
## tier-based default tables, optional per-enemy/bonus overrides, and world ItemDrop spawning.

const LootTableScript = preload("res://loot/loot_table.gd")
const LootEntryScript = preload("res://loot/loot_entry.gd")
const ItemDataScript = preload("res://items/item_data.gd")
const ItemRollerScript = preload("res://items/item_roller.gd")
const ItemDropScene = preload("res://items/item_drop.tscn")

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


## Rolls loot using the two-stage percentile table plus any independent bonus/guaranteed entries.
## Returns Array of {"item": ItemData, "quantity": int}.
func roll_loot(
	tier: SourceTier = SourceTier.NORMAL,
	override_table: LootTableScript = null,
	extra_entries: Array = [],
	drop_chance_multiplier: float = 1.0
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var table: LootTableScript = override_table if override_table != null else get_table_for_tier(tier)

	if table != null:
		# 1. Stage 1 + Stage 2 pooled rolls
		var effective_chance: float = clampf(table.drop_chance_percent * maxf(0.0, drop_chance_multiplier), 0.0, 100.0)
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

		# 2. Table's independent guaranteed/bonus percentile entries
		for entry in table.guaranteed_or_bonus_entries:
			_try_roll_independent_entry(entry, drop_chance_multiplier, results)

	# 3. Per-enemy / caller-supplied extra independent entries
	for entry in extra_entries:
		_try_roll_independent_entry(entry, drop_chance_multiplier, results)

	return results


func spawn_loot_for_enemy(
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
