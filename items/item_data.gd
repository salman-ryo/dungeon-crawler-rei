@tool
extends Resource
class_name ItemData
## Base resource describing an equippable item or consumable and its attribute modifiers.

const StatModifier = preload("res://components/stat_modifier.gd")
const RarityConfig = preload("res://items/rarity_config.gd")
const ItemAffixData = preload("res://items/item_affix_data.gd")

enum EquipSlot {
	NONE,
	WEAPON,
	ARMOR,
	ACCESSORY,
	SHIELD,
}

enum ItemCategory {
	EQUIPMENT,
	CONSUMABLE,
	MATERIAL,
	STONE,
	QUEST,
	KEY,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export_file("*.png") var icon_path: String = ""
@export var category: ItemCategory = ItemCategory.EQUIPMENT
@export var slot: EquipSlot = EquipSlot.NONE
@export var rarity: Rarity = Rarity.COMMON
@export var max_stack: int = 1
@export var weight: float = 1.0
@export var is_quest_item: bool = false
@export var is_key_item: bool = false
@export var buy_price: int = 0
@export var sell_price: int = -1
@export var equip_tint: Color = Color.WHITE
@export var set_id: StringName = &""
## Optional non-elemental skill granted by this item (elements are added later via gems).
@export var granted_skill_id: StringName = &""
@export_group("Upgrades & Affixes")
## -1 uses the rarity default from RarityConfig; 0+ overrides explicitly (e.g. 0 for fixed Set items).
@export var compose_slots_max: int = -1
@export var compose_slots_used: int = 0
@export var affix_pool_tag: StringName = &""
@export var bonus_affixes: Array[ItemAffixData] = []
@export_group("Stats")
@export var stat_modifiers: Array[StatModifier] = []
@export_group("Consumable")
@export var restore_hp: int = 0
@export var restore_mp: int = 0

var _cached_fallback_icon: Texture2D = null


func get_display_icon() -> Texture2D:
	if icon != null:
		return icon
	if _cached_fallback_icon != null:
		return _cached_fallback_icon
	if not icon_path.is_empty():
		if ResourceLoader.exists(icon_path):
			var loaded := load(icon_path) as Texture2D
			if loaded != null:
				_cached_fallback_icon = loaded
				return _cached_fallback_icon
		var abs_path: String = ProjectSettings.globalize_path(icon_path)
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			_cached_fallback_icon = ImageTexture.create_from_image(img)
			return _cached_fallback_icon
	return null


func is_protected_item() -> bool:
	return is_quest_item or is_key_item or category == ItemCategory.QUEST or category == ItemCategory.KEY


func is_usable_consumable() -> bool:
	return get_effective_category() == ItemCategory.CONSUMABLE and (restore_hp > 0 or restore_mp > 0)


func is_set_item() -> bool:
	return not set_id.is_empty()


func get_effective_category() -> ItemCategory:
	if is_key_item or category == ItemCategory.KEY:
		return ItemCategory.KEY
	if is_quest_item or category == ItemCategory.QUEST:
		return ItemCategory.QUEST
	if slot != EquipSlot.NONE:
		return ItemCategory.EQUIPMENT
	return category


func get_category_name() -> String:
	match get_effective_category():
		ItemCategory.EQUIPMENT:
			return "Equipment"
		ItemCategory.CONSUMABLE:
			return "Consumable"
		ItemCategory.MATERIAL:
			return "Material"
		ItemCategory.STONE:
			return "Stone"
		ItemCategory.QUEST:
			return "Quest Item"
		ItemCategory.KEY:
			return "Key Item"
	return "Item"


func get_unit_weight() -> float:
	if is_protected_item():
		return 0.0
	return maxf(0.0, weight)


func get_buy_price() -> int:
	if is_protected_item():
		return 0
	return maxi(0, buy_price)


func get_sell_price() -> int:
	if is_protected_item():
		return 0
	if sell_price >= 0:
		return sell_price
	if buy_price <= 0:
		return 0
	return maxi(1, int(floor(float(buy_price) * 0.4)))


func can_sell() -> bool:
	return not is_protected_item() and get_sell_price() > 0


func get_rarity_color() -> Color:
	return RarityConfig.get_rarity_color(int(rarity))


func get_rarity_name() -> String:
	return RarityConfig.get_rarity_name(int(rarity))


## Visual tag shown on badges/tooltips (overrides Common-Legendary for Quest/Key items).
func get_display_tag() -> String:
	var eff := get_effective_category()
	if eff == ItemCategory.KEY:
		return "KEY"
	if eff == ItemCategory.QUEST:
		return "QUEST"
	return get_rarity_name()


## Short corner badge text for compact inventory/stash slots (empty for normal Common-Legendary items).
func get_corner_badge() -> String:
	var eff := get_effective_category()
	if eff == ItemCategory.KEY:
		return "KEY"
	if eff == ItemCategory.QUEST:
		return "QST"
	if is_set_item():
		return "SET"
	return ""


## Primary display color (override for Quest/Key items; otherwise rarity color).
func get_display_color() -> Color:
	var eff := get_effective_category()
	if eff == ItemCategory.KEY:
		return RarityConfig.COLOR_KEY
	if eff == ItemCategory.QUEST:
		return RarityConfig.COLOR_QUEST
	return get_rarity_color()


func get_corner_badge_color() -> Color:
	var eff := get_effective_category()
	if eff == ItemCategory.KEY:
		return RarityConfig.COLOR_KEY
	if eff == ItemCategory.QUEST:
		return RarityConfig.COLOR_QUEST
	if is_set_item():
		return RarityConfig.COLOR_SET_BADGE
	return get_rarity_color()


func get_max_compose_slots() -> int:
	if get_effective_category() != ItemCategory.EQUIPMENT:
		return 0
	if compose_slots_max >= 0:
		return compose_slots_max
	if is_set_item():
		return 0
	return RarityConfig.get_default_compose_slots(int(rarity))


func get_total_affix_slots() -> int:
	if get_effective_category() != ItemCategory.EQUIPMENT:
		return 0
	return RarityConfig.get_default_affix_slots(int(rarity))


func get_all_modifiers() -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	for mod in stat_modifiers:
		if mod != null:
			out.append(mod)
	for affix in bonus_affixes:
		if affix != null and affix.modifier != null:
			out.append(affix.modifier)
	return out


func get_granted_skill_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if not granted_skill_id.is_empty():
		out.append(granted_skill_id)
	for affix in bonus_affixes:
		if affix != null and not affix.granted_skill_id.is_empty() and not (affix.granted_skill_id in out):
			out.append(affix.granted_skill_id)
	return out
