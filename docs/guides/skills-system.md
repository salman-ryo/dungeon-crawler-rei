# Learning Guide: Skills System & Skill Tree

## What Was Built
1. **Data-Driven Skill Catalog (`SkillData` & `SkillDatabase`):** Every skill is defined as a `SkillData` object with its branch (`Mobility`, `Blade Arts`, `Arcane`), tier (`1`–`3`), prerequisite, MP cost, cooldowns per rank, and accent color.
2. **Player Skill State (`PlayerSkills`):** Attached to `Player` (`scenes/player.tscn`), it tracks which skills are learned (`unlocked_ranks`), which 4 active skills sit on your hotbar (`assigned_slots`), and active cooldown timers.
3. **Dash Migration (`R`):** `Dash` is now an active skill pre-unlocked at Rank 1 in Slot 1 (`R`). Pressing `R` triggers `PlayerSkills.try_cast_slot(0)` -> `Player.execute_skill(&"dash", rank)`.
4. **HUD Hotbar & Skill Tree UI:**
   - `SkillHotbar` (`scenes/ui/skill_hotbar.tscn`) sits at the bottom-center of `Main/UI` and shows `R`, `E`, `Q`, `F` slots, MP cost, and live cooldown overlays.
   - `SkillTreeUI` (`scenes/ui/skill_tree_ui.tscn`, opened with `K` or `[K] Skills`) lets you spend `SP` to learn/upgrade skills and assign unlocked active skills to any hotbar slot.

## How the Godot Patterns Work
- **Source-Keyed Passive Stats:** `PlayerSkills._sync_passive_modifiers()` pushes passive bonuses into `StatsComponent.set_modifiers(&"skills", mods)`, keeping skill bonuses cleanly separated from `&"attributes"` and `&"equipment"`.
- **Signal-Driven UI:** `PlayerSkills` emits `skills_changed`, `slots_changed`, and `cooldowns_updated`. Both `SkillHotbar` and `SkillTreeUI` listen to these signals rather than polling every frame.
- **Safe Delayed Callbacks:** `Phantom Strike` uses `player.get_instance_id()` and `instance_from_id(player_id)` inside its `SceneTreeTimer` callback so it never holds a freed `Object` reference if the scene reloads.

## How to Extend or Customize
- **Add a New Skill:**
  1. Add a `_register(_make_skill(...))` entry in `scripts/skills/skill_database.gd`.
  2. If it is `ACTIVE`, add a `match skill_id:` case in `scripts/skills/skill_executor.gd`.
  3. If it is `PASSIVE`, add its `StatModifier` logic in `PlayerSkills._sync_passive_modifiers()`.
- **Change Key Bindings:** Edit `skill_slot_1`..`4` or `toggle_skill_tree` in **Project -> Project Settings -> Input Map** (and update `PlayerSkills.SLOT_KEYS` if you rename the slot labels).
