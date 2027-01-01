extends RefCounted
class_name BestiaryRegistry
## Central compendium catalog for Monsters, Mutations (Elites, Elemental Variants & Mini-Bosses),
## and Calamities (Bosses). Purely read-only metadata joined at runtime with RecordsManager saves.

const EntryScript = preload("res://core/records/bestiary_entry_data.gd")
const VariantDataScript = preload("res://entities/enemies/enemy_variant_data.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")

const EXTRA_DESCRIPTIONS: Dictionary = {
	&"death_nova": {
		"label": "Death Nova",
		"desc": "Detonates in an elemental burst upon defeat, harming nearby foes.",
	},
	&"spread_shot": {
		"label": "Tri-Spread Volley",
		"desc": "Fires a 3-projectile fan instead of a single shot.",
	},
	&"ranged_throw": {
		"label": "Elemental Bolt",
		"desc": "Hurls ranged elemental bolts when pursuing from afar.",
	},
	&"shockwave_slam": {
		"label": "Shockwave Slam",
		"desc": "Unleashes an expanding radial shockwave on heavy melee strikes.",
	},
}

const MUTATION_STRAINS: Dictionary = {
	"ember": {
		"prefix": "Blazing",
		"element": ElementTypeScript.Element.FIRE,
		"profile": "res://data/combat/profiles/fire_affinity.tres",
		"tint": Color(1.0, 0.45, 0.25, 1.0),
		"lore": "Volatile flame courses through its frame, scorching strikes and leaving embers in its wake.",
	},
	"frost": {
		"prefix": "Frozen",
		"element": ElementTypeScript.Element.ICE,
		"profile": "res://data/combat/profiles/ice_affinity.tres",
		"tint": Color(0.55, 0.90, 1.0, 1.0),
		"lore": "Rime-chilled veins numb incoming blows and slow reckless challengers with frostbite.",
	},
	"storm": {
		"prefix": "Storm",
		"element": ElementTypeScript.Element.LIGHTNING,
		"profile": "res://data/combat/profiles/lightning_affinity.tres",
		"tint": Color(1.0, 0.90, 0.35, 1.0),
		"lore": "Crackling static accelerates its reflexes, turning ambushes into blinding lightning strikes.",
	},
	"venom": {
		"prefix": "Venomous",
		"element": ElementTypeScript.Element.POISON,
		"profile": "res://data/combat/profiles/poison_affinity.tres",
		"tint": Color(0.45, 0.95, 0.40, 1.0),
		"lore": "Saturated in caustic blight that festers on contact and lingers long after the wound.",
	},
	"arcane": {
		"prefix": "Arcane",
		"element": ElementTypeScript.Element.ARCANE,
		"profile": "res://data/combat/profiles/arcane_affinity.tres",
		"tint": Color(0.78, 0.48, 1.0, 1.0),
		"lore": "Warped by dungeon ley-lines, amplifying vitality and destabilizing defenses with eldritch force.",
	},
}

static var _cached_monsters: Dictionary = {}
static var _cached_mutations: Dictionary = {}
static var _cached_calamities: Dictionary = {}
static var _initialized: bool = false


static func _ensure_loaded() -> void:
	if _initialized:
		return
	_initialized = true
	_build_monsters()
	_build_mutations()
	_build_calamities()


static func get_monster_entry(entry_id: StringName) -> EntryScript:
	_ensure_loaded()
	return _cached_monsters.get(String(entry_id), null) as EntryScript


static func get_mutation_entry(entry_id: StringName) -> EntryScript:
	_ensure_loaded()
	return _cached_mutations.get(String(entry_id), null) as EntryScript


static func get_calamity_entry(entry_id: StringName) -> EntryScript:
	_ensure_loaded()
	return _cached_calamities.get(String(entry_id), null) as EntryScript


static func get_all_monster_entries() -> Array[EntryScript]:
	_ensure_loaded()
	var out: Array[EntryScript] = []
	for key in _cached_monsters.keys():
		out.append(_cached_monsters[key] as EntryScript)
	return out


static func get_all_mutation_entries() -> Array[EntryScript]:
	_ensure_loaded()
	var out: Array[EntryScript] = []
	for key in _cached_mutations.keys():
		out.append(_cached_mutations[key] as EntryScript)
	return out


