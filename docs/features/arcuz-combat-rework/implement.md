# Arcuz 2 Style Weapons & Combat System — Implementation Spec

## Purpose
Replaces flag-based melee attacks with a data-driven *Arcuz 2*-inspired action-RPG combat system featuring:
- 3 primary weapon classes (**Blade/Falchion**, **Sword**, **Axe**) with distinct 3-hit combos and **Final Blow** finishers (`GREATSWORD` deferred).
- Off-hand **Weapon + Shield** (frontal Block & timed Parry) vs. **Dual Wield** (`+25%` ASPD alternating swings & `Cross Slash` double-element finisher).
- Formal player combat FSM (`IDLE`, `MOVE`, `ATTACK_1..3`, `BLOCK`, `SKILL`, `HITSTUN`, `DEAD`) with **Startup / Active / Recovery** phases, input buffering, and recovery cancels.
- Pure geometric arc/radius hit checks.
- Flat armor-penetration damage math (`effective_def = max(0, target_defense - (player_armor_pen * armor_damage_mult))`) preserving elemental bonuses and status procs.
- Reworked signature and shared active skills (`Sword Lunge`, `Axe Reaper`, `Backstab`, `Blade Storm / Hurricane`, `Fire Elemental`, `Berserk`, `Sprint`).

## Files Modified / Created
- `components/stat_modifier.gd` — Appended `Stat.ARMOR_PEN`.
- `components/stats_component.gd` — Added `base_armor_pen` and `get_armor_pen()`.
- `items/attack_step_data.gd` — Added `MotionType.OVERHEAD_SLAM`, `MotionType.CROSS_SLASH`, FSM phase timings (`startup_duration`, `active_duration`, `recovery_duration`), `hit_arc_deg`, `hit_radius`, `armor_damage_mult`, `hit_stop_duration`, `screen_shake_intensity`, `multi_hit_count`, `multi_hit_interval`, `stun_duration`, `forward_step_distance`, and `create_arcuz_step()`.
- `items/weapon_data.gd` — Added `weapon_damage`, `get_weapon_class_profile()`, and 3-hit Arcuz 2 default combos for `FALCHION` (Blade), `SWORD`, and `AXE`.
- `items/item_data.gd` — Appended `EquipSlot.SHIELD`.
- `items/shield_data.gd` *(new)* — Resource for shields (`block_damage_reduction`, `block_angle_deg`, `parry_window_ms`, `parry_heal_flat`, `parry_heal_pct_max_hp`, `parry_stagger_duration`).
- `data/items/shields/wooden_buckler.tres`, `data/items/shields/iron_shield.tres` *(new)* — Starter shield resources.
- `combat/damage_packet.gd` — Replaced `armor_shred_pct` with `armor_pen`, `armor_damage_mult`, `stun_duration`, `hit_stop_duration`, `screen_shake_intensity`.
- `combat/damage_resolver.gd` — Switched physical mitigation to `max(0, target_defense - (armor_pen * armor_damage_mult))`.
- `entities/enemies/enemy.gd` — Added `stun(duration)` and honored per-packet `stun_duration`, `hit_stop_duration`, and `screen_shake_intensity`.
- `entities/player/player_equipment.gd` — Added `get_equipped_shield()`, `has_shield_equipped()`, mutual exclusivity between Shield and Off-Hand weapon, and save/load support for `EquipSlot.SHIELD`.
- `entities/player/player_skills.gd` — Replaced soft-gated `WeaponReq.SHIELD` with real `has_shield_equipped()`; gated `sword_lunge` (Sword + Shield), `axe_reaper` (Axe + Shield), and `backstab` (Dual Wield).
- `entities/player/player_combat.gd` — Rewritten as a formal FSM with Startup/Active/Recovery phases, 40% active / recovery input buffering, recovery canceling into Block/Dash/Skill, geometric arc/radius hit checks, Shield Block/Parry visual & logic, and Dual Wield alternating swings + Cross Slash double-element finisher.
- `entities/player/player.gd` — Wired `block` input, movement gating during `BLOCK`/`HITSTUN`, `60%` move speed during `blade_storm_spin`, `2.0x` incoming damage during `berserk`, Shield Block/Parry resolution, and `HITSTUN` stagger when not super-armored.
- `ui/tabs/inventory_tab.gd` — Wired `ShieldSlot` to `EquipSlot.SHIELD` (displays equipped Shield or Dual-Wield Off-Hand weapon; keeps `BAIT` override when Fishing Rod is equipped).
- `skills/skill_orbit_orbs.gd` — Default `orbit_radius = 48.0`, parameterized `hit_cooldown = 0.50`.
- `skills/skill_executor.gd` — Updated `sword_lunge`, `axe_reaper`, `backstab` (with wall-safe `PhysicsPointQueryParameters2D` fallback), `hurricane`/`blade_storm`, `fire_elemental`, `berserk`, and `sprint`.
- `project.godot` — Added `block` input action (`RMB` + `L`).

## Weapon Class Baselines
| Property | Blade (`FALCHION`) | Sword (`SWORD`) | Axe (`AXE`) |
| :--- | :--- | :--- | :--- |
| Speed Mult | `1.4x` | `1.0x` | `0.65x` |
| Damage Mult | `0.75x` | `1.0x` | `1.5x` |
| Armor / Poise Mult | `0.6x` | `1.0x` | `2.0x` |
| Startup / Active / Recovery | `70 / 90 / 110ms` | `95/115/150` → `75/105/135` → `110/125/165ms` | `200/140/260` → `195/140/255` → `205/150/265ms` |
| Arc / Radius | `75° / 40px` | `110°/52px` → `120°/54px` → `135°/58px` | `160°/60px` → `115°/64px` |
| Hit-Stop | `20ms` | `35ms` / `35ms` / `50ms` + light shake | `75ms` / `80ms` + chop shake |
| `ATTACK_3` Finisher | Fast CW cut (`0.9x`) | Wide horizontal cleave (`1.22x`, `12px` step, light shake) | Grounded `OVERHEAD_SLAM` chop (`1.70x`, `12px` step, vertical chop + dust + `0.25s` stun) |
| **Hit 4 (Tier 2 Passive)** | `falchion_flurry`: `1.1x` reverse cut | `sword_lunge`: `THRUST` (`1.45–1.75x`, `32–44px` lunge, lance VFX, rumble shake) | `axe_reaper`: `SPIN_CLEAVE` (`360°`, `1.90–2.20x`, `2.5–2.9x` armor break, glowing spin ring + rumble shake) |
| **Hit 5 (Tier 3 Passive)** | `falchion_final_blow`: Crescent Flurry (`2/3/4` hits) | `sword_final_blow`: `SUPER_THRUST` dash-through (`96–128px`, i-frames + pass-through + sonic lance) | `axe_final_blow`: `JUMP_SLAM` (airborne arc + super-armor + `360°` shockwave/cracks/dust pushback) |
