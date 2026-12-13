@tool
extends Resource
class_name ItemData
## Base resource describing an equippable item or consumable and its attribute modifiers.

const StatModifier = preload("res://scripts/components/stat_modifier.gd")

enum EquipSlot {
	NONE,
	WEAPON,
	ARMOR,
	ACCESSORY,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var slot: EquipSlot = EquipSlot.NONE
@export var rarity: Rarity = Rarity.COMMON
@export var stat_modifiers: Array[StatModifier] = []
