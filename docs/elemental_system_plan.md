# Elemental Damage System — Design & Implementation Plan

> **Status:** Planning & Design Document (No game code modified yet)  
> **Target Project:** `dungeon-hack-slash` (Godot 4.7.2, `639x270` pixel-art ARPG)  
> **Inspiration:** *Arcuz 2* (hybrid physical + elemental weapon/skill damage, elemental resistances/weaknesses, status procs, and procedural dungeon enemy variants)

---

## 1. Current Codebase Audit

Before introducing elemental damage, here is how damage, stats, skills, and enemies currently work in the project:

| System | Current Implementation | Key Files | Gaps for Elemental Combat |
| :--- | :--- | :--- | :--- |
| **Stats & Modifiers** | `StatsComponent` aggregates `base_*` values + source-keyed `StatModifier` arrays (`FLAT`, `PERCENT`) | `scripts/components/stats_component.gd`, `scripts/components/stat_modifier.gd` | `StatModifier.Stat` only covers `MAX_HP`, `ATTACK_DAMAGE`, `MOVE_SPEED`, `DEFENSE`, `ATTACK_SPEED`, `CRIT_CHANCE`, `MAX_MP`. `Enemy` does not use `StatsComponent`. |
| **Player Damage Intake** | `Player.take_damage(amount: int, knockback_dir)` subtracts `stats.get_defense()` (`maxi(1, amount - def)`) | `scripts/player/player.gd` | Untyped `int` damage; no elemental resistance mitigation or incoming status effects. |
| **Enemy Damage Intake** | `Enemy.take_damage(amount: int, knockback_dir, knockback_multiplier)` subtracts `amount` directly from `hp` | `scripts/enemy/enemy.gd` | No defense, no elemental resistances/weaknesses, no crit handling; only status is ad-hoc `_slow_timer` / `_slow_multiplier` via `apply_slow()`. |
| **Damage Call Sites** | Melee (`PlayerCombat`), Skills (`SkillProjectile`, `SkillAoeRing`), `LevelUpRing`, `Enemy._try_hit_player()`, `DragonProjectile` | `scripts/player/player_combat.gd`, `scripts/skills/`, `scripts/vfx/level_up_ring.gd`, `scripts/dragon_projectile.gd` | All 6 call sites pass raw `int` to `take_damage()`. `CRIT_CHANCE` is computed on `StatsComponent` but not yet rolled in `PlayerCombat`. |
| **Weapons & Gear** | `ItemData` / `WeaponData` apply `stat_modifiers` via `PlayerEquipment`; `WeaponData` defines `WeaponType` and `AttackStepData` combos | `scripts/items/item_data.gd`, `scripts/items/weapon_data.gd`, `scripts/player/player_equipment.gd` | Weapons cannot specify an attack element, flat elemental bonus damage, or on-hit status proc chance. |
| **Skills** | `SkillData` + `SkillExecutor` implement 15 skills across 3 branches (`MOBILITY`, `BLADE_ARTS`, `ARCANE_GRIT`) | `scripts/skills/skill_data.gd`, `scripts/skills/skill_executor.gd` | Skills like `Frost Nova`, `Arcane Bolt`, `Tempest Rush`, and `Arcane Surge` are thematically elemental but deal untyped `int` damage. |
| **Enemies & Variants** | `Enemy` base class inherited by `Mage`, `DragonBoss`, and 25 `monster_base.tscn` scenes (`slime_ember`, `slime_acid`, `ghost_bog`, etc.) | `scripts/enemy/enemy.gd`, `scripts/dragon_boss.gd`, `data/enemies/sprite_frames/` | No `ElementalProfile` or runtime variant modifier system for procedural dungeon spawning. |

---

## 2. Core Elemental Design (Arcuz 2–Inspired)

### 2.1 Element Roster (`ElementType.Element`)

Six elements cover physical combat, classic RPG elements, and the existing `Arcane` skill branch:

| Element | Role & Identity | Primary Status Proc | Typical Sources |
| :--- | :--- | :--- | :--- |
| **`PHYSICAL`** | Default untyped weapon/melee/body damage. Mitigated by `DEF`. | *(None — or Bleed later)* | Swords, axes, unarmed punches, basic enemy contact |
| **`FIRE`** | High-pressure offensive element; melts icy foes. | **Burn** (DoT every `0.5s` for `3.0s`, up to 3 stacks) | Fire weapons, Ember Slimes/Ghosts, DragonBoss |
| **`ICE`** | Crowd-control element; slows and locks down threats. | **Chill** (`-35%` move/attack speed for `2.5s`) -> **Freeze** (brief stun on regular enemies at max/high proc) | `Frost Nova`, Frost weapons, Ice variants |
| **`LIGHTNING`** | High-impact burst & disruption element. | **Shock** (micro-interrupts `WINDUP` + `+15%` damage taken debuff for `3.0s`) | `Tempest Rush`, Storm weapons/variants |
| **`POISON`** | Attrition element for sustained fights. | **Poison** (stacking DoT every `0.75s` for `5.0s`, up to 5 stacks) | Acid Slimes, Bog Ghosts, Venom weapons |
| **`ARCANE`** | Pure magical force; bypasses physical `DEF` (mitigated only by Arcane Resist). | **Arcane Mark** (4.0s mark; next skill or combo finisher detonates for bonus Arcane burst) | `Arcane Bolt`, `Arcane Surge`, `Mage` enemies |

