# Learning Guide: Skills System & Skill Tree

## What Was Built
1. **Arcuz-2 Skill Catalog (`SkillData` & `SkillDatabase`):** 39 skills organized across 4 core branches (`MOBILITY`, `COMBAT`, `WEAPONRY`, `ARCANE`) from `T1`–`T7`, a `MYTHIC` capstone branch (`Chain Detonation`, `Glacial Prison`), and a `SET_BONUS` row (`Poison Orbs`, `Chain Lightning`), with `16x16` pixel-art icons (`NEAREST`) and `Dash` preserved unchanged at Tier 1. Ultimate skills specify multi-SP rank costs via `sp_cost_by_rank` (`2–3 SP`) and optional `is_ground_targeted` AoE radius/range metadata.
2. **Player Skill State & Buffs (`PlayerSkills`):** Attached to `Player` (`scenes/player.tscn`), it tracks learned ranks (`unlocked_ranks`), active set-bonus skills (`active_set_skills`), 4 hotbar slots (`R`, `E`, `Q`, `F`), cooldowns, timed buffs (`Sprint`, `Battle Frenzy`, `Berserk`, `Divine Blessing`, `Deflection`, `Guardian`), and weapon requirements (`WeaponReq`).
3. **Combat Mechanics (`PlayerCombat` & `Player`):**
   - **Charge Slash:** Hold `attack` (~0.42s) until the player flashes gold, then release for a heavy armor-shredding strike.
   - **Proficiencies & Final Blows:** Matching weapons (`SWORD`, `AXE`, `FALCHION`) gain damage/speed from their proficiency passives and can proc Final Blows on basic attacks or chain directly from `Sword Lunge`, `Axe Reaper`, and `Falchion Flurry`.
   - **Defense & Counterplay:** `Deflection` redirects damage to MP (with a timed perfect-block window), `Guardian` absorbs damage up to a shield cap, and `Damage Reflection` bounces physical hits back.
4. **Unified 2D Scrollable Tree (`SkillTreeTab` & `SkillSlot`):** Supports both horizontal and vertical scrolling plus click-and-drag panning on empty canvas space, with `T7`–`T1` tier markers, `SkillTreeCanvas` drawing 2px prerequisite lines, `★` / `P★` capstone indicators on `SkillSlot`, and `DetailsPanel` showing `COST: X SP`, `GROUND AOE`, `WPN:`, `MP`, `CD`, and `REQ LV` tags.

## How the Godot Patterns Work
- **Source-Keyed Modifiers:** `PlayerSkills` pushes passive bonuses under `&"skills"` and temporary buffs under `&"skill_buffs"` in `StatsComponent`, keeping them cleanly isolated from `&"attributes"` and `&"equipment"`.
- **Safe Delayed Callbacks:** Multi-hit skills (`Backstab`, `Falchion Flurry`, `Blade Storm`) and Final Blow chains capture `player.get_instance_id()` and resolve `instance_from_id()` inside `SceneTreeTimer` lambdas so freed nodes never cause crashes.
- **Data-Driven Set Bonuses:** Equipping 2+ items with matching `set_id` (`&"poison_set"` or `&"storm_set"`) automatically activates the corresponding `SET_BONUS` skill without spending SP.
- **Dual Keyboard + Mouse Ground-Target Reticle (`SkillTargetReticle`):** Ground-targeted skills (`is_ground_targeted = true`) lock `Player` movement on press and spawn a coverage circle at `player.global_position`. Releasing right away quick-casts at your feet, while holding lets `WASD`/Arrows or mouse movement (converted from HD `1920×1080` coordinates into `480×270` `WorldViewport` space) move the reticle within `max_cast_range` before confirming on release/Left-Click (or canceling on Right-Click / `Esc` / `block`).
- **Gravity & Skyfall Ultimates (`SkillSingularity` & `SkillMeteorStorm`):** `Abyssal Singularity` uses `Enemy.apply_pull_force()` inside `_physics_process()` so pulled monsters slide cleanly around walls via `move_and_slide()` before detonating based on trapped count. `Starfall Cataclysm` spawns staggered 2.5D falling meteors with shrinking impact shadows that leave ticking magma pools.
- **Crystal Shatter & Chain Reactions (`SkillGlacialPrison` & `SkillChainReactions`):** `Glacial Prison` freezes enemies inside `ice_spire.png` crystals and marks them with `glacial_prison_shatter` metadata; heavy hits, kills, or expiry burst them into 6 piercing `ICE` shards. `Chain Detonation` uses `DamagePacket.chain_depth` (`MAX_CHAIN_DEPTH = 3`) and deferred `SkillAoeRing` spawns so elemental pack explosions cascade safely without infinite recursion.
- **Anime Time-Slow Multi-Slash (`SkillDimensionSever`):** Uses `Enemy.set_local_time_scale(0.12, ...)` so enemies slow down smoothly while the player's `Line2D` blinks and simultaneous climax detonations run at full frame rate, keeping `instance_from_id()` checks safe across delayed timers.

## How to Extend or Customize
- **Add a New Skill:**
  1. Add a `16x16` PNG to `assets/sprites/ui/skills/<id>.png`.
  2. Register it in `skills/skill_database.gd` (`_make_skill(...)`, optionally passing `sp_costs`, `ground_targeted`, `target_radius`, `max_cast_range`).
  3. Place its `id` in `_build_tree_columns()` in `ui/tabs/skill_tree_tab.gd`.
  4. If `ACTIVE`, implement its case in `skills/skill_executor.gd` (`execute()`, or `execute_at()` when `is_ground_targeted = true`).
- **Add a New Armor Set Skill:** Set `item.set_id` on your `.tres` gear resources and map the `set_id` to a skill in `PlayerEquipment.get_active_set_bonus_skills()`.
