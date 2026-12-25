# Hit Combo System Guide

## What Was Built
An Arcuz-2-style **Hit Combo System** that rewards keeping up the pressure in combat:
- **Hit Counter & Decaying Bar:** Landing a direct hit on an enemy (melee or skill, `+1` per enemy hit) shows a combo bar in the top-left HUD under your SP/AP readout.
- **Tiered Colors & Faster Drain:** As your hit count climbs, the hit text and bar change color and the timer drains faster (`9.0s` down to `4.2s`), making high combos exciting to maintain.
- **EXP Multiplier:** Any monster killed while the combo bar is active grants multiplied EXP (up to **2.0x** at 100+ hits).

## How It Works in Godot
1. **`HitComboComponent` (`components/hit_combo_component.gd`):**
   - Attached as a child of `Player` in `entities/player/player.gd`.
   - Stores `COMBO_TIERS` as an `Array[Dictionary]` (threshold, multiplier, duration, color, label).
   - Emits `combo_changed`, `combo_timer_updated`, and `combo_ended` signals so the UI stays decoupled from gameplay logic.
2. **Enemy Hit Hook (`entities/enemies/enemy.gd`):**
   - Inside `take_damage_packet(packet)`, if `not packet.is_dot` and `result.total_damage > 0`, it notifies `packet.source.register_combo_hit()` **before** `_handle_death()`. That way, even a killing blow counts toward your combo and boosts its own EXP!
3. **EXP Scaling (`core/main.gd`):**
   - `_on_enemy_defeated(exp_reward)` asks `player.get_combo_exp_multiplier()` and multiplies `exp_reward` before calling `player.gain_exp(...)`.
4. **`HitComboHUD` (`ui/hit_combo_hud.tscn` / `ui/hit_combo_hud.gd`):**
   - Mounted in `core/main.tscn` under `UI` at `(24, 118)`.
   - Uses a `Tween` for a punch-scale pop on every hit (larger pop on tier-up) and a `0.2s` fade-out when the timer expires.

## How to Customize
- **Tune Tiers, Colors, or Drain Speeds:** Edit `COMBO_TIERS` in `components/hit_combo_component.gd` to add/remove tiers, change `min_hits`, `exp_multiplier`, `duration`, or `color`.
- **Reposition the Bar:** Select `HitComboHUD` inside `core/main.tscn` and adjust its `offset_left`/`offset_top` in the Inspector.
