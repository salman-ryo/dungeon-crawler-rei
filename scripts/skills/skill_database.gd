extends RefCounted
class_name SkillDatabase
## Central registry of all skills in the 3-branch skill tree.

const SkillDataScript = preload("res://scripts/skills/skill_data.gd")

static var _cache: Dictionary = {}
static var _ordered_ids: Array[StringName] = []


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return

	_register(_make_skill(
		&"dash", "Dash", "DSH",
		"Quick evade with invulnerability frames and enemy pass-through.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MOBILITY, 1, 3, 1, &"", 0,
		0, [0.45, 0.35, 0.25], Color(0.35, 0.85, 0.98, 1.0),
		[
			"Rank 1: 320 speed dash, 0.45s CD.",
			"Rank 2: 345 speed dash, 0.35s CD.",
			"Rank 3: 375 speed dash, 0.25s CD.",
		],
		"res://assets/sprites/ui/skills/dash.png"
	))
	_register(_make_skill(
		&"fleet_foot", "Fleet Foot", "FLT",
		"Passive: Increases Move Speed and reduces all active skill cooldowns.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 2, 3, 2, &"", 0,
		0, [], Color(0.45, 0.92, 0.72, 1.0),
		[
			"Rank 1: +8 SPD, -10% Skill CD.",
			"Rank 2: +16 SPD, -20% Skill CD.",
			"Rank 3: +24 SPD, -30% Skill CD.",
		]
	))
	_register(_make_skill(
		&"phantom_strike", "Phantom Strike", "PHN",
		"Dash forward through foes and unleash a guaranteed-crit wide slash.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MOBILITY, 3, 3, 4, &"fleet_foot", 1,
		12, [4.0, 3.4, 2.8], Color(0.68, 0.56, 1.0, 1.0),
		[
			"Rank 1: Dash + 1.8x crit slash (4.0s CD).",
			"Rank 2: Dash + 2.2x crit slash (3.4s CD).",
			"Rank 3: Dash + 2.7x crit slash (2.8s CD).",
		]
	))
	_register(_make_skill(
		&"shadow_step", "Shadow Step", "SHD",
		"Passive: Sharpens reflexes with bonus Move Speed and Crit Chance.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 4, 3, 5, &"phantom_strike", 1,
		0, [], Color(0.56, 0.48, 0.94, 1.0),
		[
			"Rank 1: +10 SPD, +3% CRIT.",
			"Rank 2: +20 SPD, +6% CRIT.",
			"Rank 3: +30 SPD, +10% CRIT.",
		]
	))
	_register(_make_skill(
		&"tempest_rush", "Tempest Rush", "TMP",
		"High-speed gale dash that erupts in a wide wind shockwave.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MOBILITY, 5, 3, 7, &"shadow_step", 1,
		18, [5.5, 4.8, 4.0], Color(0.42, 0.95, 0.88, 1.0),
		[
			"Rank 1: Gale dash + 64px burst, 2.0x ATK (5.5s CD).",
			"Rank 2: Gale dash + 72px burst, 2.5x ATK (4.8s CD).",
			"Rank 3: Gale dash + 80px burst, 3.1x ATK (4.0s CD).",
		]
	))

	_register(_make_skill(
		&"whirlwind_slash", "Whirlwind", "WHL",
		"Spin 360 degrees, striking all nearby enemies with strong knockback.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.BLADE_ARTS, 1, 3, 1, &"", 0,
		10, [3.5, 3.0, 2.5], Color(0.98, 0.56, 0.32, 1.0),
		[
			"Rank 1: 42px AoE, 1.5x ATK (3.5s CD).",
			"Rank 2: 48px AoE, 1.9x ATK (3.0s CD).",
			"Rank 3: 54px AoE, 2.3x ATK (2.5s CD).",
		]
	))
	_register(_make_skill(
		&"weapon_mastery", "Weapon Mastery", "WPN",
		"Passive: Permanently boosts Attack Damage and Attack Speed.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.BLADE_ARTS, 2, 3, 2, &"whirlwind_slash", 1,
		0, [], Color(0.96, 0.74, 0.32, 1.0),
		[
			"Rank 1: +3 ATK, +5% ASPD.",
			"Rank 2: +6 ATK, +10% ASPD.",
			"Rank 3: +10 ATK, +15% ASPD.",
		]
	))
	_register(_make_skill(
		&"shockwave_thrust", "Shockwave", "SHK",
		"Launch a piercing blade wave forward in your facing direction.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.BLADE_ARTS, 3, 3, 4, &"weapon_mastery", 1,
		16, [5.0, 4.2, 3.5], Color(1.0, 0.36, 0.36, 1.0),
		[
			"Rank 1: Piercing wave, 1.8x ATK (5.0s CD).",
			"Rank 2: Piercing wave, 2.2x ATK (4.2s CD).",
			"Rank 3: Piercing wave, 2.7x ATK (3.5s CD).",
		]
	))
	_register(_make_skill(
		&"battle_cry", "Battle Cry", "CRY",
		"Passive: Hardened combat spirit boosting Attack and Defense.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.BLADE_ARTS, 4, 3, 5, &"", 0,
		0, [], Color(0.95, 0.55, 0.25, 1.0),
		[
			"Rank 1: +5 ATK, +1 DEF.",
			"Rank 2: +10 ATK, +2 DEF.",
			"Rank 3: +16 ATK, +3 DEF.",
		]
	))
	_register(_make_skill(
		&"executioner", "Executioner", "EXE",
		"Crushing close-range cleave dealing massive damage and knockback.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.BLADE_ARTS, 5, 3, 7, &"battle_cry", 1,
		20, [6.0, 5.2, 4.4], Color(1.0, 0.24, 0.28, 1.0),
		[
			"Rank 1: 52px cleave, 2.5x ATK (6.0s CD).",
			"Rank 2: 58px cleave, 3.0x ATK (5.2s CD).",
			"Rank 3: 64px cleave, 3.6x ATK (4.4s CD).",
		]
	))

	_register(_make_skill(
		&"arcane_bolt", "Arcane Bolt", "ARC",
		"Fire a fast magic bolt that scales with INT and Attack.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE_GRIT, 1, 3, 1, &"", 0,
		8, [1.8, 1.5, 1.2], Color(0.38, 0.64, 1.0, 1.0),
		[
			"Rank 1: Magic bolt, 14 + INT*2 dmg (1.8s CD).",
			"Rank 2: Magic bolt, 20 + INT*3 dmg (1.5s CD).",
			"Rank 3: Magic bolt, 28 + INT*4 dmg (1.2s CD).",
		]
	))
	_register(_make_skill(
		&"mana_flow", "Mana Flow", "MNA",
		"Passive: Increases Max MP and adds passive MP regeneration.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.ARCANE_GRIT, 2, 3, 2, &"arcane_bolt", 1,
		0, [], Color(0.36, 0.88, 0.98, 1.0),
		[
			"Rank 1: +15 Max MP, +1.5 MP/s.",
			"Rank 2: +30 Max MP, +3.0 MP/s.",
			"Rank 3: +50 Max MP, +5.0 MP/s.",
		]
	))
	_register(_make_skill(
		&"frost_nova", "Frost Nova", "FRZ",
		"Unleash a freezing ring that damages and slows nearby enemies.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE_GRIT, 3, 3, 4, &"mana_flow", 1,
		18, [6.0, 5.2, 4.4], Color(0.58, 0.94, 1.0, 1.0),
		[
			"Rank 1: 58px frost burst + 2.0s slow (6.0s CD).",
			"Rank 2: 66px frost burst + 2.5s slow (5.2s CD).",
			"Rank 3: 74px frost burst + 3.0s slow (4.4s CD).",
		]
	))
	_register(_make_skill(
		&"iron_will", "Iron Will", "IRN",
		"Passive: Fortifies body and mind with bonus Max HP and Defense.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.ARCANE_GRIT, 4, 3, 3, &"", 0,
		0, [], Color(0.52, 0.85, 0.56, 1.0),
		[
			"Rank 1: +20 Max HP, +2 DEF.",
			"Rank 2: +40 Max HP, +4 DEF.",
			"Rank 3: +70 Max HP, +6 DEF.",
		]
	))
	_register(_make_skill(
		&"arcane_surge", "Arcane Surge", "SRG",
		"Detonate a massive arcane blast that scales strongly with INT.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE_GRIT, 5, 3, 7, &"iron_will", 1,
		22, [7.0, 6.0, 5.0], Color(0.5, 0.72, 1.0, 1.0),
		[
			"Rank 1: 72px blast, 28 + INT*4 dmg (7.0s CD).",
			"Rank 2: 80px blast, 38 + INT*5 dmg (6.0s CD).",
			"Rank 3: 90px blast, 50 + INT*6 dmg (5.0s CD).",
		]
	))