static func get_all_calamity_entries() -> Array[EntryScript]:
	_ensure_loaded()
	var out: Array[EntryScript] = []
	for key in _cached_calamities.keys():
		out.append(_cached_calamities[key] as EntryScript)
	return out


static func get_extra_label(extra_id: StringName) -> String:
	var data: Dictionary = EXTRA_DESCRIPTIONS.get(extra_id, {}) as Dictionary
	if not data.is_empty():
		return String(data.get("label", String(extra_id)))
	return String(extra_id).capitalize()


static func get_extra_description(extra_id: StringName) -> String:
	var data: Dictionary = EXTRA_DESCRIPTIONS.get(extra_id, {}) as Dictionary
	return String(data.get("desc", "An anomalous combat mutation."))


static func get_tier_key(tier: int) -> String:
	match tier:
		VariantDataScript.Tier.ELEMENTAL_VARIANT:
			return "elemental"
		VariantDataScript.Tier.ELITE:
			return "elite"
		VariantDataScript.Tier.MINI_BOSS:
			return "mini_boss"
	return "normal"


static func get_tier_label(tier: int) -> String:
	match tier:
		VariantDataScript.Tier.ELEMENTAL_VARIANT:
			return "Elemental Mutation"
		VariantDataScript.Tier.ELITE:
			return "Elite Mutation"
		VariantDataScript.Tier.MINI_BOSS:
			return "Mini-Boss Mutation"
	return "Normal"


static func build_mutation_id(variant: VariantDataScript) -> StringName:
	if variant == null or variant.tier == VariantDataScript.Tier.NORMAL:
		return &""
	var strain: String = String(variant.variant_id)
	if strain.is_empty():
		strain = "arcane"
	return StringName("%s_%s" % [strain, get_tier_key(int(variant.tier))])


static func resolve_entry(category: StringName, entry_id: StringName, record_meta: Dictionary = {}) -> EntryScript:
	_ensure_loaded()
	match category:
		&"monsters":
			var m := get_monster_entry(entry_id)
			if m != null:
				return m
		&"mutations":
			var mut := get_mutation_entry(entry_id)
			if mut != null:
				return mut
		&"calamities":
			var cal := get_calamity_entry(entry_id)
			if cal != null:
				return cal

	var fallback := EntryScript.new()
	fallback.id = entry_id
	fallback.entry_kind = category
	fallback.display_name = String(record_meta.get("display_name", String(entry_id).capitalize()))
	fallback.family = String(record_meta.get("family", "Unknown"))
	fallback.base_hp = int(record_meta.get("max_hp", 60))
	fallback.base_attack = int(record_meta.get("attack", 10))
	fallback.lore = "Recorded in the field during dungeon exploration."
	return fallback