> **Design Note:** Rather than forcing a rigid global rock-paper-scissors triangle, each enemy/biome defines explicit resistances and weaknesses in an `ElementalProfile` resource (e.g., an *Ember Slime* is `50%` resistant to `FIRE` and `-50%` weak to `ICE`, while a *Bog Ghost* is `50%` resistant to `POISON` and `-50%` weak to `FIRE`). This keeps procedural dungeon tuning transparent and data-driven.

---

### 2.2 Hybrid Damage Model & Resolution Formula

In *Arcuz 2*, a weapon or attack can deal **Physical damage + bonus Elemental damage** simultaneously (e.g., an *Ember Iron Sword* deals `12 Physical + 5 Fire`), while spells deal pure elemental damage (e.g., *Frost Nova* deals `24 Ice`).

1. **Damage Composition (`DamagePacket`):**
   - `physical_damage: int`
   - `elemental_damage: Dictionary` (`ElementType.Element -> int`)
   - `primary_element: ElementType.Element` (drives primary hit VFX & floating number color)
   - `crit_chance: float`, `crit_multiplier: float` (default `1.5`)
   - `status_procs: Array[StatusProcData]` (`element`, `chance`, `potency`, `duration`)
   - `knockback_dir: Vector2`, `knockback_multiplier: float`, `source: Node`
2. **Crit Roll:**
   - Single roll per hit (`randf() < crit_chance`). On crit, all non-zero damage components multiply by `crit_multiplier`.
3. **Mitigation & Weakness:**
   - **Physical component:** `max(1, physical_dmg - target_defense)` (if `physical_dmg > 0`).
   - **Each Elemental component (`E`):**
     - `resist = clampf(target.get_resistance(E), -1.0, 1.0)`
       - `-0.5` = Weak (`1.5x` damage taken)
       - `0.0` = Neutral (`1.0x` damage taken)
       - `0.5` = Resistant (`0.5x` damage taken)
       - `1.0` = Immune (`0` damage taken)
     - `final_elem_dmg = roundi(elem_dmg * (1.0 - resist))` (minimum `1` if `elem_dmg > 0` and `resist < 1.0`).
4. **Total & Effectiveness Tag:**
   - `total_damage = final_physical + sum(final_elem_dmg)`
   - Effectiveness tag (`WEAK`, `RESISTED`, `NEUTRAL`, `IMMUNE`) is determined by the primary/dominant damage component for clear visual feedback.

---

## 3. Modular Data-Driven Architecture

All new scripts live under `scripts/combat/` and `scripts/components/` so they remain decoupled from specific scenes and ready for procedural generation:

```
scripts/
├── combat/
│   ├── element_type.gd          # Enum + colors, labels, icons, status mapping
│   ├── damage_packet.gd         # RefCounted payload for any hit (melee, skill, projectile, contact)
│   ├── damage_result.gd         # RefCounted output (total, per-element breakdown, crit, effectiveness, procs)
│   ├── damage_resolver.gd       # Pure static math: crit roll, DEF, elemental resist/weakness, proc rolls
│   ├── elemental_profile.gd     # @tool Resource: resistances Dictionary, status immunities, innate element
│   └── status_proc_data.gd      # @tool Resource: element/status type, chance, potency, duration
├── components/
│   └── status_effect_component.gd  # Reusable Node for Enemy & Player (Burn, Chill/Freeze, Shock, Poison, Arcane Mark)
└── enemy/
    └── enemy_variant_data.gd    # @tool Resource for procedural elemental variants (prefix, tint, multipliers, profile)
```

### Why This Fits Procedural Dungeons
- **Zero scene duplication:** A single `slime_acid.tscn` or `goblin_archer.tscn` can be spawned as a standard enemy or mutated at runtime with an `EnemyVariantData` resource (e.g., `"Storm Goblin Archer"` with lightning arrows and `+25%` speed).
- **Composable resistances:** `ElementalProfile` `.tres` files can be shared across enemy families (e.g., `undead_profile.tres`, `fire_elemental_profile.tres`) or overridden per-room/floor biome.
- **Unified `StatsComponent` integration:** Extending `StatModifier.Stat` with elemental damage & resistance stats means rings, armor, passive skills, and temporary buffs all stack through one existing pipeline.

