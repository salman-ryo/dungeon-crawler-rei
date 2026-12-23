# Guide: Attributes & Stat Scaling System

## What Was Built
Instead of starting with `0` in every attribute and using disconnected hardcoded combat stats, the player's Level 1 stats are now **derived directly from starting attributes** (`5 STR`, `5 AGI`, `5 VIT`, `5 INT`) plus a small naked baseline, and scale smoothly as you level up and spend Attribute Points (`5 AP` per level).

## How Stats Are Calculated
`StatsComponent` (`scripts/components/stats_component.gd`) combines:
1. **Naked Base Stats** (set by `Player` in `scripts/player/player.gd`):
   - `25` Max HP, `20` Max MP, `0` ATK, `0` DEF, `120` Move Speed, `0.90x` Attack Speed, `0%` Crit Chance.
2. **Attributes & Level Growth** (synced by `PlayerProgression._sync_stats()`):
   - **STR** (`5` at Lv 1): `+2 ATK` per point → `10 ATK` unarmed (`12 ATK` with Iron Sword).
   - **AGI** (`5` at Lv 1): `+3 SPD`, `+2% ASPD`, `+1% CRIT` per point → `135 SPD`, `0.99x ASPD`, `5% CRIT`.
   - **VIT** (`5` at Lv 1): `+15 Max HP`, `+1 DEF` per point → `100 Max HP`, `5 DEF`.
   - **INT** (`5` at Lv 1): `+6 Max MP`, `+1% CRIT` per point (also boosts `Arcane Bolt` & `Frost Nova` damage) → `50 Max MP`, `+5% CRIT` (`10% CRIT` total at Lv 1).
   - **Per-Level Innate Growth** (each level above 1): `+10 Max HP`, `+4 Max MP`, `+1 ATK`.
3. **Equipment & Passive Skills**: Applied via `StatModifier` resources under `&"equipment"` and `&"skills"`.

## How to Tune It
- Select `Player` in `scenes/player.tscn` to tweak the naked base stats (`max_hp`, `max_mp`, `move_speed`, `base_attack_speed`).
- Select `PlayerProgression` under `Player` to tune `starting_strength` / `agility` / `vitality` / `intelligence`, `attribute_points_per_level`, or `level_hp_growth` / `level_mp_growth` / `level_atk_growth`.
