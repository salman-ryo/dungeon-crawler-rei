@tool
extends RefCounted
class_name ElementType
## Defines the core RPG element enum and shared metadata (labels, colors, status mapping).

enum Element {
	PHYSICAL,
	FIRE,
	ICE,
	LIGHTNING,
	POISON,
	ARCANE,
}

const ALL_ELEMENTS: Array[Element] = [
	Element.PHYSICAL,
	Element.FIRE,
	Element.ICE,
	Element.LIGHTNING,
	Element.POISON,
	Element.ARCANE,
]

const ELEMENTAL_ONLY: Array[Element] = [
	Element.FIRE,
	Element.ICE,
	Element.LIGHTNING,
	Element.POISON,
	Element.ARCANE,
]


static func get_label(element: Element) -> String:
	match element:
		Element.PHYSICAL:
			return "Physical"
		Element.FIRE:
			return "Fire"
		Element.ICE:
			return "Ice"
		Element.LIGHTNING:
			return "Lightning"
		Element.POISON:
			return "Poison"
		Element.ARCANE:
			return "Arcane"
	return "Physical"


static func get_short_tag(element: Element) -> String:
	match element:
		Element.PHYSICAL:
			return "PHYS"
		Element.FIRE:
			return "FIRE"
		Element.ICE:
			return "ICE"
		Element.LIGHTNING:
			return "LTNG"
		Element.POISON:
			return "PSN"
		Element.ARCANE:
			return "ARC"
	return "PHYS"


static func get_color(element: Element) -> Color:
	match element:
		Element.PHYSICAL:
			return Color(0.96, 0.96, 0.96, 1.0)
		Element.FIRE:
			return Color(1.0, 0.45, 0.2, 1.0)
		Element.ICE:
			return Color(0.42, 0.88, 1.0, 1.0)
		Element.LIGHTNING:
			return Color(1.0, 0.88, 0.28, 1.0)
		Element.POISON:
			return Color(0.4, 0.9, 0.35, 1.0)
		Element.ARCANE:
			return Color(0.75, 0.45, 1.0, 1.0)
	return Color.WHITE