---

## 4. Phase-by-Phase Implementation Plan

### Phase 1: Core Damage Types & Resolver (Foundation)
**Goal:** Introduce `ElementType`, `DamagePacket`, `DamageResult`, and `DamageResolver` with 100% backward compatibility.
- **Create:**
  - `scripts/combat/element_type.gd` (`Element` enum: `PHYSICAL`, `FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`, plus color/label helpers).
  - `scripts/combat/status_proc_data.gd` (`StatusProcData` resource).
  - `scripts/combat/damage_packet.gd` and `scripts/combat/damage_result.gd`.
  - `scripts/combat/damage_resolver.gd` (pure static `resolve(packet, target_defense, target_resistances)`).
- **Modify (Minimal Wrapper):**
  - Add `take_damage_packet(packet: DamagePacket) -> DamageResult` to `Enemy` (`scripts/enemy/enemy.gd`) and `Player` (`scripts/player/player.gd`).
  - Keep existing `take_damage(amount, ...)` methods as thin wrappers that construct a `PHYSICAL` `DamagePacket` and call `take_damage_packet()`.
- **Verification:** Run project via Godot MCP; confirm existing melee, skills, `DragonBoss`, and `LevelUpRing` behave identically with 0 errors.

---

### Phase 2: `ElementalProfile` & Resistance/Weakness Stats
**Goal:** Give enemies, bosses, and the player elemental resistances, weaknesses, and innate attack elements.
- **Create:**
  - `scripts/combat/elemental_profile.gd` (`@tool extends Resource` with `resistances: Dictionary`, `status_immunities: Array`, `innate_attack_element`, `innate_proc`).
  - Starter `.tres` profiles under `data/combat/profiles/` (e.g., `fire_affinity.tres`, `poison_affinity.tres`, `dragon_boss_profile.tres`).
- **Modify:**
  - `scripts/components/stat_modifier.gd` & `stats_component.gd`: Add elemental stats (`FIRE_DAMAGE`, `ICE_DAMAGE`, `LIGHTNING_DAMAGE`, `POISON_DAMAGE`, `ARCANE_DAMAGE`, and `*_RESIST` / `ALL_RESIST`).
  - `scripts/enemy/enemy.gd`: Add `@export var elemental_profile: ElementalProfile` and `@export var defense: int = 0`; route `take_damage_packet()` through `DamageResolver` using `elemental_profile`.
  - `scripts/player/player.gd`: Route `take_damage_packet()` through `DamageResolver` using `stats` defense + elemental resistances.
  - `scripts/dragon_boss.gd` & `scripts/dragon_projectile.gd`: Tag `DragonProjectile` as `FIRE` (with optional Burn proc).
- **Verification:** Verify a `FIRE` hit deals bonus damage to an Ice-profile enemy, reduced damage to a Fire-profile enemy, and `DragonProjectile` respects player Fire Resist.

---

### Phase 3: `StatusEffectComponent` & Elemental Procs
**Goal:** Replace ad-hoc slow logic with a unified status effect system on both `Enemy` and `Player`.
- **Create:**
  - `scripts/components/status_effect_component.gd`:
    - Manages active status instances (`BURN`, `CHILL`, `FREEZE`, `SHOCK`, `POISON`, `ARCANE_MARK`) with timers, stack counts, and tick accumulators.
    - Emits signals (`status_applied`, `status_removed`, `dot_ticked`) and exposes `get_move_speed_multiplier()`, `get_attack_speed_multiplier()`, `get_damage_taken_multiplier()`, and `is_stunned()`.
    - Coordinates visual tinting cleanly with `HitFeedback` / `_base_color` so hurt flashes don't permanently overwrite status tints.
- **Modify:**
  - `scripts/enemy/enemy.gd`: Attach/instantiate `StatusEffectComponent`; replace `_slow_timer` / `_slow_multiplier` with `status_effects.get_move_speed_multiplier()`; keep `apply_slow()` as a compatibility wrapper applying `CHILL`; pause AI state machine while `is_stunned()` (`FREEZE` / `SHOCK`).
  - `scripts/player/player.gd`: Attach `StatusEffectComponent` so enemies can Burn, Chill, or Poison the player (cleared on death/respawn).
- **Verification:** Test Burn/Poison DoT ticks, Chill slow + Freeze stun (and boss stun immunity), Shock damage amplification, and clean node cleanup on enemy death.

---

