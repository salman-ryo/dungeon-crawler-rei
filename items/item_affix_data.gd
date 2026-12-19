@tool
extends Resource
class_name ItemAffixData
## Lightweight resource describing a bonus affix attached to equipment.

const StatModifier = preload("res://components/stat_modifier.gd")

@export var id: StringName = &""
@export var label: String = ""
@export var modifier: StatModifier
@export var min_rarity: int = 1
@export var allowed_categories: Array[int] = [0]


func get_display_text() -> String:
	if modifier == null:
		return label
	var mod_text: String = preload("res://items/rarity_config.gd").format_modifier(modifier)
	if label.is_empty():
		return mod_text
	return "%s (%s)" % [label, mod_text]
