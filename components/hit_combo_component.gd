extends Node
class_name HitComboComponent
## Tracks continuous direct-hit combos against enemies, scaling EXP gain and drain speed per tier.

signal combo_changed(
	hit_count: int,
	exp_multiplier: float,
	tier_index: int,
	tier_color: Color,
	time_remaining: float,
	max_duration: float
)
signal combo_timer_updated(time_remaining: float, max_duration: float)
signal combo_ended

## Tier definitions ordered from lowest to highest hit threshold.
## Each entry: { min_hits, exp_multiplier, duration, color }
const COMBO_TIERS: Array[Dictionary] = [
	{
		"min_hits": 1,
		"exp_multiplier": 1.0,
		"duration": 9.0,
		"color": Color(1.0, 1.0, 1.0, 1.0), # White
	},
	{
		"min_hits": 10,
		"exp_multiplier": 1.15,
		"duration": 7.8,
		"color": Color(0.35, 0.92, 1.0, 1.0), # Cyan
	},
	{
		"min_hits": 25,
		"exp_multiplier": 1.3,
		"duration": 6.6,
		"color": Color(0.78, 0.45, 1.0, 1.0), # Purple
	},
	{
		"min_hits": 50,
		"exp_multiplier": 1.5,
		"duration": 5.4,
		"color": Color(1.0, 0.32, 0.28, 1.0), # Red
	},
	{
		"min_hits": 100,
		"exp_multiplier": 2.0,
		"duration": 4.2,
		"color": Color(1.0, 0.84, 0.22, 1.0), # Gold / Legendary
	},
]

var hit_count: int = 0
var time_remaining: float = 0.0
var max_duration: float = 9.0
var current_tier_index: int = 0

var _owner_node: Node = null


func _ready() -> void:
	_owner_node = get_parent()
	set_process(false)


func _process(delta: float) -> void:
	if hit_count <= 0:
		set_process(false)
		return
	if is_instance_valid(_owner_node) and "_input_enabled" in _owner_node:
		if not bool(_owner_node.get("_input_enabled")):
			return

	time_remaining = maxf(0.0, time_remaining - delta)
	combo_timer_updated.emit(time_remaining, max_duration)
	if time_remaining <= 0.0:
		reset_combo()


func register_hit() -> void:
	hit_count += 1
	current_tier_index = _resolve_tier_index(hit_count)
	var tier: Dictionary = COMBO_TIERS[current_tier_index]
	max_duration = float(tier["duration"])
	time_remaining = max_duration
	set_process(true)
	combo_changed.emit(
		hit_count,
		float(tier["exp_multiplier"]),
		current_tier_index,
		tier["color"] as Color,
		time_remaining,
		max_duration
	)


func reset_combo() -> void:
	if hit_count == 0 and time_remaining <= 0.0:
		set_process(false)
		return
	hit_count = 0
	time_remaining = 0.0
	current_tier_index = 0
	max_duration = float(COMBO_TIERS[0]["duration"])
	set_process(false)
	combo_ended.emit()


func get_hit_count() -> int:
	return hit_count


func get_exp_multiplier() -> float:
	if hit_count <= 0:
		return 1.0
	return float(COMBO_TIERS[current_tier_index]["exp_multiplier"])


func get_tier_index() -> int:
	return current_tier_index


func get_tier_color() -> Color:
	return COMBO_TIERS[current_tier_index]["color"] as Color


func _resolve_tier_index(hits: int) -> int:
	var resolved: int = 0
	for i in range(COMBO_TIERS.size()):
		if hits >= int(COMBO_TIERS[i]["min_hits"]):
			resolved = i
	return resolved