### Phase 4: Weapons, Equipment & Skills Integration
**Goal:** Make player gear, attributes, and active/passive skills drive elemental builds.
- **Modify:**
  - `scripts/items/weapon_data.gd`: Add `@export var attack_element: ElementType.Element = PHYSICAL`, `@export var elemental_bonus_damage: int = 0`, `@export var on_hit_procs: Array[StatusProcData] = []`.
  - `scripts/player/player_combat.gd`: Build a `DamagePacket` per melee hit (combining `stats.get_attack_damage()`, `stats.get_crit_chance()`, weapon element/procs, and `StatsComponent` elemental bonuses), and call `take_damage_packet()`.
  - `scripts/skills/skill_data.gd` & `scripts/skills/skill_database.gd`: Tag skills with `element` and `status_procs` (e.g., `Frost Nova` -> `ICE` + Chill/Freeze, `Arcane Bolt` / `Arcane Surge` -> `ARCANE` + Arcane Mark, `Tempest Rush` -> `LIGHTNING` + Shock, `Whirlwind Slash` -> `PHYSICAL` or weapon's element!).
  - `scripts/skills/skill_executor.gd`, `skill_projectile.gd`, `skill_aoe_ring.gd`: Pass `DamagePacket` instead of raw `int` damage.
  - `scripts/player/player_progression.gd`: Optionally let `INT` scale elemental skill/proc potency (already hints `+Skill DMG`).
- **Create:**
  - 2–3 sample elemental weapons/accessories under `data/items/` (e.g., *Ember Blade*, *Frostbrand*, *Ruby Ring* with `+15% Fire Resist`).
- **Verification:** Test unarmed, Iron Sword, elemental weapon, and all active skills against neutral/weak/resistant enemies.

---

### Phase 5: Combat Feedback & UI
**Goal:** Make elemental effectiveness, crits, and active statuses immediately readable in `639x270` pixel art.
- **Create:**
  - `scripts/vfx/floating_damage_number.gd` (lightweight pooled/tweened `Label` or pixel font popup colored by `ElementType`, scaled up for Crits, dimmed for Resisted, `"!"` suffix for Weak, `"IMMUNE"` text on 0 damage).
  - Status icon/badge strip above `EnemyHPBar` (`scripts/enemy/enemy_hp_bar.gd`) and on the player HUD.
- **Modify:**
  - `scripts/ui/tabs/attributes_tab.gd` & `scripts/ui/tabs/inventory_tab.gd`: Display elemental damage bonuses, elemental resistances, and weapon element/proc tooltips in `PlayerMenuUI`.
  - `config/audio/sfx_config.gd`: Optional element-flavored hit/proc SFX (e.g., crit chime, freeze crack, burn sizzle) routed through `AudioManager`.
- **Verification:** Confirm floating numbers and status badges are crisp at `Nearest` filtering, readable in crowded fights, and freed cleanly on room transitions.

---

### Phase 6: Elemental Enemy Variants & Procedural Dungeon Hooks
**Goal:** Enable procedural dungeon generators to spawn elemental enemy variants and biome-themed encounters from a single data-driven API.
- **Create:**
  - `scripts/enemy/enemy_variant_data.gd` (`@tool extends Resource`):
    - `variant_id: StringName`, `prefix_name: String` (e.g., `"Ember"`, `"Frost"`, `"Storm"`, `"Venom"`).
    - `tint_color: Color`, `hp_multiplier: float`, `damage_multiplier: float`, `exp_multiplier: float`.
    - `elemental_profile: ElementalProfile`, `bonus_procs: Array[StatusProcData]`.
  - Starter variant `.tres` assets under `data/enemies/variants/`.
- **Modify:**
  - `scripts/enemy/enemy.gd`: Add `apply_variant(variant: EnemyVariantData) -> void` to scale stats, tint `_base_color`, apply `elemental_profile`, and attach innate attack procs at spawn time.
  - Map existing elemental-themed Monster Pack scenes (e.g., `slime_ember.tscn`, `slime_acid.tscn`, `ghost_ember.tscn`, `ghost_bog.tscn`) to matching `ElementalProfile` resources.
- **Procedural Dungeon Integration (Future `procedural-dungeon` feature):**
  - Dungeon room spawners select `(base_enemy_scene, optional EnemyVariantData)` weighted by floor depth and biome theme, requiring zero duplicate `.tscn` files per element.

---

## 5. Summary of Key Decisions & Guardrails
1. **Backward-Compatible Migration:** Keeping `take_damage(amount, ...)` as a wrapper around `take_damage_packet(DamagePacket)` prevents breaking existing scenes while phases roll out.
2. **Unified `StatsComponent`:** Routing elemental bonuses and resistances through `StatModifier` avoids separate equipment/buff math.
3. **Timer & Lambda Safety (`AGENTS.md`):** All DoT timers, floating damage tweens, and delayed proc callbacks must use `get_instance_id()` + `is_instance_valid()` checks and never capture `Object` references directly in lambdas.
4. **Documentation Sync:** As each phase is implemented, update `docs/STATE_TRACKER.md`, create `docs/features/elemental-system/implement.md`, and add a beginner-friendly guide in `docs/guides/elemental-system.md`.
