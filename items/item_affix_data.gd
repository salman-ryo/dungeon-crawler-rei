@tool
extends Resource
class_name ItemAffixData
## Lightweight resource describing a bonus affix attached to equipment.

const StatModifier = preload("res://components/stat_modifier.gd")

@export var id: StringName = &""
@export var label: String = ""
@export var modifier: StatModifier
## Optional bonus skill granted by this affix (non-elemental; elements are added via gems).
@export var granted_skill_id: StringName = &""
@export var min_rarity: int = 1
@export var allowed_categories: Array[int] = [0]


func get_display_text() -> String:
	var parts: Array[String] = []
	if modifier != null:
		var mod_text: String = preload("res://items/rarity_config.gd").format_modifier(modifier)
		if not mod_text.is_empty():
			parts.append(mod_text)
	if not granted_skill_id.is_empty():
		parts.append("Skill: %s" % String(granted_skill_id).replace("_", " ").capitalize())
	if parts.is_empty():
		return label
	if label.is_empty():
		return ", ".join(parts)
	return "%s (%s)" % [label, ", ".join(parts)]
