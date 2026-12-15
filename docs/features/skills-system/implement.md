# Feature Spec: Skills System & Skill Tree

## Purpose
Provides an Arcuz-2-style data-driven skill system across **34 skills** (4 main branches `T1`–`T6` + 2 `SET_BONUS` skills) where the player spends **Skill Points (`SP`)** from `PlayerProgression` to learn/upgrade skills on a single unified 2D-scrollable Skill Tree canvas and assigns active/set-bonus skills to the 4-slot HUD hotbar (`R`, `E`, `Q`, `F`). `Dash` remains unchanged at Tier 1 of Mobility in Slot 1 (`R`).

## Key Files
- `project.godot` — Input actions: `skill_slot_1` (`R`), `skill_slot_2` (`E`), `skill_slot_3` (`Q`), `skill_slot_4` (`F`), `toggle_skill_tree` (`K`).
- `scripts/skills/skill_data.gd` (`SkillData`) — Resource schema (`id`, `display_name`, `short_code`, `icon`, `kind` [`ACTIVE`, `PASSIVE`, `SET_BONUS`], `branch` [`MOBILITY`, `COMBAT`, `WEAPONRY`, `ARCANE`, `SET_BONUS`], `tier`, `max_rank`, `required_level`, `prerequisite_id`, `prerequisite_rank`, `required_weapon_type` [`ANY`, `SWORD`, `AXE`, `FALCHION`, `DUAL_WIELD`, `SHIELD`], `chain_skill_id`, `mp_cost`, `cooldown_by_rank`, `element`).
- `scripts/skills/skill_database.gd` (`SkillDatabase`) — Registry of all **34 skills** across 4 branches (`MOBILITY`, `COMBAT`, `WEAPONRY`, `ARCANE`) + 2 `SET_BONUS` skills (`poison_orbs`, `chain_lightning`).
- `assets/sprites/ui/skills/*.png` — `dash.png` (unchanged) + 33 `16x16` pixel-art skill icons (`texture_filter = NEAREST`).
- `scripts/skills/skill_executor.gd` (`SkillExecutor`) — Active & set-bonus skill execution dispatch, Final Blow chaining, and `Chain Lightning` `Line2D` arcing.
- `scripts/skills/skill_aoe_ring.gd` (`SkillAoeRing`), `scripts/skills/skill_projectile.gd` (`SkillProjectile`), `scripts/skills/skill_orbit_orbs.gd` (`SkillOrbitOrbs`), `scripts/skills/skill_storm_wisp.gd` (`SkillStormWisp`) — Combat VFX, orbiting elemental orbs/barrier, and autonomous storm wisp.
- `scripts/player/player_skills.gd` (`PlayerSkills`) — Tracks `unlocked_ranks`, `assigned_slots`, `active_set_skills`, `cooldowns`, timed buffs (`_active_buffs`), weapon requirement checks, HP/MP regen, inventory bonus slots, and `Enlightenment` attribute bonuses.
- `scripts/player/player_combat.gd` (`PlayerCombat`) — `Charge Slash` hold-to-charge, weapon proficiencies, Final Blow procs & chains, `Dual Wield` / `Cross Slash`, `Assassin` backstab, `Battle Frenzy`, and `Divine Blessing`.
- `scripts/player/player.gd` — Charge input handling, HP/MP regen, `Deflection` stance (MP redirect + perfect block), `Guardian` barrier absorption, `Damage Reflection`, and equipment set-bonus sync.
- `scripts/ui/tabs/skill_tree_tab.tscn` / `scripts/ui/tabs/skill_tree_tab.gd` — Unified 2D `ScrollContainer` (`AUTO` H/V scroll + click-drag panning), `T6`–`T1` tier rail, 4 branches (with `WEAPONRY` sub-columns), dedicated `SET` row, `SkillTreeCanvas` 2px connector lines, and inspector with weapon tags.

## Behavior
- **Starting State:** `dash` starts unlocked at Rank 1 and assigned to Slot 1 (`R`), while `PlayerProgression` retains `1` starting `SP`.
- **Weapon & Set Bonus Hooks:** `PlayerEquipment` exposes `set_id` counting (`get_active_set_bonus_skills()`) and off-hand weapon hooks (`equip_offhand()`); `SkillTreeTab` displays `WPN:` requirement tags in the inspector.
- **Combat Procs & Charge:** Holding `attack` with `Charge Slash` learned charges a golden flash/halo strike with bonus damage and armor shred; weapon skills (`Sword Lunge`, `Axe Reaper`, `Falchion Flurry`) chain into their matching Final Blow passive when learned.