static func _build_monsters() -> void:
	# Slimes
	_add_m(&"slime_chromatic", "Chromatic Slime", "Slime", "res://entities/enemies/variants/slime/slime_chromatic.tscn",
		"res://data/enemies/sprite_frames/slime_chromatic.tres", "Ground", "Melee", 60, 10, 0, 50.0, "",
		["Oakhaven Outskirts", "Cavern"], "Gold & Tier 1 Chests",
		"An iridescent ooze drawn toward arcane disturbances near Oakhaven's gates.")
	_add_m(&"slime_honey", "Honey Slime", "Slime", "res://entities/enemies/variants/slime/slime_honey.tscn",
		"res://data/enemies/sprite_frames/slime_honey.tres", "Ground", "Melee", 60, 10, 0, 50.0, "",
		["Cavern"], "Gold & Tier 1 Chests",
		"Sweet-scented subterranean ooze that clings tenaciously to damp cavern stone.")
	_add_m(&"slime_acid", "Acid Slime", "Slime", "res://entities/enemies/variants/slime/slime_acid.tscn",
		"res://data/enemies/sprite_frames/slime_acid.tres", "Ground", "Melee", 60, 10, 0, 50.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket", "Cavern"], "Gold & Tier 1-2 Chests",
		"Bubbling green gel capable of corroding iron shields on prolonged contact.")
	_add_m(&"slime_ember", "Ember Slime", "Slime", "res://entities/enemies/variants/slime/slime_ember.tscn",
		"res://data/enemies/sprite_frames/slime_ember.tres", "Ground", "Melee", 60, 10, 0, 50.0, "res://data/combat/profiles/fire_affinity.tres",
		["Portal Breach", "Hell"], "Gold & Fire-touched Loot",
		"Superheated magma jelly that hisses whenever water droplets strike its core.")
	_add_m(&"slime_grape", "Grape Slime", "Slime", "res://entities/enemies/variants/slime/slime_grape.tscn",
		"res://data/enemies/sprite_frames/slime_grape.tres", "Ground", "Melee", 60, 10, 0, 50.0, "res://data/combat/profiles/arcane_affinity.tres",
		["Crypt", "Arcane Sanctum"], "Gold & Arcane Loot",
		"A mana-saturated slime shimmering with concentrated violet essence.")

	# Bats
	_add_m(&"bat_cave", "Cave Bat", "Bat", "res://entities/enemies/variants/bat/bat_cave.tscn",
		"res://data/enemies/sprite_frames/bat_cave.tres", "Flying", "Melee", 40, 10, 0, 75.0, "",
		["Cavern"], "Gold & Tier 1 Chests",
		"Swift winged hunter that swoops down from cavern ceilings; hard to strike mid-flight without jumping.")
	_add_m(&"bat_jade", "Jade Bat", "Bat", "res://entities/enemies/variants/bat/bat_jade.tscn",
		"res://data/enemies/sprite_frames/bat_jade.tres", "Flying", "Melee", 40, 10, 0, 75.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket", "Damp Mine"], "Gold & Venom Loot",
		"Emerald-winged flyer nesting in toxic groves, dipping its fangs in spore resin.")
	_add_m(&"bat_night", "Night Bat", "Bat", "res://entities/enemies/variants/bat/bat_night.tscn",
		"res://data/enemies/sprite_frames/bat_night.tres", "Flying", "Melee", 40, 10, 0, 75.0, "res://data/combat/profiles/arcane_affinity.tres",
		["Crypt", "Arcane Sanctum"], "Gold & Arcane Loot",
		"Silent dusk-hued bat whose echoing screeches resonate with arcane mana.")

	# Ghosts
	_add_m(&"ghost_bog", "Bog Ghost", "Ghost", "res://entities/enemies/variants/ghost/ghost_bog.tscn",
		"res://data/enemies/sprite_frames/ghost_bog.tres", "Ground", "Hybrid", 60, 10, 0, 65.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket", "Damp Mine"], "Gold & Tier 2 Chests",
		"A miasmic specter risen from stagnant mire, weaving between melee lunges and blight orbs.")
	_add_m(&"ghost_ember", "Ember Ghost", "Ghost", "res://entities/enemies/variants/ghost/ghost_ember.tscn",
		"res://data/enemies/sprite_frames/ghost_ember.tres", "Ground", "Ranged", 60, 10, 0, 65.0, "res://data/combat/profiles/fire_affinity.tres",
		["Hell", "Volcanic Depths"], "Gold & Fire Loot",
		"A restless spirit wreathed in cinder-light that pelts intruders with scorching wisps.")
	_add_m(&"ghost_shade", "Shade Ghost", "Ghost", "res://entities/enemies/variants/ghost/ghost_shade.tscn",
		"res://data/enemies/sprite_frames/ghost_shade.tres", "Ground", "Hybrid", 60, 10, 0, 65.0, "res://data/combat/profiles/ice_affinity.tres",
		["Crypt", "Deep Slate"], "Gold & Frost Loot",
		"A chilling apparition whose touch drains warmth and slows hasty footwork.")

	# Goblin Archers
	_add_m(&"goblin_archer_desert", "Desert Goblin Archer", "Goblin", "res://entities/enemies/variants/goblin_archer/goblin_archer_desert.tscn",
		"res://data/enemies/sprite_frames/goblin_archer_desert.tres", "Ground", "Ranged", 60, 10, 0, 55.0, "",
		["Cavern", "Ruins"], "Gold & Equipment Chests",
		"Nimble skirmisher trained to maintain distance and loose sharp bone-tipped arrows.")
	_add_m(&"goblin_archer_forest", "Forest Goblin Archer", "Goblin", "res://entities/enemies/variants/goblin_archer/goblin_archer_forest.tscn",
		"res://data/enemies/sprite_frames/goblin_archer_forest.tres", "Ground", "Ranged", 60, 10, 0, 55.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket"], "Gold & Poison Loot",
		"Camouflaged marksman coating every arrowhead in thicket nightshade sap.")
	_add_m(&"goblin_archer_dusk", "Dusk Goblin Archer", "Goblin", "res://entities/enemies/variants/goblin_archer/goblin_archer_dusk.tscn",
		"res://data/enemies/sprite_frames/goblin_archer_dusk.tres", "Ground", "Ranged", 60, 10, 0, 55.0, "res://data/combat/profiles/arcane_affinity.tres",
		["Arcane Sanctum", "Hell"], "Gold & High-Tier Chests",
		"Veteran sharpshooter firing mana-laced bolts across chaotic dungeon chambers.")

	# Ladybirds
	_add_m(&"ladybird_mint", "Mint Ladybird", "Ladybird", "res://entities/enemies/variants/ladybird/ladybird_mint.tscn",
		"res://data/enemies/sprite_frames/ladybird_mint.tres", "Ground", "Melee", 60, 10, 0, 60.0, "res://data/combat/profiles/ice_affinity.tres",
		["Cavern", "Glacial Pockets"], "Gold & Frost Loot",
		"Armored frost-shelled beetle that skitters rapidly across cold stone floors.")
	_add_m(&"ladybird_ruby", "Ruby Ladybird", "Ladybird", "res://entities/enemies/variants/ladybird/ladybird_ruby.tscn",
		"res://data/enemies/sprite_frames/ladybird_ruby.tres", "Ground", "Melee", 60, 10, 0, 60.0, "res://data/combat/profiles/fire_affinity.tres",
		["Volcanic Depths", "Hell"], "Gold & Fire Loot",
		"Crimson-carapaced beetle whose heated wing-cases crackle before a charge.")
	_add_m(&"ladybird_sun", "Sun Ladybird", "Ladybird", "res://entities/enemies/variants/ladybird/ladybird_sun.tscn",
		"res://data/enemies/sprite_frames/ladybird_sun.tres", "Ground", "Melee", 60, 10, 0, 60.0, "res://data/combat/profiles/lightning_affinity.tres",
		["Ruins", "Hell"], "Gold & Storm Loot",
		"Golden-spotted insect brimming with static sparks that dart toward metal armor.")

	# Mushrooms
	_add_m(&"mushroom_chanterelle", "Chanterelle Cap", "Mushroom", "res://entities/enemies/variants/mushroom/mushroom_chanterelle.tscn",
		"res://data/enemies/sprite_frames/mushroom_chanterelle.tres", "Ground", "Melee", 80, 10, 0, 42.0, "",
		["Cavern", "Forest Ruin"], "Gold & Consumable Chests",
		"Sturdy golden fungal brute that shrugs off light blows with spongy resilience.")
	_add_m(&"mushroom_inkcap", "Inkcap Shroom", "Mushroom", "res://entities/enemies/variants/mushroom/mushroom_inkcap.tscn",
		"res://data/enemies/sprite_frames/mushroom_inkcap.tres", "Ground", "Hybrid", 80, 10, 0, 42.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket", "Damp Mine"], "Gold & Venom Loot",
		"Dripping black-gilled fungus that launches spore bursts as well as heavy body slams.")
	_add_m(&"mushroom_moss", "Mossy Myconid", "Mushroom", "res://entities/enemies/variants/mushroom/mushroom_moss.tscn",
		"res://data/enemies/sprite_frames/mushroom_moss.tres", "Ground", "Melee", 80, 10, 0, 42.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket"], "Gold & Tier 2 Chests",
		"Overgrown fungal sentry whose mossy cap masks surprising brute strength.")

	# Rhino Beetles
	_add_m(&"rhino_beetle_mahogany", "Mahogany Rhino Beetle", "Rhino Beetle", "res://entities/enemies/variants/rhino_beetle/rhino_beetle_mahogany.tscn",
		"res://data/enemies/sprite_frames/rhino_beetle_mahogany.tres", "Ground", "Melee", 100, 15, 0, 45.0, "",
		["Cavern", "Deep Slate"], "Gold & Heavy Gear Chests",
		"Thick-plated horned charger built like a living battering ram.")
	_add_m(&"rhino_beetle_rose", "Rose Rhino Beetle", "Rhino Beetle", "res://entities/enemies/variants/rhino_beetle/rhino_beetle_rose.tscn",
		"res://data/enemies/sprite_frames/rhino_beetle_rose.tres", "Ground", "Melee", 100, 15, 0, 45.0, "res://data/combat/profiles/fire_affinity.tres",
		["Hell", "Volcanic Depths"], "Gold & Fire Gear",
		"Crimson-horned goliath whose heated shell blisters reckless melee attackers.")
	_add_m(&"rhino_beetle_scarab", "Scarab Rhino Beetle", "Rhino Beetle", "res://entities/enemies/variants/rhino_beetle/rhino_beetle_scarab.tscn",
		"res://data/enemies/sprite_frames/rhino_beetle_scarab.tres", "Ground", "Melee", 100, 15, 0, 45.0, "res://data/combat/profiles/lightning_affinity.tres",
		["Ancient Stone", "Hell"], "Gold & Storm Gear",
		"Iridescent guardian beetle that discharges stored lightning along its horn.")

	# Stag Beetles
	_add_m(&"stag_beetle_amethyst", "Amethyst Stag Beetle", "Stag Beetle", "res://entities/enemies/variants/stag_beetle/stag_beetle_amethyst.tscn",
		"res://data/enemies/sprite_frames/stag_beetle_amethyst.tres", "Ground", "Melee", 100, 15, 0, 48.0, "res://data/combat/profiles/arcane_affinity.tres",
		["Arcane Sanctum", "Hell"], "Gold & Arcane Gear",
		"Crystal-mandibled vanguard infused with dungeon mana.")
	_add_m(&"stag_beetle_emerald", "Emerald Stag Beetle", "Stag Beetle", "res://entities/enemies/variants/stag_beetle/stag_beetle_emerald.tscn",
		"res://data/enemies/sprite_frames/stag_beetle_emerald.tres", "Ground", "Melee", 100, 15, 0, 48.0, "res://data/combat/profiles/poison_affinity.tres",
		["Venom Thicket"], "Gold & Poison Gear",
		"Venom-tipped pincers crush shields while coating wounds in emerald toxin.")
	_add_m(&"stag_beetle_verdigris", "Verdigris Stag Beetle", "Stag Beetle", "res://entities/enemies/variants/stag_beetle/stag_beetle_verdigris.tscn",
		"res://data/enemies/sprite_frames/stag_beetle_verdigris.tres", "Ground", "Melee", 100, 15, 0, 48.0, "res://data/combat/profiles/ice_affinity.tres",
		["Cavern", "Deep Slate"], "Gold & Frost Gear",
		"Tarnished bronze-green beetle that thrives in freezing subterranean drafts.")

	# Legacy / Special Caster
	_add_m(&"mage", "Shadow Conjurer", "Arcane Caster", "res://entities/enemies/legacy/mage.tscn",
		"", "Ground", "Ranged", 200, 12, 0, 48.0, "res://data/combat/profiles/arcane_affinity.tres",
		["Arcane Sanctum", "Sanctuary Vaults"], "High-Value Chests & Gems",
		"A hooded sorcerer channeling forbidden dungeon sigils to repel trespassers.")


