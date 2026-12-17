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
@export_file("*.png") var icon_path: String = ""
@export var slot: EquipSlot = EquipSlot.NONE
@export var rarity: Rarity = Rarity.COMMON
@export var max_stack: int = 1
@export var weight: float = 1.0
@export var is_quest_item: bool = false
@export var buy_price: int = 0
@export var sell_price: int = -1
@export var equip_tint: Color = Color.WHITE
@export var set_id: StringName = &""
@export var stat_modifiers: Array[StatModifier] = []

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


func get_unit_weight() -> float:
	if is_quest_item:
		return 0.0
	return maxf(0.0, weight)


func get_buy_price() -> int:
	if is_quest_item:
		return 0
	return maxi(0, buy_price)


func get_sell_price() -> int:
	if is_quest_item:
		return 0
	if sell_price >= 0:
		return sell_price
	if buy_price <= 0:
		return 0
	return maxi(1, int(floor(float(buy_price) * 0.4)))


func can_sell() -> bool:
	return not is_quest_item and get_sell_price() > 0
