# Monster Mob AI, Encounters & Projectiles Guide

This guide explains how the revamped monster pack, patrol, aggro, pathfinding, and projectile systems work and how to tune or extend them for future zones.

---

## 1. How Monster Packs Spawn in Rooms
In `world/dungeon/procedural_subzone_room.gd`, `_build_initial_enemy_list()` builds packs in three steps:
1. **Floor Filtering:** `_resolve_encounter_groups()` picks `EncounterGroupData` resources matching the current dungeon floor (`min_floor <= floor <= max_floor`).
2. **Spaced Pack Anchors:** `_pick_spaced_pack_center()` enforces `min_pack_spacing_tiles` (default `11` tiles) between pack centers so combat rooms have distinct encounter pockets instead of overlapping clumps.
3. **Role-Based Rings:** Each `EncounterSlot` spawns in a ring around the pack center based on `RoleTag` (`FRONTLINE` at `0–2` tiles, `SWARMER` at `2–4` tiles, `RANGED` at `3–5` tiles) while keeping `min_member_spacing_tiles` (`2` tiles) between monsters.

To add new packs for **Zone 2** or **Zone 3** later:
- Duplicate an `.tres` in `data/encounters/` (e.g. `cavern_f2_beetle_ambush.tres`), assign `slots` and `RoleTag`s, set `min_floor` / `max_floor`, and add it to the zone's `encounter_groups` array.

---

## 2. Idle Patrol, Long-Range Pulls & Rarity Chase
`entities/enemies/enemy.gd` uses an 8-state machine (`PATROL`, `ALERT`, `CHASE`, `REPOSITION`, `WINDUP`, `ATTACK`, `COOLDOWN`, `RETURN`):
- **Idle Patrol:** Each spawned enemy remembers its `home_pos` and wanders inside `patrol_radius` (`24–68 px` depending on role) with natural pauses instead of standing frozen.
- **Attacked From Afar:** `take_damage_packet()` calls `alert_target(attacker, true)` on non-DoT hits from *any* distance, popping a `!` indicator and pulling nearby/same-pack monsters via `rally_radius`.
- **Rarity Scaling:** `EnemyArchetypeAI.get_rarity_profile()` scales `detection_radius`, `leash_radius`, `memory`, `rally_radius`, projectile speed, volley count, and predictive lead-aiming by `EnemyVariantData.Tier` (`NORMAL` < `ELEMENTAL_VARIANT` < `ELITE` < `MINI_BOSS`).
- **Tuning Per Scene:** In any enemy `.tscn` Inspector, you can override `patrol_enabled`, `patrol_radius` (`0.0` = auto), `leash_radius` (`0.0` = auto), or `detection_radius`.

---

## 3. Pathfinding (`RoomNavGrid`) & Archetype Behaviors
- **`world/dungeon/room_nav_grid.gd`:** Each procedural room builds two `16×16` `AStarGrid2D` grids—`Ground` (routes around walls, solid props, and `WaterLayer` ponds) and `Flying` (routes around walls only so Bats fly over ponds). Non-procedural scenes (like `Village`) automatically fall back to multi-ray obstacle steering.
- **`entities/enemies/enemy_archetype_ai.gd`:**
  - **Melee Flanking:** Melee monsters fan out to angular slots around the player inside `82 px` instead of stacking on one pixel.
  - **Ranged Positioning & Kiting:** Archers/Mages verify a wide projectile corridor (`has_clear_shot_corridor()`) before winding up; if a pillar or wall blocks their shot, they steer to an open `find_ranged_vantage_point()`, kite diagonally if you enter `preferred_min_range`, and strafe laterally after firing.
  - **Monster Identities:** Bats weave laterally, Slimes surge in hops, Beetles telegraph a `195 px/s` Horn Charge, Mushrooms pulse a `44 px` Spore Burst, and Ghosts phase-dash laterally after firing or getting hit.

---

## 4. Projectile Tuning & Attack Telegraphs
- Leave `Enemy.projectile_speed = 0.0` to use the automatic style speeds (`ARROW = 235`, `THROWN_AXE = 215`, `ENERGY_ORB = 195` px/s, multiplied by rarity), or set a positive value in the Inspector to override.
- `EnemyProjectile` travels along its ground footprint while interpolating `z_height` (`setup_elevation()`) from the shooter's height down to the player's torso height, drawing a ground shadow underneath so elevated shots never pass over your head.
- **Normal Attacks vs. Special Telegraphs (`AttackTelegraph`):**
  - Basic melee swings and single ranged shots show **no floor lines** during real gameplay—you read them from the enemy's animation pose (`EnemyAnimator`), keeping combat clean.
  - Press **`F9`** in Dev Mode (`DevTools`) anytime to toggle raw aim/range debug lines (`DEV_LINE`) ON/OFF while testing enemy AI.
  - **Special skills, Elite spreads, Mini-Bosses (`Orc`), and Bosses (`DragonBoss`)** display modern ARPG filled ground zones (`CHARGE_LANE`, `AOE_CIRCLE`, `CONE_FAN`, and stationary `TARGET_ZONE`) that fill up to show both the exact hitbox and impact timing.

---

## 5. Adding New Boss / Mini-Boss Telegraphed Attacks
`entities/enemies/enemy.gd` exposes clean hooks you can override in any boss script (see `entities/enemies/bosses/dragon_boss.gd` as a complete example):
1. **`_try_start_special_attack(dist, to_target, has_los, effective_attack_range) -> bool`:** Check `_special_cooldown <= 0.0` and distance/LoS, set `_special_action = &"my_skill"`, and call `_enter_windup(dir, windup_sec)`.
2. **`_setup_windup_telegraph(dur)`:** Call `_telegraph.show_cone(...)`, `_telegraph.show_aoe(...)`, `_telegraph.show_charge_lane(...)`, or `AttackTelegraph.spawn_ground_target(...)` to match your attack's real hitbox.
3. **`_enter_attack()` & `_step_attack(delta)` & `_finish_attack_state()`:** Execute the burst/charge/volley and reset `_special_cooldown` + `_special_action = &""`. Because `_special_action != &""`, the windup automatically resists basic hit stagger so the boss finishes its telegraphed move (unless frozen/stunned).