static func _build_mutations() -> void:
	var tier_configs: Array[Dictionary] = [
		{
			"tier": VariantDataScript.Tier.ELEMENTAL_VARIANT,
			"key": "elemental",
			"tier_label": "Elemental Mutation",
			"suffix": "Awakened",
			"hp": 1.35,
			"dmg": 1.15,
			"spd": 1.05,
			"armor": false,
			"extras": [],
		},
		{
			"tier": VariantDataScript.Tier.ELITE,
			"key": "elite",
			"tier_label": "Elite Mutation",
			"suffix": "Alpha",
			"hp": 2.0,
			"dmg": 1.35,
			"spd": 1.12,
			"armor": false,
			"extras": [&"ranged_throw", &"death_nova"],
		},
		{
			"tier": VariantDataScript.Tier.MINI_BOSS,
			"key": "mini_boss",
			"tier_label": "Mini-Boss Mutation",
			"suffix": "Abomination",
			"hp": 3.5,
			"dmg": 1.60,
			"spd": 1.18,
			"armor": true,
			"extras": [&"shockwave_slam", &"ranged_throw"],
		},
	]

	for strain_key in MUTATION_STRAINS.keys():
		var strain: Dictionary = MUTATION_STRAINS[strain_key] as Dictionary
		var prefix: String = String(strain.get("prefix", ""))
		for cfg in tier_configs:
			var id := StringName("%s_%s" % [strain_key, cfg["key"]])
			var e := EntryScript.new()
			e.id = id
			e.entry_kind = &"mutation"
			e.display_name = "%s %s" % [prefix, cfg["suffix"]]
			e.epithet = String(cfg["tier_label"])
			e.family = ElementTypeScript.get_label(int(strain["element"]) as ElementTypeScript.Element)
			e.elemental_profile_path = String(strain["profile"])
			e.mutation_tier = int(cfg["tier"])
			e.mutation_tier_label = String(cfg["tier_label"])
			e.hp_mult = float(cfg["hp"])
			e.dmg_mult = float(cfg["dmg"])
			e.spd_mult = float(cfg["spd"])
			e.super_armor = bool(cfg["armor"])
			e.tint_color = strain["tint"] as Color
			for ex in (cfg["extras"] as Array):
				e.default_extras.append(ex as StringName)
			e.lore = String(strain["lore"])
			e.loot_hint = "Higher-rarity chests, bonus EXP & Gold"
			_cached_mutations[String(id)] = e

	# Standalone Mini-Boss species (non-floor-boss Orc encounters)
	var orc_mb := EntryScript.new()
	orc_mb.id = &"orc_miniboss"
	orc_mb.entry_kind = &"mutation"
	orc_mb.display_name = "Orc Ravager"
	orc_mb.epithet = "Mini-Boss"
	orc_mb.family = "Orc"
	orc_mb.scene_path = "res://entities/enemies/legacy/orc.tscn"
	orc_mb.domain_label = "Ground"
	orc_mb.attack_style = "Melee"
	orc_mb.base_hp = 200
	orc_mb.base_attack = 16
	orc_mb.base_speed = 20.0
	orc_mb.mutation_tier = VariantDataScript.Tier.MINI_BOSS
	orc_mb.mutation_tier_label = "Mini-Boss"
	orc_mb.hp_mult = 1.0
	orc_mb.dmg_mult = 1.0
	orc_mb.spd_mult = 1.0
	orc_mb.super_armor = false
	orc_mb.habitats = PackedStringArray(["Venom Thicket", "Hell Escort Squads"])
	orc_mb.loot_hint = "Rare & Epic Treasure Chests"
	orc_mb.lore = "Massive scarred vanguard of the dungeon depths, towering over lesser packs and shattering careless guards."
	_cached_mutations["orc_miniboss"] = orc_mb


