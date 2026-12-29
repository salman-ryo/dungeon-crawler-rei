# Enemy, Mini-Boss & Boss/Calamity Health & Armor Bar System

## Purpose
Replaces the cramped `480×270` `ProgressBar` rectangles with a dedicated, tiered pixel-art health and *Arcuz 2*-style yellow armor bar system rendered in `HDWorldOverlay` (`1920×1080`, snapped to `4×` pixel steps) for normal/variant/elite/mini-boss enemies, and a bottom-center `BossHealthHUD` docked above `SkillHotbar` for Floor Wardens and Calamities.

## Key Files
- `assets/art/ui/health_bars/` — Pre-rendered pixel-art 9-slice frames (`normal_frame.png`, `elite_frame.png`, `miniboss_frame.png`, `boss_warden_frame.png`, `boss_calamity_frame.png`, `armor_frame.png`) and icons (`element_gem.png`, `elite_wing.png`, `armor_shield_icon.png`).
- `ui/hud/health_bars/enemy_bar_style.gd` (`EnemyBarStyle`) — Tier presets (`NORMAL`, `ELEMENTAL`, `ELITE`, `MINI_BOSS`, `BOSS_WARDEN`, `BOSS_CALAMITY`), pre-rendered texture cache, and enemy display name resolution.
- `ui/hud/health_bars/enemy_overhead_bar.gd` (`EnemyOverheadBar`) — Pooled HD widget with instant HP fill, top bevel highlight, trailing damage ghost bar, hit-flash & crit micro-shake, contextual visibility fade-in/out, thinner yellow Armor bar underneath, tier emblem, optional Mini-Boss title, and elemental status strip.
- `ui/hud/health_bars/enemy_bar_manager.gd` (`EnemyBarManager`) — Attached to `HDWorldOverlay` in `core/main.gd`; pools `EnemyOverheadBar` instances, maps active non-boss enemies by `get_instance_id()`, and projects `world_to_hd_screen()` snapped to `4px` steps.
- `ui/hud/health_bars/boss_health_hud.gd` (`BossHealthHUD`) — Attached to `$UI` in `core/main.gd`, anchored bottom-center above `SkillHotbar` (`offset_top = -222.0`, `offset_bottom = -134.0`); displays Boss Name, Epithet, phase threshold ticks, HP + trailing chip, yellow Armor bar, and active status pills.
- `entities/enemies/enemy_hp_bar.gd` — Facade routing updates to `EnemyBarManager` (with standalone `ProgressBar` fallback).
- `entities/enemies/enemy.gd`, `entities/enemies/enemy_variant_data.gd`, `entities/enemies/enemy_variant_applier.gd`, `entities/enemies/bosses/dragon_boss.gd` — Added `max_armor`, `armor`, `armor_damage_reduction`, `armor_regen_delay`, `armor_regen_rate`, `boss_title`, `boss_epithet`, `is_calamity`, `phase_thresholds`, and signals (`health_changed`, `armor_changed`, `armor_broken`, `combat_engaged_changed`).

## Required Behavior
1. **Contextual Overhead Visibility & Pooling:** Normal, Elemental Variant, and Elite bars stay hidden (`visible = false`, `_process` disabled) at 100% HP & 100% Armor—even when aggro'd—and fade in only after taking HP or Armor damage. Mini-Bosses appear on aggro or damage, and all bars fade out cleanly `2.5s` after returning to full/idle or immediately on death.
2. **Arcuz 2 Yellow Armor Bar:** Armored enemies (`rhino_beetle_*`, `stag_beetle_*`, `orc`, `dragon_boss`, plus `ELITE` and `MINI_BOSS` mutations) display a thinner yellow Armor bar below HP. Intact armor mitigates incoming HP damage (`armor_damage_reduction`, partially bypassed by `armor_pen`) while taking multiplied damage from `armor_damage_mult`. Reaching `0` emits `armor_broken`, plays `&"shield_block"`, and staggers the enemy.
3. **Boss & Calamity Command HUD:** Enemies in `"bosses"` suppress their overhead bar and register with `BossHealthHUD` above `SkillHotbar`, using Iron-Gold Warden framing (`Grommash`) or Crimson-Gold Calamity framing (`Pyreclaw`).
