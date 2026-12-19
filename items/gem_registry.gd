extends RefCounted
class_name GemRegistry
## Central lookup table for Elemental Gems, tier metadata, and extensible element VFX palettes.
## To add a new element in the future (e.g. ARCANE), add its .tres gems under data/items/gems/<name>/,
## add its folder entry in GEM_ELEMENTS, and add its VFX config in get_element_vfx_config().

const ElementType = preload("res://combat/element_type.gd")
const GemData = preload("res://items/gem_data.gd")

const GEM_ELEMENTS: Array[Dictionary] = [
	{"element": ElementType.Element.FIRE, "key": "fire"},
	{"element": ElementType.Element.ICE, "key": "ice"},
	{"element": ElementType.Element.LIGHTNING, "key": "lightning"},
	{"element": ElementType.Element.POISON, "key": "poison"},
]

const TIER_KEYS: Dictionary = {
	GemData.GemTier.SMALL: "small",
	GemData.GemTier.MEDIUM: "medium",
	GemData.GemTier.LARGE: "large",
}

const DEFAULT_GEM_PATHS: Dictionary = {
	"fire_small": "res://data/items/gems/fire/fire_gem_small.tres",
	"fire_medium": "res://data/items/gems/fire/fire_gem_medium.tres",
	"fire_large": "res://data/items/gems/fire/fire_gem_large.tres",
	"ice_small": "res://data/items/gems/ice/ice_gem_small.tres",
	"ice_medium": "res://data/items/gems/ice/ice_gem_medium.tres",
	"ice_large": "res://data/items/gems/ice/ice_gem_large.tres",
	"lightning_small": "res://data/items/gems/lightning/lightning_gem_small.tres",
	"lightning_medium": "res://data/items/gems/lightning/lightning_gem_medium.tres",
	"lightning_large": "res://data/items/gems/lightning/lightning_gem_large.tres",
	"poison_small": "res://data/items/gems/poison/poison_gem_small.tres",
	"poison_medium": "res://data/items/gems/poison/poison_gem_medium.tres",
	"poison_large": "res://data/items/gems/poison/poison_gem_large.tres",
}

static var _cache: Dictionary = {}


static func get_element_key(element: ElementType.Element) -> String:
	for entry in GEM_ELEMENTS:
		if int(entry["element"]) == int(element):
			return String(entry["key"])
	return ElementType.get_label(element).to_lower()


static func get_gem_path(element: ElementType.Element, tier: int) -> String:
	var elem_key: String = get_element_key(element)
	var tier_key: String = String(TIER_KEYS.get(tier, "small"))
	var cache_key: String = "%s_%s" % [elem_key, tier_key]
	if DEFAULT_GEM_PATHS.has(cache_key):
		return String(DEFAULT_GEM_PATHS[cache_key])
	return "res://data/items/gems/%s/%s_gem_%s.tres" % [elem_key, elem_key, tier_key]


static func load_gem(element: ElementType.Element, tier: int) -> GemData:
	var path: String = get_gem_path(element, tier)
	if _cache.has(path):
		return _cache[path] as GemData
	if ResourceLoader.exists(path):
		var res := load(path) as GemData
		if res != null:
			_cache[path] = res
			return res
	return null


static func get_all_gems() -> Array[GemData]:
	var out: Array[GemData] = []
	for entry in GEM_ELEMENTS:
		var elem: ElementType.Element = entry["element"] as ElementType.Element
		for tier in [GemData.GemTier.SMALL, GemData.GemTier.MEDIUM, GemData.GemTier.LARGE]:
			var gem := load_gem(elem, tier)
			if gem != null:
				out.append(gem)
	return out


static func get_tier_roman(tier: int) -> String:
	match tier:
		1:
			return "I"
		2:
			return "II"
		3:
			return "III"
	return ""


static func get_tier_label(tier: int) -> String:
	match tier:
		1:
			return "Small"
		2:
			return "Medium"
		3:
			return "Large"
	return "None"


static func get_element_vfx_config(element: ElementType.Element) -> Dictionary:
	match element:
		ElementType.Element.FIRE:
			return {
				"core": Color(1.0, 0.90, 0.42, 1.0),
				"mid": Color(1.0, 0.46, 0.14, 1.0),
				"outer": Color(0.92, 0.18, 0.08, 0.9),
				"gravity": Vector2(0.0, -34.0),
				"style": &"flame",
			}
		ElementType.Element.ICE:
			return {
				"core": Color(0.92, 0.99, 1.0, 1.0),
				"mid": Color(0.45, 0.88, 1.0, 1.0),
				"outer": Color(0.18, 0.56, 0.96, 0.9),
				"gravity": Vector2(0.0, 12.0),
				"style": &"frost",
			}
		ElementType.Element.LIGHTNING:
			return {
				"core": Color(1.0, 1.0, 0.86, 1.0),
				"mid": Color(1.0, 0.90, 0.24, 1.0),
				"outer": Color(0.55, 0.78, 1.0, 0.95),
				"gravity": Vector2(0.0, -6.0),
				"style": &"lightning",
			}
		ElementType.Element.POISON:
			return {
				"core": Color(0.82, 1.0, 0.44, 1.0),
				"mid": Color(0.36, 0.92, 0.28, 1.0),
				"outer": Color(0.28, 0.54, 0.18, 0.9),
				"gravity": Vector2(0.0, 22.0),
				"style": &"poison",
			}
		ElementType.Element.ARCANE:
			return {
				"core": Color(0.96, 0.86, 1.0, 1.0),
				"mid": Color(0.76, 0.42, 1.0, 1.0),
				"outer": Color(0.46, 0.18, 0.88, 0.9),
				"gravity": Vector2(0.0, -14.0),
				"style": &"arcane",
			}
	return {
		"core": Color.WHITE,
		"mid": Color.WHITE,
		"outer": Color(0.8, 0.8, 0.8, 0.8),
		"gravity": Vector2(0.0, -10.0),
		"style": &"generic",
	}
