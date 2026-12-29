# Enemy Health & Armor Bars Guide

## What Was Built
We replaced the tiny `3px`-tall world-space `ProgressBar` above enemies with a two-part, modern pixel-art RPG bar system:
1. **Pooled Overhead Bars (`HDWorldOverlay`):** Normal monsters, Elemental Variants, Elites, and Mini-Bosses now get crisp `4×`-aligned pixel-art frames that stay hidden while idle at full HP, pop in when aggro'd or hit, show a bright trailing damage chip on hits, and display a thinner yellow **Armor bar** underneath HP when armored.
2. **Bottom-Center Boss Command Bar (`BossHealthHUD`):** Floor Wardens (like **Grommash**) and Calamities (like **Pyreclaw**) hide their overhead bar and instead display a wide, framed command bar right above the Skill Hotbar with their name, epithet, phase divider ticks, HP, trailing chip, and yellow Armor bar.

## How It Works in Godot
- **Performance via Pooling & Sleeping `_process()`:** `EnemyBarManager` pre-allocates 16 `EnemyOverheadBar` widgets under `HDWorldOverlay` and reuses them as enemies spawn and die. Each bar sets `set_process(false)` whenever it is hidden or its trailing-damage/fade animation finishes, so idle enemies cost almost zero CPU.
- **Pre-Rendered 9-Slice Pixel Art:** Frames in `assets/art/ui/health_bars/` are small pixel-art PNGs stretched with `NinePatchRect` (`TEXTURE_FILTER_NEAREST`), keeping corners sharp at any width.
- **Armor & `armor_damage_mult`:** In `entities/enemies/enemy.gd`, `take_damage_packet()` routes `DamagePacket.armor_damage_mult` and `armor_pen` against `enemy.armor`. Heavy finishers and Axe attacks shred the yellow bar faster and trigger an `armor_broken` stagger when it hits `0`.

## How to Customize or Extend
- **Tune Tier Colors & Sizes:** Edit `EnemyBarStyle.get_preset()` in `ui/hud/health_bars/enemy_bar_style.gd`.
- **Give Any Enemy Armor:** Select the enemy `.tscn` (or edit `_init_default_armor_and_bar_profile()` in `entities/enemies/enemy.gd`) and set `@export var max_armor`, `armor_damage_reduction`, `armor_regen_delay`, and `armor_regen_rate` under **Armor & Bar Display**.
- **Add a New Boss / Calamity:** Add the boss to the `"bosses"` group, and set `boss_title`, `boss_epithet`, `is_calamity`, and `phase_thresholds` (e.g. `[0.66, 0.33]`) on the boss script or scene.
