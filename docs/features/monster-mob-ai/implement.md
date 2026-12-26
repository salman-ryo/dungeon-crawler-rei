# Feature Spec: Monster Mob AI, Encounters & Projectiles

## Purpose
Replace static, clumped, easily-kited enemies with role-structured Cavern encounter packs, organic idle patrolling, rarity-scaled long-range aggro and pack rallying, obstacle-aware `AStarGrid2D` pathfinding, monster-family combat behaviors, and responsive telegraphed projectiles.

---

## Key Files
- `world/props/encounter_group_data.gd` (`EncounterGroupData`) & `world/props/encounter_slot.gd` (`EncounterSlot`)
- `world/dungeon/room_nav_grid.gd` (`RoomNavGrid`)
- `world/dungeon/procedural_subzone_room.gd` (`ProceduralSubzoneRoom`)
- `data/zones/zone_1_cavern.tres` & `data/encounters/` (`tier1_cave_swarm.tres`, `cavern_f1_fungus_patrol.tres`, `cavern_f2_beetle_ambush.tres`, `cavern_f3_deep_haunt.tres`, `cavern_f3_orc_raiders.tres`)
- `entities/enemies/enemy_archetype_ai.gd` (`EnemyArchetypeAI`)
- `entities/enemies/enemy.gd` (`Enemy`)
- `combat/vfx/attack_telegraph.gd` (`AttackTelegraph`)
- `entities/enemies/enemy_projectile.gd` (`EnemyProjectile`)
- `entities/enemies/bosses/dragon_boss.gd` & `entities/enemies/bosses/dragon_projectile.gd`

---

## Encounter Packs & Spaced Spawning
- `EncounterGroupData` adds `pack_archetype`, `min_pack_spacing_tiles` (default `11`), and `min_member_spacing_tiles` (default `2`).
- `EncounterSlot.get_spawn_ring_tiles()` spaces members around `pack_center` by `RoleTag`:
  - `FRONTLINE`, `MINI_BOSS`: `0–2` tiles
  - `ELEMENTAL_THREAT`: `1–3` tiles
  - `SWARMER`: `2–4` tiles
  - `RANGED`: `3–5` tiles
- `ProceduralSubzoneRoom._resolve_encounter_groups()` filters packs by `DungeonManager.current_floor` (`min_floor <= floor <= max_floor`), and `_build_initial_enemy_list()` writes `home_pos`, `pack_id`, `role_tag`, and `patrol_radius` into `SubzoneNodeData.remaining_enemies_data`.

---

## Enemy State Machine & Rarity Aggro
`Enemy.AttackState`: `PATROL`, `ALERT`, `CHASE`, `REPOSITION`, `WINDUP`, `ATTACK`, `COOLDOWN`, `RETURN`.

- **Patrol:** Unaggroed monsters wander within `patrol_radius` around `home_pos` at `0.45× move_speed` with `1.1–2.7s` pauses and active separation.
- **Long-Range Pull & Pack Rally:** Non-DoT damage in `Enemy.take_damage_packet()` calls `alert_target(attacker, true)` regardless of distance, spawns a `!` alert label, and pulls unaware packmates/nearby enemies within `rally_radius` (`1.45×` when sharing `_pack_id`).
- **Rarity Scaling (`EnemyArchetypeAI.get_rarity_profile`):**
  - `NORMAL`: `detect ×1.0`, `leash 250px`, `memory 3.2s`, `rally 60px`, `lead 0.0`, `proj ×1.0`, `volley 1`
  - `ELEMENTAL_VARIANT`: `detect ×1.18`, `leash 320px`, `memory 4.5s`, `rally 90px`, `lead 0.25`, `proj ×1.08`, `volley 1`
  - `ELITE`: `detect ×1.42`, `leash 420px`, `memory 7.0s`, `rally 135px`, `lead 0.55`, `proj ×1.15`, `volley 2`
  - `MINI_BOSS` / `BOSS`: `detect ×1.80`, `leash 780px`, `memory 12.0s`, `rally 190px`, `lead 0.72`, `proj ×1.22`, `volley 2`

---

## Navigation, Role AI & Projectiles
- **`RoomNavGrid`:** Builds a `Ground` `AStarGrid2D` (walls, solid props, `WaterLayer` blocked) and `Flying` `AStarGrid2D` (walls only). `Enemy` uses LoS shortcutting, staggered repathing (`0.22–0.34s`), and ray-fan fallback in non-procedural rooms.
- **Role & Archetype Behaviors:** Melee units fan into angular flank slots within `82px`; ranged units verify a wide shot corridor (`has_clear_shot_corridor()`) and relocate to an unobstructed `find_ranged_vantage_point()` before winding up, diagonally kite inside `preferred_min_range`, and strafe laterally (`_start_ranged_strafe_reposition()`) after firing; Bats/Ladybirds weave laterally; Slimes hop-surge; Beetles wind up a `210 px/s` Horn Charge (`82×28px` lane); Mushrooms pulse a `46px` Spore Burst; Ghosts phase-dash laterally after firing or taking hits; Orcs / Mini-Bosses execute **Warlord Cleave** (`60px` `~108°` cone) and **Brutal Ground Slam** (`58px` AoE).
- **2.5D Projectiles:** `EnemyProjectile` separates ground-plane `global_position` (for wall raycasts and ground hit detection) from interpolated `z_height` (`setup_elevation()`) + a ground shadow so shots from elevated enemies descend into the player's torso instead of passing overhead. `Enemy.projectile_speed = 0.0` auto-resolves by `EnemyProjectile.Style` (`ARROW 235`, `THROWN_AXE 215`, `ENERGY_ORB 195` px/s) multiplied by rarity; `DragonBoss` / `DragonProjectile` uses `245 px/s` with `0.45` predictive lead.

---

## Attack Telegraph & Boss / Mini-Boss Combat Rules
- **Normal Attacks (Pure Pose, Zero Clutter):** Basic melee swings and single ranged shots show **no** ground lines in real gameplay; windup is read through the enemy's animation pose (`EnemyAnimator`). Pressing **`F9`** in `DevTools` toggles `show_attack_debug_lines` ON/OFF to inspect raw aim/reach `DEV_LINE`s.
- **Modern ARPG Ground Telegraphs (`AttackTelegraph`):** High-impact skills, Mini-Bosses, and Bosses render bordered, smoothly filling floor danger zones (`z_index = -1`):
  - `CHARGE_LANE`: bordered directional corridor with animated chevrons (`Beetle` Horn Charge, `DragonBoss` Blazing Dive Charge).
  - `AOE_CIRCLE`: full-radius perimeter + expanding inner fill (`Mushroom` Spore Burst, `shockwave_slam`, `Orc` Ground Slam, `DragonBoss` Wing Slam).
  - `CONE_FAN`: directional sector (`spread_shot` 3-way volley, `Orc` Warlord Cleave, `DragonBoss` Inferno Breath).
  - `TARGET_ZONE` (`spawn_ground_target()`): stationary drop circles with crosshairs (`DragonBoss` Skyfall Meteors).
- **Super-Armor Windups & `DragonBoss` Arsenal:** Special telegraphed windups (`_special_action != &""` or `"bosses"` group) are not interrupted by normal hit stagger (only `stun()`/`FREEZE`). `DragonBoss` mixes untelegraphed basic fireballs with **Inferno Breath** (5-fireball cone), **Skyfall Meteors** (3 ground target zones), **Wing Shockwave Slam** (close-range AoE), and **Blazing Dive Charge** (`265 px/s` fiery dash).
