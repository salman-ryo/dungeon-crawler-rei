@tool
extends RefCounted
class_name BestiaryEntryData
## Static compendium metadata descriptor for a Monster, Mutation, or Calamity entry.

var id: StringName = &""
var display_name: String = ""
var epithet: String = ""
var family: String = ""
var entry_kind: StringName = &"monster" # &"monster", &"mutation", &"calamity"
var scene_path: String = ""
var sprite_frames_path: String = ""
var domain_label: String = "Ground"
var attack_style: String = "Melee"
var base_hp: int = 60
var base_attack: int = 10
var base_defense: int = 0
var base_speed: float = 55.0
var elemental_profile_path: String = ""
var habitats: PackedStringArray = PackedStringArray()
var loot_hint: String = ""
var lore: String = ""
var signature_moves: PackedStringArray = PackedStringArray()

# Mutation-specific fields
var mutation_tier: int = 0
var mutation_tier_label: String = ""
var hp_mult: float = 1.0
var dmg_mult: float = 1.0
var spd_mult: float = 1.0
var super_armor: bool = false
var tint_color: Color = Color.WHITE
var default_extras: Array[StringName] = []
