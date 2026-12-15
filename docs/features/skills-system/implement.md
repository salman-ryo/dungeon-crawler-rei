# Feature Spec: Skills System & Skill Tree

## Purpose
Provides a data-driven active and passive skill system where the player spends **Skill Points (`SP`)** from `PlayerProgression` to learn/upgrade skills across a 3-branch Skill Tree and assigns unlocked active skills to a 4-slot HUD hotbar (`R`, `E`, `Q`, `F`). Migrates `Dash` from a hardcoded player action into Skill Slot 1 (`R`).

## Key Files
- `project.godot` — Input actions: `skill_slot_1` (`R`), `skill_slot_2` (`E`), `skill_slot_3` (`Q`), `skill_slot_4` (`F`), `toggle_skill_tree` (`K`).
- `scripts/skills/skill_data.gd` (`SkillData`) — Resource schema (`id`, `display_name`, `short_code`, `icon`, `kind`, `branch`, `tier`, `max_rank`, `required_level`, `prerequisite_id`, `prerequisite_rank`, `mp_cost`, `cooldown_by_rank`).
- `scripts/skills/skill_database.gd` (`SkillDatabase`) — Registry of all 15 skills (5 tiers × 3 branches) across `MOBILITY`, `BLADE_ARTS`, and `ARCANE_GRIT`, with optional `icon_path` loading (currently `dash` → `res://assets/sprites/ui/skills/dash.png`).
- `assets/sprites/ui/skills/dash.png` — `24x24` pixel-art Dash skill icon shared by `SkillTreeTab` and `SkillHotbar`.
- `scripts/skills/skill_executor.gd` (`SkillExecutor`) — Active skill execution dispatch.
- `scripts/skills/skill_aoe_ring.gd` (`SkillAoeRing`) — Expanding AoE ring VFX + optional enemy slow (`apply_slow`).
- `scripts/skills/skill_projectile.gd` (`SkillProjectile`) — Directional raycasted projectile (`Arcane Bolt`, piercing `Shockwave Thrust`).
- `scripts/player/player_skills.gd` (`PlayerSkills`) — Node attached to `Player` tracking `unlocked_ranks`, `assigned_slots`, `cooldowns`, SP spending, and `&"skills"` `StatModifier`s.
- `scripts/player/player.gd` / `scenes/player.tscn` — `PlayerSkills` child node, `skill_slot_1..4` input handling, `execute_skill()`, `has_mp()` / `spend_mp()` / `restore_mp()`, and passive MP regeneration.
- `scripts/enemy/enemy.gd` — Added `apply_slow(multiplier, duration)` for `Frost Nova`.
- `scenes/ui/skill_hotbar.tscn` / `scripts/ui/skill_hotbar.gd` — Bottom-center 4-slot HUD hotbar (renders `skill.icon` when set, falling back to `short_code`).
- `scenes/ui/tabs/skill_tree_tab.tscn` / `scripts/ui/tabs/skill_tree_tab.gd` — Skills tab inside `PlayerMenuUI` (`[K]`): renders each skill as a `40x40` icon tile (with `TextureRect` icon or `short_code` fallback, hotbar key badge, passive `P` badge, and `rank/max_rank` badge) plus a `28x28` icon preview and full text info in `DetailsPanel`.
- `scenes/main.tscn` / `scripts/arena/main.gd` — `SkillsButton`, `SkillHotbar`, `SkillTreeUI` wiring and `[K]` / `[I]` / `Esc` modal toggling.

## Behavior
- **Starting State:** `dash` starts unlocked at Rank 1 and assigned to Slot 1 (`R`), while `PlayerProgression` retains `1` starting `SP`.
- **Passive Modifiers:** `Fleet Foot` (+SPD, -Cooldowns), `Weapon Mastery` (+ATK, +ASPD), and `Mana Flow` (+Max MP, +MP Regen) update `StatsComponent` under source `&"skills"` and `Player.get_max_mp()`.
- **Hotbar Assignment:** Active skills can be assigned or swapped between `R`, `E`, `Q`, and `F` from `SkillTreeUI` at any time once Rank 1+ is learned.
- **Bottom-to-Top Scrollable Tree:** `SkillTreeUI` renders each branch from `Tier 1` at the bottom upward (`▲`) inside `TreeScroll` (`ScrollContainer`), auto-scrolling to the bottom on open.
