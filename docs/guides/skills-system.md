# Learning Guide: Skills System & Skill Tree

## What Was Built
1. **Data-Driven Skill Catalog (`SkillData` & `SkillDatabase`):** Every skill is defined as a `SkillData` object with its branch (`Mobility`, `Blade Arts`, `Arcane`), tier (`1`–`3`), prerequisite, MP cost, cooldowns per rank, and accent color.
2. **Player Skill State (`PlayerSkills`):** Attached to `Player` (`scenes/player.tscn`), it tracks which skills are learned (`unlocked_ranks`), which 4 active skills sit on your hotbar (`assigned_slots`), and active cooldown timers.
3. **Dash Migration (`R`):** `Dash` is now an active skill pre-unlocked at Rank 1 in Slot 1 (`R`). Pressing `R` triggers `PlayerSkills.try_cast_slot(0)` -> `Player.execute_skill(&"dash", rank)`.
4. **HUD Hotbar & Skill Tree UI:**
   - `SkillHotbar` (`scenes/ui/skill_hotbar.tscn`) sits at the bottom-center of `Main/UI` and shows `R`, `E`, `Q`, `F` slots, MP cost, and live cooldown overlays.
   - `SkillTreeTab` (`scenes/ui/tabs/skill_tree_tab.tscn`, inside `PlayerMenuUI` opened with `K`) uses `SkillTreeCanvas` (`scripts/ui/tabs/skill_tree_canvas.gd`) to draw 2px prerequisite connector lines behind `SkillSlot` (`scripts/ui/tabs/skill_slot.gd`) icon tiles and a `T5`–`T1` tier rail. Skills without a custom icon yet display styled active/passive placeholder sprites (`placeholder_active.png` / `placeholder_passive.png`) tinted by `accent_color`, while `DetailsPanel` shows a `34x34` framed icon, color-coded stat tags, and Current vs. Next rank comparison.

## How the Godot Patterns Work
- **Source-Keyed Passive Stats:** `PlayerSkills._sync_passive_modifiers()` pushes passive bonuses into `StatsComponent.set_modifiers(&"skills", mods)`, keeping skill bonuses cleanly separated from `&"attributes"` and `&"equipment"`.
- **Signal-Driven UI:** `PlayerSkills` emits `skills_changed`, `slots_changed`, and `cooldowns_updated`. Both `SkillHotbar` and `SkillTreeUI` listen to these signals rather than polling every frame.
- **Safe Delayed Callbacks:** `Phantom Strike` uses `player.get_instance_id()` and `instance_from_id(player_id)` inside its `SceneTreeTimer` callback so it never holds a freed `Object` reference if the scene reloads.

## How to Extend or Customize
- **Add Pixel-Art Icons for More Skills:**
  1. Create a `16x16` or `24x24` transparent PNG in `assets/sprites/ui/skills/<skill_id>.png` (for example `assets/sprites/ui/skills/dash.png`).
  2. Pass `"res://assets/sprites/ui/skills/<skill_id>.png"` as the `icon_path` argument at the end of `_make_skill(...)` in `scripts/skills/skill_database.gd`.
  3. Both `SkillTreeTab` (tree tile + details preview) and `SkillHotbar` automatically switch from the `short_code` text fallback to the sprite!
- **Add a New Skill:**
  1. Add a `_register(_make_skill(...))` entry in `scripts/skills/skill_database.gd`.
  2. If it is `ACTIVE`, add a `match skill_id:` case in `scripts/skills/skill_executor.gd`.
  3. If it is `PASSIVE`, add its `StatModifier` logic in `PlayerSkills._sync_passive_modifiers()`.
- **Change Key Bindings:** Edit `skill_slot_1`..`4` or `toggle_skill_tree` in **Project -> Project Settings -> Input Map** (and update `PlayerSkills.SLOT_KEYS` if you rename the slot labels).
