# Feature: Elemental Damage System

## Purpose
Provide an *Arcuz 2*–inspired, data-driven elemental combat pipeline supporting hybrid physical + elemental damage, elemental resistances/weaknesses, status effects/procs, elemental gear and skills, floating damage feedback, and runtime enemy variants for procedural dungeons.

## Key Files
- **Core Combat (`scripts/combat/`):**
  - `element_type.gd` (`ElementType`) — `Element` enum (`PHYSICAL`, `FIRE`, `ICE`, `LIGHTNING`, `POISON`, `ARCANE`), labels, short tags, and UI/VFX colors.
  - `status_proc_data.gd` (`StatusProcData`) — `@tool Resource` defining `StatusType` (`BURN`, `CHILL`, `FREEZE`, `SHOCK`, `POISON`, `ARCANE_MARK`), `chance`, `potency`, and `duration`.
  - `damage_packet.gd` (`DamagePacket`) & `damage_result.gd` (`DamageResult`) — Structured hit payload and resolution output (`total_damage`, `breakdown`, `was_crit`, `effectiveness`, `applied_statuses`, `target_killed`).
  - `damage_resolver.gd` (`DamageResolver`) — Pure static pipeline: crit roll, physical `DEF` mitigation, elemental resist/weakness multiplier (`-1.0` to `1.0`), and status proc rolls.
  - `elemental_profile.gd` (`ElementalProfile`) — `@tool Resource` for enemy/boss resistances, `status_immunities`, `innate_attack_element`, and `innate_proc`.
- **Status Effects & Stats:**
  - `scripts/components/status_effect_component.gd` (`StatusEffectComponent`) — Attached to `Enemy` and `Player`; handles DoT ticks (`BURN` `0.5s`, `POISON` `0.75s`), `CHILL`/`FREEZE` slow/stun, `SHOCK` damage amplification, and `ARCANE_MARK` detonation.
  - `scripts/components/stat_modifier.gd` & `scripts/components/stats_component.gd` — Extended with `*_DAMAGE`, `*_RESIST`, and `ALL_RESIST`.
- **Combat, Gear & Skills Integration:**
  - `scripts/enemy/enemy.gd`, `scripts/player/player.gd`, `scripts/dragon_projectile.gd` — `take_damage_packet(packet)` + backward-compatible `take_damage()` wrappers.
  - `scripts/items/weapon_data.gd` & `scripts/player/player_combat.gd` — Weapon `attack_element`, `elemental_bonus_damage`, `on_hit_procs`, and crit/elemental `DamagePacket` construction.
  - `scripts/skills/skill_data.gd`, `skill_executor.gd`, `skill_projectile.gd`, `skill_aoe_ring.gd` — Elemental skill packets (`Frost Nova` -> `ICE`, `Arcane Bolt`/`Surge` -> `ARCANE`, `Tempest Rush` -> `LIGHTNING`).
  - Sample gear: `data/items/weapons/ember_blade.tres`, `data/items/weapons/frostbrand.tres`, `data/items/ruby_ring.tres`.
- **Feedback, UI & Variants:**
  - `scripts/vfx/floating_damage_number.gd` — Element-colored, crit-scaled, weak/resist-tagged floating damage numbers.
  - `scripts/enemy/enemy_hp_bar.gd` — Overhead `StatusStrip` dots colored by active status element.
  - `scripts/ui/tabs/attributes_tab.gd` — Displays non-zero elemental damage bonuses and resistances.
  - `scripts/enemy/enemy_variant_data.gd` & `data/enemies/variants/` — `Enemy.apply_variant(variant)` for runtime elemental enemy variants.
  - `data/combat/profiles/` — Starter `ElementalProfile` `.tres` assets.