static func _build_calamities() -> void:
	var dragon := EntryScript.new()
	dragon.id = &"dragon_boss"
	dragon.entry_kind = &"calamity"
	dragon.display_name = "Pyreclaw"
	dragon.epithet = "The Ash-Wing Sovereign"
	dragon.family = "Elder Wyrm"
	dragon.scene_path = "res://entities/enemies/bosses/dragon_boss.tscn"
	dragon.domain_label = "Winged Sovereign"
	dragon.attack_style = "Ranged / Siege"
	dragon.base_hp = 400
	dragon.base_attack = 18
	dragon.base_defense = 4
	dragon.base_speed = 48.0
	dragon.elemental_profile_path = "res://data/combat/profiles/dragon_boss_profile.tres"
	dragon.habitats = PackedStringArray(["Hell (Floor Boss)", "Deep Sanctum"])
	dragon.loot_hint = "Multiple Rare / Epic / Legendary Treasure Chests"
	dragon.signature_moves = PackedStringArray([
		"Draconic Ember Volley — Fires high-velocity searing firebolts across the arena.",
		"Sovereign Flight — Pivots effortlessly between aerial flanks to maintain firing angles.",
		"Ashen Hide — Resists 60% Fire damage and shrugs off Burn & Shock, but suffers +50% Ice damage.",
	])
	dragon.lore = "An ancient cinder-scaled wyrm slumbering beneath the volcanic crust. Its awakening scorches entire sanctums in molten ash, demanding ice-tempered steel and disciplined evasion."
	_cached_calamities["dragon_boss"] = dragon

	var orc_lord := EntryScript.new()
	orc_lord.id = &"orc"
	orc_lord.entry_kind = &"calamity"
	orc_lord.display_name = "Grommash"
	orc_lord.epithet = "Ironjaw, Floor Warden"
	orc_lord.family = "Warlord"
	orc_lord.scene_path = "res://entities/enemies/legacy/orc.tscn"
	orc_lord.domain_label = "Armored Juggernaut"
	orc_lord.attack_style = "Heavy Melee"
	orc_lord.base_hp = 200
	orc_lord.base_attack = 16
	orc_lord.base_defense = 2
	orc_lord.base_speed = 20.0
	orc_lord.habitats = PackedStringArray(["Venom Thicket (Floor Boss)"])
	orc_lord.loot_hint = "Multiple Tiered Treasure Chests & Zone Portal Unlock"
	orc_lord.signature_moves = PackedStringArray([
		"Crushing Cleave — Wide, heavy overhead swing that punishes greedy close-quarters combos.",
		"Warden's Endurance — Deep vitality pool built to outlast reckless brawlers.",
		"Zone Mutation — In deeper realms such as Venom Thicket, manifests with Elite elemental infusions.",
	])
	orc_lord.lore = "A towering warlord claiming the lowest chambers of the upper dungeons. Defeating Ironjaw breaks the floor seal and opens the way to deeper realms."
	_cached_calamities["orc"] = orc_lord

	var slime_lord := EntryScript.new()
	slime_lord.id = &"slime_boss"
	slime_lord.entry_kind = &"calamity"
	slime_lord.display_name = "Crystallis"
	slime_lord.epithet = "The Prism-Core Sovereign"
	slime_lord.family = "Royal Ooze"
	slime_lord.scene_path = "res://entities/enemies/bosses/slime_boss/slime_boss.tscn"
	slime_lord.sprite_frames_path = "res://data/enemies/sprite_frames/slime_boss.tres"
	slime_lord.domain_label = "Gelatinous Sovereign"
	slime_lord.attack_style = "Magic-Break / Splitting"
	slime_lord.base_hp = 1118
	slime_lord.base_attack = 16
	slime_lord.base_defense = 0
	slime_lord.base_speed = 42.0
	slime_lord.elemental_profile_path = "res://data/combat/profiles/slime_boss_armored.tres"
	slime_lord.habitats = PackedStringArray(["Cavern (Floor Boss)"])
	slime_lord.loot_hint = "Multiple Tiered Treasure Chests, Town Scroll & Venom Thicket Unlock"
	slime_lord.signature_moves = PackedStringArray([
		"Crystal Shell — Immune to pure physical blows until shattered by Magic or Elemental damage, exposing its core for 6s.",
		"Gelatinous Leap Slam — Rockets skyward and crashes down in a telegraphed arcane shockwave.",
		"Slingshot Bounce & Globules — Ricochets off cavern walls and spits acidic globules that leave slowing floor puddles.",
		"Recursive Mitosis — Splits 1 → 2 → 4 → 8 down to normal slime size; every split attacks physically.",
	])
	slime_lord.lore = "A colossal cobalt ooze housing a radiant arcane prism deep within the Cavern's lowest chamber. Steel rebounds harmlessly from its crystal carapace until magic shatters the shell, unleashing a relentless dividing swarm."
	_cached_calamities["slime_boss"] = slime_lord


static func _add_m(
	p_id: StringName,
	p_name: String,
	p_family: String,
	p_scene: String,
	p_frames: String,
	p_domain: String,
	p_style: String,
	p_hp: int,
	p_atk: int,
	p_def: int,
	p_spd: float,
	p_profile: String,
	p_habitats: Array,
	p_loot: String,
	p_lore: String
) -> void:
	var e := EntryScript.new()
	e.id = p_id
	e.entry_kind = &"monster"
	e.display_name = p_name
	e.family = p_family
	e.scene_path = p_scene
	e.sprite_frames_path = p_frames
	e.domain_label = p_domain
	e.attack_style = p_style
	e.base_hp = p_hp
	e.base_attack = p_atk
	e.base_defense = p_def
	e.base_speed = p_spd
	e.elemental_profile_path = p_profile
	var hab := PackedStringArray()
	for h in p_habitats:
		hab.append(String(h))
	e.habitats = hab
	e.loot_hint = p_loot
	e.lore = p_lore
	_cached_monsters[String(p_id)] = e
