# Hit Combo System — Implementation Spec

## Purpose
Rewards continuous aggressive combat with an Arcuz-2-style hit combo bar in the top-left HUD. Landing direct hits (melee attacks and skills, excluding DoTs) increments the hit counter, refreshes a decaying combo bar, advances through 5 color-coded tiers with faster bar drain at higher tiers, and multiplies EXP earned from enemies killed while the combo is active.

## Files
- `components/hit_combo_component.gd` — `HitComboComponent` (`Node`) managing hit count, tier lookup, decaying timer, and signals.
- `ui/hit_combo_hud.tscn` / `ui/hit_combo_hud.gd` — `HitComboHUD` (`Control`) top-left HUD widget showing hit count (`56px`), EXP multiplier (`18px`), and draining timer bar.
- `entities/player/player.gd` — Instantiates `HitComboComponent` (`hit_combo`), exposes `register_combo_hit()` and `get_combo_exp_multiplier()`, and resets combo on `revive()`.
- `entities/enemies/enemy.gd` — Calls `packet.source.register_combo_hit()` inside `take_damage_packet()` for non-DoT hits with `total_damage > 0` before `_handle_death()`.
- `core/main.tscn` / `core/main.gd` — Mounts `HitComboHUD` at `(24, 118)` under `UI`, binds it to `Player`, and scales `exp_reward` in `_on_enemy_defeated()` by `player.get_combo_exp_multiplier()`.

## Combo Tiers
| Tier | Min Hits | EXP Multiplier | Bar Duration | Color |
| :--- | :---: | :---: | :---: | :--- |
| 0 | 1 | `1.0x` | `9.0s` | White `(1.0, 1.0, 1.0)` |
| 1 | 10 | `1.15x` | `7.8s` | Cyan `(0.35, 0.92, 1.0)` |
| 2 | 25 | `1.3x` | `6.6s` | Purple `(0.78, 0.45, 1.0)` |
| 3 | 50 | `1.5x` | `5.4s` | Red `(1.0, 0.32, 0.28)` |
| 4 | 100 | `2.0x` | `4.2s` | Gold `(1.0, 0.84, 0.22)` |

## Required Behavior
- **Hit Registration:** Basic attacks and skills increment the combo by `+1` per enemy hit. Damage-over-Time (`packet.is_dot == true`) ticks do not increment or refresh the combo.
- **Killing Blows:** `register_combo_hit()` runs before `_handle_death()` so a killing blow that crosses a tier threshold (e.g., 49 -> 50) immediately applies the new tier's EXP multiplier to that kill.
- **Timer & Persistence:** Taking damage from enemies does not break the combo. The timer pauses when `player._input_enabled` is `false` (e.g., dialogues/transitions) and resets to `0` when `time_remaining` reaches `0`.
- **HUD:** Hidden when `hit_count == 0`. Appears on the first hit with a punch scale tween, updates text/bar color per tier, and fades out over `0.2s` when the combo ends.
