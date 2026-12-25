extends RefCounted
class_name FishRegistry
## Registry of default catchable fish resources and context-aware weighted catch rolling.
## Supports rod/bait/cast rarity boosts, dungeon floor depth scaling, pond-size gating,
## zone filtering, and town weather preferences.

const FishDataScript = preload("res://items/fish_data.gd")

const DEFAULT_FISH_PATHS: Array[String] = [
	"res://data/items/fish/river_minnow.tres",
	"res://data/items/fish/golden_carp.tres",
	"res://data/items/fish/jade_trout.tres",
	"res://data/items/fish/ruby_snapper.tres",
	"res://data/items/fish/storm_eel.tres",
	"res://data/items/fish/frost_pike.tres",
	"res://data/items/fish/ember_koi.tres",
	"res://data/items/fish/sunscale_leviathan.tres",
]


static func load_default_pool() -> Array[FishDataScript]:
	var out: Array[FishDataScript] = []
	for path in DEFAULT_FISH_PATHS:
		if ResourceLoader.exists(path):
			var fish := load(path) as FishDataScript
			if fish != null:
				out.append(fish)
	return out


static func roll_fish(pool: Array[FishDataScript], rarity_boost: float = 0.0) -> FishDataScript:
	return roll_fish_with_context(pool, {"rarity_boost": rarity_boost})


static func roll_fish_with_context(pool: Array[FishDataScript], context: Dictionary = {}) -> FishDataScript:
	var rarity_boost: float = float(context.get("rarity_boost", 0.0))
	var zone_id: String = String(context.get("zone_id", ""))
	var dungeon_floor: int = maxi(0, int(context.get("dungeon_floor", 0)))
	var pond_cells: int = maxi(0, int(context.get("pond_cells", 0)))
	var weather_id: String = String(context.get("weather_id", "clear"))

	# Deeper dungeon floors naturally improve rarity odds (+15% per floor below Floor 1).
	var depth_rarity_bonus: float = float(maxi(0, dungeon_floor - 1)) * 0.15
	var effective_boost: float = rarity_boost + depth_rarity_bonus

	var valid: Array[FishDataScript] = []
	var weights: Array[float] = []
	var total_weight: float = 0.0

	for fish in pool:
		if fish == null or fish.catch_weight <= 0.0:
			continue
		if not _matches_context(fish, zone_id, dungeon_floor, pond_cells, weather_id):
			continue

		var w: float = fish.catch_weight
		if effective_boost > 0.0 and int(fish.rarity) >= 1:
			w *= (1.0 + effective_boost * float(int(fish.rarity)) * 1.15)
		if dungeon_floor > 0 and fish.deep_floor_weight_bonus > 0.0:
			var depth_steps: int = maxi(0, dungeon_floor - maxi(1, fish.min_dungeon_floor))
			if depth_steps > 0:
				w *= (1.0 + float(depth_steps) * fish.deep_floor_weight_bonus)
		if not weather_id.is_empty() and not fish.preferred_weather.is_empty() and fish.preferred_weather.has(weather_id):
			w *= 1.75

		valid.append(fish)
		weights.append(w)
		total_weight += w

	# Safety fallback: if strict filters excluded every fish in a custom pool, fall back to unfiltered pool.
	if valid.is_empty():
		for fish in pool:
			if fish != null and fish.catch_weight > 0.0:
				valid.append(fish)
				weights.append(fish.catch_weight)
				total_weight += fish.catch_weight

	if valid.is_empty():
		return null
	if total_weight <= 0.0:
		return valid[randi() % valid.size()]

	var pick: float = randf() * total_weight
	var running: float = 0.0
	for i in range(valid.size()):
		running += weights[i]
		if pick <= running:
			return valid[i]
	return valid[valid.size() - 1]


static func _matches_context(
	fish: FishDataScript,
	zone_id: String,
	dungeon_floor: int,
	pond_cells: int,
	weather_id: String
) -> bool:
	if fish.min_dungeon_floor > 0 and dungeon_floor < fish.min_dungeon_floor:
		return false
	if fish.max_dungeon_floor > 0 and dungeon_floor > fish.max_dungeon_floor:
		return false
	if not zone_id.is_empty() and not fish.allowed_zone_ids.is_empty() and not fish.allowed_zone_ids.has(zone_id):
		return false
	if fish.min_pond_cells > 0 and pond_cells > 0 and pond_cells < fish.min_pond_cells:
		return false
	if fish.weather_exclusive and not fish.preferred_weather.is_empty():
		if weather_id.is_empty() or not fish.preferred_weather.has(weather_id):
			return false
	return true
