# Feature Spec — Potions & Consumables System

## Purpose
Provide an Arcuz 2–inspired suite of consumable potions with tiered **Instant + Over-Time** recovery, status ailment curing, timed stat buffs, HUD quick-slots (`[5]`/`[6]`), and direct Bag consumption.

## Key Files
- `items/item_data.gd` — Extended `@export_group("Consumable")` with `restore_hp_over_time`, `restore_mp_over_time`, `regen_duration`, `cure_statuses`, `buff_id`, `buff_duration`, `buff_modifiers`, `consume_cooldown`, `consume_tint`, plus `get_consumable_summary_lines()`.
- `entities/player/player_consumables.gd` (`PlayerConsumables`) — Manages drink cooldown (`1.5s`), active HoT/MoT regen accumulators, status curing (`StatusEffectComponent.clear_all()`), timed `StatsComponent` modifiers (`&"potion_buff_<id>"`), player tint flash, and overhead feedback text.
- `entities/player/player.gd` — Attaches `PlayerConsumables`, ticks it in `_update_timers()`, clears active regens/buffs on death/revive, and binds `quick_potion_1` / `quick_potion_2`.
- `entities/player/player_inventory.gd` — Added `quick_potion_ids` (`2` slots), `quick_potions_changed`, auto-assignment on potion pickup, and save/load persistence in `export_save_data()` / `import_save_data()`.
- `ui/hud/skill_hotbar.gd` — Appends 2 live Quick-Potion slots (`[5]`/`[6]` or rebound keys) next to skills `1–4` with stack counts and drink cooldown timers.
- `ui/tabs/inventory_tab.gd` & `ui/tabs/inventory_slot.gd` — Adds a `Quick Potions` strip (`P1`/`P2`) below the paperdoll supporting drag-and-drop, `[5]`/`[6]` hover/select assignment, right-click unassign, and right-click/double-click consumption routed through `PlayerConsumables`.
- `core/main.gd` — Displays `REGEN`, `ATK+`, `DEF+`, and `SPD+` badges in `PlayerStatusStrip`.
- `project.godot` & `core/settings/settings_manager.gd` — Registered rebindable `quick_potion_1` (`5`) and `quick_potion_2` (`6`) input actions.
- `core/audio/sfx_config.gd` — Registered `&"potion_drink"`.
- `assets/art/items/potions/` & `data/items/consumables/`:
  - `health_potion_small.tres` (`+15` instant + `15` over `3s`)
  - `health_potion_medium.tres` (`+35` instant + `25` over `3s`)
  - `health_potion_large.tres` (`+85` instant + `35` over `3s`)
  - `mana_potion_small.tres` (`+12` instant + `13` over `3s`)
  - `mana_potion_medium.tres` (`+30` instant + `20` over `3s`)
  - `mana_potion_large.tres` (`+70` instant + `30` over `3s`)
  - `rejuvenation_elixir.tres` (`+60 HP / +45 MP` instant + `40 HP / 30 MP` over `3s`)
  - `panacea_potion.tres` (Cures Burn, Poison, Chill, Freeze, Shock, Arcane Mark + `+10 HP`)
  - `fury_elixir.tres` (`+8 ATK` for `20s`)
  - `ironbark_brew.tres` (`+8 DEF` for `20s`)
  - `swiftness_tonic.tres` (`+30 SPD` & `+0.2 ATK SPD` for `20s`)
- `data/loot/tier_*.tres` — Moderate potion drop weights added strictly to chest loot tables (none on destructible props or free starter bundles).

## Behavior Notes
- Higher-tier healing/mana potions restore a larger percentage instantaneously while topping up the remainder smoothly over `3.0s`.
- Drinking the same buff potion refreshes its `20s` duration cleanly rather than stacking infinitely.
- Trying to drink an HP or MP potion at full HP/MP refuses without wasting an item.
