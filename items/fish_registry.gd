extends RefCounted
class_name FishRegistry
## Registry of default catchable fish resources and weighted catch rolling.

const FishData = preload("res://items/fish_data.gd")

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


static func load_default_pool() -> Array[FishData]:
	var out: Array[FishData] = []
	for path in DEFAULT_FISH_PATHS:
		if ResourceLoader.exists(path):
			var fish := load(path) as FishData
			if fish != null:
				out.append(fish)
	return out


static func roll_fish(pool: Array[FishData], rarity_boost: float = 0.0) -> FishData:
	var valid: Array[FishData] = []
	var weights: Array[float] = []
	var total_weight: float = 0.0
	for fish in pool:
		if fish != null and fish.catch_weight > 0.0:
			var w: float = fish.catch_weight
			if rarity_boost > 0.0 and int(fish.rarity) >= 1:
				w *= (1.0 + rarity_boost * float(int(fish.rarity)) * 1.15)
			valid.append(fish)
			weights.append(w)
			total_weight += w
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
