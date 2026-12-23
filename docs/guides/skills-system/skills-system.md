# Learning Guide: Skills System & Skill Tree

## What Was Built
1. **Arcuz-2 Skill Catalog (`SkillData` & `SkillDatabase`):** 34 skills organized across 4 branches (`MOBILITY`, `COMBAT`, `WEAPONRY`, `ARCANE`) from `T1`–`T6` plus a `SET_BONUS` row (`Poison Orbs`, `Chain Lightning`), with `16x16` pixel-art icons (`NEAREST`) and `Dash` preserved unchanged at Tier 1.
2. **Player Skill State & Buffs (`PlayerSkills`):** Attached to `Player` (`scenes/player.tscn`), it tracks learned ranks (`unlocked_ranks`), active set-bonus skills (`active_set_skills`), 4 hotbar slots (`R`, `E`, `Q`, `F`), cooldowns, timed buffs (`Sprint`, `Battle Frenzy`, `Berserk`, `Divine Blessing`, `Deflection`, `Guardian`), and weapon requirements (`WeaponReq`).
3. **Combat Mechanics (`PlayerCombat` & `Player`):**
   - **Charge Slash:** Hold `attack` (~0.42s) until the player flashes gold, then release for a heavy armor-shredding strike.
   - **Proficiencies & Final Blows:** Matching weapons (`SWORD`, `AXE`, `FALCHION`) gain damage/speed from their proficiency passives and can proc Final Blows on basic attacks or chain directly from `Sword Lunge`, `Axe Reaper`, and `Falchion Flurry`.
   - **Defense & Counterplay:** `Deflection` redirects damage to MP (with a timed perfect-block window), `Guardian` absorbs damage up to a shield cap, and `Damage Reflection` bounces physical hits back.
4. **Unified 2D Scrollable Tree (`SkillTreeTab`):** Supports both horizontal and vertical scrolling plus click-and-drag panning on empty canvas space, with `SkillTreeCanvas` drawing 2px prerequisite lines and `DetailsPanel` showing `WPN:`, `MP`, `CD`, and `REQ LV` tags.

## How the Godot Patterns Work
- **Source-Keyed Modifiers:** `PlayerSkills` pushes passive bonuses under `&"skills"` and temporary buffs under `&"skill_buffs"` in `StatsComponent`, keeping them cleanly isolated from `&"attributes"` and `&"equipment"`.
- **Safe Delayed Callbacks:** Multi-hit skills (`Backstab`, `Falchion Flurry`, `Blade Storm`) and Final Blow chains capture `player.get_instance_id()` and resolve `instance_from_id()` inside `SceneTreeTimer` lambdas so freed nodes never cause crashes.
- **Data-Driven Set Bonuses:** Equipping 2+ items with matching `set_id` (`&"poison_set"` or `&"storm_set"`) automatically activates the corresponding `SET_BONUS` skill without spending SP.

## How to Extend or Customize
- **Add a New Skill:**
  1. Add a `16x16` PNG to `assets/sprites/ui/skills/<id>.png`.
  2. Register it in `scripts/skills/skill_database.gd` (`_make_skill(...)`).
  3. Place its `id` in `_build_tree_columns()` in `scripts/ui/tabs/skill_tree_tab.gd`.
  4. If `ACTIVE`, implement its case in `scripts/skills/skill_executor.gd`.
- **Add a New Armor Set Skill:** Set `item.set_id` on your `.tres` gear resources and map the `set_id` to a skill in `PlayerEquipment.get_active_set_bonus_skills()`.