static func _register(skill: SkillDataScript) -> void:
	_cache[skill.id] = skill
	_ordered_ids.append(skill.id)


static func _make_skill(
	id: StringName,
	display_name: String,
	short_code: String,
	description: String,
	kind: int,
	branch: int,
	tier: int,
	max_rank: int,
	required_level: int,
	prerequisite_id: StringName,
	prerequisite_rank: int,
	mp_cost: int,
	cooldowns: Array[float],
	accent_color: Color,
	rank_descs: Array[String],
	icon_path: String = ""
) -> SkillDataScript:
	var s := SkillDataScript.new()
	s.id = id
	s.display_name = display_name
	s.short_code = short_code
	s.description = description
	s.kind = kind as SkillDataScript.SkillKind
	s.branch = branch as SkillDataScript.Branch
	s.tier = tier
	s.max_rank = max_rank
	s.required_level = required_level
	s.prerequisite_id = prerequisite_id
	s.prerequisite_rank = prerequisite_rank
	s.mp_cost = mp_cost
	s.cooldown_by_rank = cooldowns
	s.accent_color = accent_color
	s.rank_descriptions = rank_descs
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		s.icon = load(icon_path) as Texture2D
	return s


static func get_skill(id: StringName) -> SkillDataScript:
	_ensure_loaded()
	return _cache.get(id, null) as SkillDataScript


static func get_all_skills() -> Array[SkillDataScript]:
	_ensure_loaded()
	var result: Array[SkillDataScript] = []
	for id in _ordered_ids:
		var s: SkillDataScript = _cache.get(id, null) as SkillDataScript
		if s != null:
			result.append(s)
	return result


static func get_skills_for_branch(branch: int) -> Array[SkillDataScript]:
	_ensure_loaded()
	var result: Array[SkillDataScript] = []
	for id in _ordered_ids:
		var s: SkillDataScript = _cache.get(id, null) as SkillDataScript
		if s != null and s.branch == branch:
			result.append(s)
	result.sort_custom(func(a: SkillDataScript, b: SkillDataScript) -> bool: return a.tier < b.tier)
	return result
