extends RefCounted
class_name SkillDatabase
## Central registry of all Arcuz 2 style skills across 4 branches + Armor Set Bonus skills.

const SkillDataScript = preload("res://skills/skill_data.gd")
const ElementType = preload("res://combat/element_type.gd")

static var _cache: Dictionary = {}
static var _ordered_ids: Array[StringName] = []


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return

	# =========================================================================
	# BRANCH 1: MOBILITY & SURVIVAL (Keep Dash intact in Tier 1!)
	# =========================================================================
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
		"res://assets/art/ui/skills/dash.png"
	))
	_register(_make_skill(
		&"sprint", "Sprint", "SPR",
		"Temporarily increases Move Speed and Attack Speed for a short duration.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MOBILITY, 2, 3, 1, &"dash", 1,
		10, [10.0, 9.0, 8.0], Color(0.38, 0.92, 0.65, 1.0),
		[
			"Rank 1: +25% SPD, +15% ASPD for 5s (10s CD).",
			"Rank 2: +35% SPD, +22% ASPD for 6s (9s CD).",
			"Rank 3: +45% SPD, +30% ASPD for 7s (8s CD).",
		],
		"res://assets/art/ui/skills/sprint.png"
	))
	_register(_make_skill(
		&"inner_strength", "Inner Strength", "INR",
		"Passively increases HP and MP regeneration per second.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 2, 3, 3, &"", 0,
		0, [], Color(0.95, 0.42, 0.52, 1.0),
		[
			"Rank 1: +0.8 HP/s, +1.2 MP/s.",
			"Rank 2: +1.6 HP/s, +2.4 MP/s.",
			"Rank 3: +2.4 HP/s, +3.6 MP/s.",
		],
		"res://assets/art/ui/skills/inner_strength.png"
	))
	_register(_make_skill(
		&"heroic_stamina", "Heroic Stamina", "STM",
		"Increases max inventory carry capacity and stamina reserves.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 3, 3, 4, &"inner_strength", 1,
		0, [], Color(0.88, 0.68, 0.32, 1.0),
		[
			"Rank 1: +4 Inventory Slots.",
			"Rank 2: +8 Inventory Slots.",
			"Rank 3: +12 Inventory Slots.",
		],
		"res://assets/art/ui/skills/heroic_stamina.png"
	))
	_register(_make_skill(
		&"enlightenment", "Enlightenment", "ENL",
		"Grants +5 to all core attributes (STR, AGI, VIT, INT) per rank.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 4, 3, 6, &"heroic_stamina", 1,
		0, [], Color(0.55, 0.88, 1.0, 1.0),
		[
			"Rank 1: +5 to all core attributes.",
			"Rank 2: +10 to all core attributes.",
			"Rank 3: +15 to all core attributes.",
		],
		"res://assets/art/ui/skills/enlightenment.png"
	))
	_register(_make_skill(
		&"deflection", "Deflection", "DEF",
		"Enter a defensive stance redirecting HP damage to MP; timed perfect blocks restore HP/MP and stagger foes.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MOBILITY, 5, 3, 7, &"sprint", 1,
		8, [6.0, 5.0, 4.0], Color(0.45, 0.72, 0.98, 1.0),
		[
			"Rank 1: 2.0s guard stance, 0.35s perfect-block window (6s CD).",
			"Rank 2: 2.5s guard stance, 0.45s perfect-block window (5s CD).",
			"Rank 3: 3.0s guard stance, 0.55s perfect-block window (4s CD).",
		],
		"res://assets/art/ui/skills/deflection.png",
		SkillDataScript.WeaponReq.SHIELD
	))
	_register(_make_skill(
		&"damage_reflection", "Damage Reflection", "RFL",
		"Chance when blocking or taking melee hits to reflect physical damage back to the attacker.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MOBILITY, 6, 3, 9, &"deflection", 1,
		0, [], Color(0.78, 0.48, 0.98, 1.0),
		[
			"Rank 1: 25% chance to reflect 40% physical damage.",
			"Rank 2: 40% chance to reflect 65% physical damage.",
			"Rank 3: 55% chance to reflect 90% physical damage.",
		],
		"res://assets/art/ui/skills/damage_reflection.png"
	))

	# =========================================================================
	# BRANCH 2: COMBAT TACTICS & FINESSE
	# =========================================================================
	_register(_make_skill(
		&"charge_slash", "Charge Slash", "CHG",
		"Hold basic attack to charge a heavy strike dealing bonus damage and armor/guard break.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.COMBAT, 1, 2, 1, &"", 0,
		0, [], Color(1.0, 0.76, 0.28, 1.0),
		[
			"Rank 1: Charge attack deals 1.8x DMG + armor stagger.",
			"Rank 2: Charge attack deals 2.4x DMG + heavy armor break.",
		],
		"res://assets/art/ui/skills/charge_slash.png"
	))
	_register(_make_skill(
		&"assassin", "Assassin", "ASN",
		"Deals bonus critical/backstab damage when hitting enemies from behind.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.COMBAT, 2, 3, 3, &"charge_slash", 1,
		0, [], Color(0.68, 0.38, 0.88, 1.0),
		[
			"Rank 1: +35% backstab damage, +10% backstab crit.",
			"Rank 2: +60% backstab damage, +20% backstab crit.",
			"Rank 3: +90% backstab damage, +30% backstab crit.",
		],
		"res://assets/art/ui/skills/assassin.png"
	))
	_register(_make_skill(
		&"backstab", "Backstab", "BST",
		"Teleports behind the nearest target in range and executes 1 / 3 / 6 rapid strikes.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.COMBAT, 3, 3, 5, &"assassin", 1,
		14, [5.5, 4.8, 4.0], Color(0.95, 0.32, 0.48, 1.0),
		[
			"Rank 1: Blink behind target + 1 heavy strike (5.5s CD).",
			"Rank 2: Blink behind target + 3 rapid strikes (4.8s CD).",
			"Rank 3: Blink behind target + 6 rapid strikes (4.0s CD).",
		],
		"res://assets/art/ui/skills/backstab.png"
	))
	_register(_make_skill(
		&"battle_frenzy", "Battle Frenzy", "FRZ",
		"Chance on melee hit to trigger a temporary Frenzy buff (+Attack Speed & Damage).",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.COMBAT, 4, 3, 6, &"backstab", 1,
		0, [], Color(1.0, 0.48, 0.22, 1.0),
		[
			"Rank 1: 18% on-hit chance -> +20% ASPD, +15% ATK for 4s.",
			"Rank 2: 30% on-hit chance -> +30% ASPD, +25% ATK for 5s.",
			"Rank 3: 45% on-hit chance -> +40% ASPD, +35% ATK for 6s.",
		],
		"res://assets/art/ui/skills/battle_frenzy.png"
	))
	_register(_make_skill(
		&"berserk", "Berserk", "BRK",
		"Doubles physical attack power for a short duration while reducing defense by 50%.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.COMBAT, 5, 3, 8, &"battle_frenzy", 1,
		16, [12.0, 10.5, 9.0], Color(0.96, 0.2, 0.22, 1.0),
		[
			"Rank 1: +100% ATK, -50% DEF for 5s (12s CD).",
			"Rank 2: +100% ATK, -50% DEF for 7s (10.5s CD).",
			"Rank 3: +100% ATK, -50% DEF for 9s (9s CD).",
		],
		"res://assets/art/ui/skills/berserk.png"
	))
	_register(_make_skill(
		&"divine_blessing", "Divine Blessing", "DIV",
		"Guarantees maximum damage rolls and bonus armor shred on all attacks for a short duration.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.COMBAT, 6, 3, 10, &"berserk", 1,
		22, [15.0, 13.0, 11.0], Color(1.0, 0.86, 0.34, 1.0),
		[
			"Rank 1: Max damage + 30% armor shred for 5s (15s CD).",
			"Rank 2: Max damage + 45% armor shred for 7s (13s CD).",
			"Rank 3: Max damage + 60% armor shred for 9s (11s CD).",
		],
		"res://assets/art/ui/skills/divine_blessing.png"
	))

	# =========================================================================
	# BRANCH 3: WEAPON MASTERY & BLADE ARTS
	# =========================================================================
	_register(_make_skill(
		&"sword_proficiency", "Sword Proficiency", "SWP",
		"Increases damage and attack speed when wielding swords.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 1, 3, 1, &"", 0,
		0, [], Color(0.72, 0.82, 0.96, 1.0),
		[
			"Rank 1: +10% Sword DMG, +6% ASPD.",
			"Rank 2: +20% Sword DMG, +12% ASPD.",
			"Rank 3: +32% Sword DMG, +18% ASPD.",
		],
		"res://assets/art/ui/skills/sword_proficiency.png",
		SkillDataScript.WeaponReq.SWORD
	))
	_register(_make_skill(
		&"sword_lunge", "Sword Lunge", "SWL",
		"Passive: unlocks the 4th Sword combo hit — Piercing Lunge Thrust.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 2, 3, 3, &"sword_proficiency", 1,
		0, [], Color(0.45, 0.84, 1.0, 1.0),
		[
			"Rank 1: 4th hit Piercing Thrust (32px lunge, 1.45x DMG).",
			"Rank 2: 4th hit Piercing Thrust (38px lunge, 1.60x DMG).",
			"Rank 3: 4th hit Piercing Thrust (44px lunge, 1.75x DMG).",
		],
		"res://assets/art/ui/skills/sword_lunge.png",
		SkillDataScript.WeaponReq.SWORD,
		&"sword_final_blow"
	))
	_register(_make_skill(
		&"sword_final_blow", "Sword Final Blow", "SWF",
		"Passive: unlocks the 5th Sword combo hit — Super Thrust (piercing dash through enemies).",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 3, 3, 5, &"sword_lunge", 1,
		0, [], Color(1.0, 0.58, 0.3, 1.0),
		[
			"Rank 1: 5th hit Super Thrust (96px dash-through, 1.75x DMG).",
			"Rank 2: 5th hit Super Thrust (112px dash-through, 2.05x DMG).",
			"Rank 3: 5th hit Super Thrust (128px dash-through, 2.35x DMG).",
		],
		"res://assets/art/ui/skills/sword_final_blow.png",
		SkillDataScript.WeaponReq.SWORD
	))

	_register(_make_skill(
		&"axe_proficiency", "Axe Proficiency", "AXP",
		"Increases damage and attack speed when wielding axes.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 1, 3, 1, &"", 0,
		0, [], Color(0.86, 0.58, 0.38, 1.0),
		[
			"Rank 1: +12% Axe DMG, +5% ASPD.",
			"Rank 2: +24% Axe DMG, +10% ASPD.",
			"Rank 3: +38% Axe DMG, +15% ASPD.",
		],
		"res://assets/art/ui/skills/axe_proficiency.png",
		SkillDataScript.WeaponReq.AXE
	))
	_register(_make_skill(
		&"axe_reaper", "Axe Reaper", "AXR",
		"Passive: unlocks the 4th Axe combo hit — 360° Reaper Spin Cleave.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 2, 3, 3, &"axe_proficiency", 1,
		0, [], Color(0.96, 0.38, 0.26, 1.0),
		[
			"Rank 1: 4th hit 360° Reaper Spin (1.90x DMG, 2.5x armor break).",
			"Rank 2: 4th hit 360° Reaper Spin (2.05x DMG, 2.7x armor break).",
			"Rank 3: 4th hit 360° Reaper Spin (2.20x DMG, 2.9x armor break).",
		],
		"res://assets/art/ui/skills/axe_reaper.png",
		SkillDataScript.WeaponReq.AXE,
		&"axe_final_blow"
	))
	_register(_make_skill(
		&"axe_final_blow", "Axe Final Blow", "AXF",
		"Passive: unlocks the 5th Axe combo hit — Leap Slam (airborne jump into 360° shockwave pushback).",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 3, 3, 5, &"axe_reaper", 1,
		0, [], Color(1.0, 0.32, 0.2, 1.0),
		[
			"Rank 1: 5th hit Leap Slam (76px 360° shockwave, 2.1x DMG).",
			"Rank 2: 5th hit Leap Slam (84px 360° shockwave, 2.45x DMG).",
			"Rank 3: 5th hit Leap Slam (92px 360° shockwave, 2.8x DMG).",
		],
		"res://assets/art/ui/skills/axe_final_blow.png",
		SkillDataScript.WeaponReq.AXE
	))

	_register(_make_skill(
		&"falchion_proficiency", "Falchion Proficiency", "FLP",
		"Increases damage and attack speed when wielding falchions/curved blades.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 1, 3, 1, &"", 0,
		0, [], Color(0.58, 0.9, 0.72, 1.0),
		[
			"Rank 1: +10% Falchion DMG, +8% ASPD.",
			"Rank 2: +20% Falchion DMG, +16% ASPD.",
			"Rank 3: +30% Falchion DMG, +24% ASPD.",
		],
		"res://assets/art/ui/skills/falchion_proficiency.png",
		SkillDataScript.WeaponReq.FALCHION
	))
	_register(_make_skill(
		&"falchion_flurry", "Falchion Flurry", "FLF",
		"Passive: unlocks the 4th combo hit for Blades/Falchions and boosts its damage.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 2, 3, 3, &"falchion_proficiency", 1,
		0, [], Color(0.36, 0.92, 0.84, 1.0),
		[
			"Rank 1: Expands Blade combo to 4 hits (+10% 4th-hit DMG).",
			"Rank 2: 4th-hit DMG +25%.",
			"Rank 3: 4th-hit DMG +40%.",
		],
		"res://assets/art/ui/skills/falchion_flurry.png",
		SkillDataScript.WeaponReq.FALCHION,
		&"falchion_final_blow"
	))
	_register(_make_skill(
		&"falchion_final_blow", "Falchion Final Blow", "FLB",
		"Passive: unlocks the 5th Blade combo hit — Crescent Flurry (rapid multi-hit burst).",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 3, 3, 5, &"falchion_flurry", 1,
		0, [], Color(0.52, 1.0, 0.65, 1.0),
		[
			"Rank 1: 5th hit Crescent Flurry (2 rapid slashes).",
			"Rank 2: 5th hit Crescent Flurry (3 rapid slashes).",
			"Rank 3: 5th hit Crescent Flurry (4 rapid slashes).",
		],
		"res://assets/art/ui/skills/falchion_final_blow.png",
		SkillDataScript.WeaponReq.FALCHION
	))

	_register(_make_skill(
		&"dual_wield", "Dual Wield", "DWL",
		"Allows equipping two one-handed weapons, increasing attack speed and scaling off-hand damage while slightly lowering defense.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 4, 3, 6, &"", 0,
		0, [], Color(0.92, 0.72, 0.36, 1.0),
		[
			"Rank 1: +10% ASPD, 45% off-hand DMG, -15% DEF.",
			"Rank 2: +15% ASPD, 65% off-hand DMG, -15% DEF.",
			"Rank 3: +20% ASPD, 85% off-hand DMG, -15% DEF.",
		],
		"res://assets/art/ui/skills/dual_wield.png",
		SkillDataScript.WeaponReq.DUAL_WIELD
	))
	_register(_make_skill(
		&"cross_slash", "Cross Slash", "CRS",
		"When dual-wielding, strikes with both weapons simultaneously for amplified burst damage.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.WEAPONRY, 5, 3, 8, &"dual_wield", 1,
		0, [], Color(1.0, 0.48, 0.56, 1.0),
		[
			"Rank 1: 20% proc -> dual-strike 1.6x burst.",
			"Rank 2: 30% proc -> dual-strike 2.0x burst.",
			"Rank 3: 42% proc -> dual-strike 2.4x burst.",
		],
		"res://assets/art/ui/skills/cross_slash.png",
		SkillDataScript.WeaponReq.DUAL_WIELD
	))
	_register(_make_skill(
		&"hurricane", "Hurricane", "HUR",
		"Spinning AoE slash hitting all surrounding enemies; higher ranks add knockback.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.WEAPONRY, 4, 3, 5, &"", 0,
		12, [4.0, 3.4, 2.8], Color(1.0, 0.64, 0.28, 1.0),
		[
			"Rank 1: 44px spin, 1.5x ATK (4.0s CD).",
			"Rank 2: 52px spin, 1.9x ATK + knockback (3.4s CD).",
			"Rank 3: 60px spin, 2.4x ATK + strong knockback (2.8s CD).",
		],
		"res://assets/art/ui/skills/hurricane.png"
	))
	_register(_make_skill(
		&"blade_storm", "Blade Storm", "BST",
		"High-damage sustained whirlwind slash that shreds enemy armor and knocks back nearby enemies.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.WEAPONRY, 6, 3, 9, &"hurricane", 1,
		20, [7.5, 6.5, 5.5], Color(1.0, 0.34, 0.38, 1.0),
		[
			"Rank 1: 58px storm, 3 hits x 1.1x ATK + armor shred (7.5s CD).",
			"Rank 2: 66px storm, 4 hits x 1.2x ATK + armor shred (6.5s CD).",
			"Rank 3: 74px storm, 5 hits x 1.3x ATK + armor shred (5.5s CD).",
		],
		"res://assets/art/ui/skills/blade_storm.png"
	))
	_register(_make_skill(
		&"dimension_sever", "Dimension Sever", "DSV",
		"Ultimate: Briefly slows nearby enemies and dims the arena while blinking between targets to etch dimensional tear lines that detonate simultaneously.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.WEAPONRY, 7, 3, 12, &"blade_storm", 1,
		30, [15.0, 13.0, 11.0], Color(0.55, 0.92, 1.0, 1.0),
		[
			"Rank 1: Up to 4 targets in 140px, simultaneous tear burst (15s CD).",
			"Rank 2: Up to 6 targets in 155px, amplified tear burst (13s CD).",
			"Rank 3: Up to 9 targets in 175px, lethal critical tear burst (11s CD).",
		],
		"res://assets/art/ui/skills/dimension_sever.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE,
		[2, 2, 3]
	))

	# =========================================================================
	# BRANCH 4: ARCANE & ELEMENTAL ARTS
	# =========================================================================
	_register(_make_skill(
		&"force_wave", "Force Wave", "FWV",
		"Launches a forward-traveling crescent energy wave from the player's weapon.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 1, 3, 1, &"", 0,
		8, [2.2, 1.8, 1.5], Color(0.42, 0.68, 1.0, 1.0),
		[
			"Rank 1: Crescent wave, 16 + INT*2 dmg (2.2s CD).",
			"Rank 2: Crescent wave, 24 + INT*3 dmg (1.8s CD).",
			"Rank 3: Crescent wave, 34 + INT*4 dmg (1.5s CD).",
		],
		"res://assets/art/ui/skills/force_wave.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE
	))
	_register(_make_skill(
		&"force_globe", "Force Globe", "FGL",
		"Detonates an expanding sphere of arcane energy around the player, damaging and pushing back nearby foes.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 2, 3, 3, &"force_wave", 1,
		14, [5.0, 4.3, 3.6], Color(0.58, 0.48, 1.0, 1.0),
		[
			"Rank 1: 60px pushback sphere, 22 + INT*2 dmg (5.0s CD).",
			"Rank 2: 70px pushback sphere, 32 + INT*3 dmg (4.3s CD).",
			"Rank 3: 82px pushback sphere, 44 + INT*4 dmg (3.6s CD).",
		],
		"res://assets/art/ui/skills/force_globe.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE
	))
	_register(_make_skill(
		&"elemental_wave", "Elemental Wave", "ELW",
		"Fires a 3-way spread of elemental waves matching your equipped weapon element (defaults to Fire).",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 3, 3, 5, &"force_globe", 1,
		16, [5.5, 4.8, 4.0], Color(1.0, 0.54, 0.28, 1.0),
		[
			"Rank 1: 3-way wave, 18 + INT*2 dmg each (5.5s CD).",
			"Rank 2: 3-way wave, 26 + INT*3 dmg each (4.8s CD).",
			"Rank 3: 3-way wave, 36 + INT*4 dmg each (4.0s CD).",
		],
		"res://assets/art/ui/skills/elemental_wave.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.FIRE
	))
	_register(_make_skill(
		&"fire_elemental", "Fire Elemental", "FEL",
		"Summons 3 orbiting fire orbs around the player that continuously damage and Burn nearby enemies.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 4, 3, 7, &"elemental_wave", 1,
		20, [10.0, 8.5, 7.0], Color(1.0, 0.42, 0.16, 1.0),
		[
			"Rank 1: 3 fire orbs for 6s, Burn on hit (10s CD).",
			"Rank 2: 3 fire orbs for 8s, stronger Burn (8.5s CD).",
			"Rank 3: 3 fire orbs for 10s, high Burn DPS (7.0s CD).",
		],
		"res://assets/art/ui/skills/fire_elemental.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.FIRE
	))
	_register(_make_skill(
		&"summon_storm", "Summon Storm", "STM",
		"Summons an autonomous storm wisp that chases nearby enemies and strikes with Lightning (chance to Shock).",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 5, 3, 8, &"fire_elemental", 1,
		22, [12.0, 10.5, 9.0], Color(1.0, 0.88, 0.28, 1.0),
		[
			"Rank 1: Storm wisp for 7s, Shock bolts (12s CD).",
			"Rank 2: Storm wisp for 9s, faster bolts (10.5s CD).",
			"Rank 3: Storm wisp for 11s, high-volt Shock (9s CD).",
		],
		"res://assets/art/ui/skills/summon_storm.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.LIGHTNING
	))
	_register(_make_skill(
		&"guardian", "Guardian", "GRD",
		"Summons a protective spirit barrier that orbits the player and absorbs incoming damage up to a cap.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 6, 3, 10, &"summon_storm", 1,
		24, [14.0, 12.0, 10.0], Color(0.45, 0.88, 1.0, 1.0),
		[
			"Rank 1: Barrier absorbs up to 35 + INT*2 DMG for 8s (14s CD).",
			"Rank 2: Barrier absorbs up to 55 + INT*3 DMG for 10s (12s CD).",
			"Rank 3: Barrier absorbs up to 80 + INT*4 DMG for 12s (10s CD).",
		],
		"res://assets/art/ui/skills/guardian.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE
	))
	_register(_make_skill(
		&"abyssal_singularity", "Abyssal Singularity", "ABS",
		"Ultimate (Ground Target): Opens a void vortex that pulls enemies inward, marks them, and violently implodes.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 7, 3, 10, &"force_globe", 2,
		28, [14.0, 12.0, 10.0], Color(0.68, 0.36, 1.0, 1.0),
		[
			"Rank 1: 88px vortex for 2.2s, pulls & marks foes + implosion (14s CD).",
			"Rank 2: 88px vortex for 2.6s, stronger pull & +15% implosion/target (12s CD).",
			"Rank 3: 88px vortex for 3.0s, heavy crush & massive implosion (10s CD).",
		],
		"res://assets/art/ui/skills/abyssal_singularity.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE,
		[2, 2, 3], true, 88.0, 160.0
	))
	_register(_make_skill(
		&"starfall_cataclysm", "Starfall Cataclysm", "SFC",
		"Ultimate (Ground Target): Calls down staggered meteors from space across the target area, burning foes and leaving magma pools.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.ARCANE, 7, 3, 12, &"guardian", 1,
		34, [16.0, 14.0, 12.0], Color(1.0, 0.44, 0.14, 1.0),
		[
			"Rank 1: 3 space meteors over 78px + burning magma pools (16s CD).",
			"Rank 2: 5 space meteors over 78px + heavy Burn & magma pools (14s CD).",
			"Rank 3: 7 space meteors over 78px + armor-melting magma pools (12s CD).",
		],
		"res://assets/art/ui/skills/starfall_cataclysm.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.FIRE,
		[3, 2, 3], true, 78.0, 175.0
	))

	# =========================================================================
	# BRANCH 5: MYTHIC CAPSTONES (Cross-school ultimates & chain reactions)
	# =========================================================================
	_register(_make_skill(
		&"chain_detonation", "Chain Detonation", "CDN",
		"Passive: Enemies slain while afflicted by any status—or hit by Arcane Mark detonation—explode in an elemental blast that spreads statuses.",
		SkillDataScript.SkillKind.PASSIVE, SkillDataScript.Branch.MYTHIC, 1, 3, 6, &"", 0,
		0, [], Color(1.0, 0.38, 0.72, 1.0),
		[
			"Rank 1: 56px elemental blast (18% Max HP + INT*2) on status kill/detonation.",
			"Rank 2: 64px elemental blast (24% Max HP + INT*3) + status spread.",
			"Rank 3: 72px elemental blast (32% Max HP + INT*4) + cascading chains.",
		],
		"res://assets/art/ui/skills/chain_detonation.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ARCANE,
		[2, 2, 2]
	))
	_register(_make_skill(
		&"glacial_prison", "Glacial Prison", "GLP",
		"Ultimate (Ground Target): Erupts jagged ice spires that Freeze foes; shattering frozen foes fires 6 piercing ice shards.",
		SkillDataScript.SkillKind.ACTIVE, SkillDataScript.Branch.MYTHIC, 3, 3, 8, &"chain_detonation", 1,
		24, [12.0, 10.5, 9.0], Color(0.42, 0.9, 1.0, 1.0),
		[
			"Rank 1: 72px ice prison, 2.0s Freeze, shatters into 6 shards (12s CD).",
			"Rank 2: 72px ice prison, 2.5s Freeze, stronger shatter shards (10.5s CD).",
			"Rank 3: 72px ice prison, 3.0s Freeze, piercing frost nova shards (9s CD).",
		],
		"res://assets/art/ui/skills/glacial_prison.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.ICE,
		[2, 2, 3], true, 72.0, 150.0
	))

	# =========================================================================
	# ARMOR SET BONUS SKILLS (Equipped automatically by full matching gear sets)
	# =========================================================================
	_register(_make_skill(
		&"poison_orbs", "Poison Orbs", "PSN",
		"Set Bonus: Summons orbiting poison spheres that damage and apply Poison to nearby enemies.",
		SkillDataScript.SkillKind.SET_BONUS, SkillDataScript.Branch.SET_BONUS, 1, 1, 1, &"", 0,
		15, [8.0], Color(0.4, 0.9, 0.35, 1.0),
		[
			"Set Bonus: 3 orbiting poison spheres for 8s (8s CD).",
		],
		"res://assets/art/ui/skills/poison_orbs.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.POISON
	))
	_register(_make_skill(
		&"chain_lightning", "Chain Lightning", "CLG",
		"Set Bonus: Unleashes arcing lightning bolts that jump between up to 3-5 nearby enemies.",
		SkillDataScript.SkillKind.SET_BONUS, SkillDataScript.Branch.SET_BONUS, 1, 1, 1, &"", 0,
		18, [6.5], Color(0.55, 0.86, 1.0, 1.0),
		[
			"Set Bonus: Arcs between up to 4 nearby enemies (6.5s CD).",
		],
		"res://assets/art/ui/skills/chain_lightning.png",
		SkillDataScript.WeaponReq.ANY, &"", ElementType.Element.LIGHTNING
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
	icon_path: String = "",
	weapon_req: int = SkillDataScript.WeaponReq.ANY,
	chain_skill_id: StringName = &"",
	element: int = ElementType.Element.PHYSICAL,
	sp_costs: Array[int] = [1],
	ground_targeted: bool = false,
	target_radius: float = 0.0,
	max_cast_range: float = 0.0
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
	s.required_weapon_type = weapon_req as SkillDataScript.WeaponReq
	s.chain_skill_id = chain_skill_id
	s.element = element as ElementType.Element
	s.mp_cost = mp_cost
	s.cooldown_by_rank = cooldowns
	s.sp_cost_by_rank = sp_costs
	s.is_ground_targeted = ground_targeted
	s.target_radius = target_radius
	s.max_cast_range = max_cast_range
	s.accent_color = accent_color
	s.rank_descriptions = rank_descs
	if not icon_path.is_empty():
		if ResourceLoader.exists(icon_path):
			s.icon = load(icon_path) as Texture2D
		else:
			var global_path := ProjectSettings.globalize_path(icon_path)
			if FileAccess.file_exists(global_path):
				var img := Image.load_from_file(global_path)
				if img != null and not img.is_empty():
					s.icon = ImageTexture.create_from_image(img)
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
