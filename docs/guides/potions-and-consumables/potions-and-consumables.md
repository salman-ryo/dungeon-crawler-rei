# Guide: Potions & Consumables System

This guide covers the **11 potion types**, how drinking/quick-slots work, and how to add or tune potions in **Dungeon Hack & Slash**.

---

## 1. Potion Roster
All potion `.tres` files live in `data/items/consumables/` with `16×16` icons in `assets/art/items/potions/`:
- **Health Potions (Instant + 3s Regen):**
  - `health_potion_small.tres` — `+15 HP` instant + `15 HP` over `3s` (`30` total)
  - `health_potion_medium.tres` — `+35 HP` instant + `25 HP` over `3s` (`60` total)
  - `health_potion_large.tres` — `+85 HP` instant + `35 HP` over `3s` (`120` total)
- **Mana Potions (Instant + 3s Regen):**
  - `mana_potion_small.tres` — `+12 MP` instant + `13 MP` over `3s` (`25` total)
  - `mana_potion_medium.tres` — `+30 MP` instant + `20 MP` over `3s` (`50` total)
  - `mana_potion_large.tres` — `+70 MP` instant + `30 MP` over `3s` (`100` total)
- **Utility & Timed Buffs:**
  - `rejuvenation_elixir.tres` — `+60 HP / +45 MP` instant + `40 HP / 30 MP` over `3s`
  - `panacea_potion.tres` — Clears Burn, Poison, Chill, Freeze, Shock & Arcane Mark, plus `+10 HP`
  - `fury_elixir.tres` — `+8 ATK` for `20s`
  - `ironbark_brew.tres` — `+8 DEF` for `20s`
  - `swiftness_tonic.tres` — `+30 SPD` and `+0.2 ATK SPD` for `20s`

---

## 2. How to Use & Assign Consumables
- **From the Bag (`[I]`):** Right-click or double-click any potion (or edible fish) to consume it immediately.
- **Quick-Potion HUD Slots (`[5]` and `[6]`):**
  - The first health/mana potions you loot auto-assign into empty quick-slots.
  - Inside `[I]` Bag, drag any consumable onto the **Quick Potions (`P1` / `P2`)** strip below the paperdoll, or hover/select a consumable and press `5` or `6`. Right-click a quick-slot to clear it.
  - Both keys (`Potion Slot 1`, `Potion Slot 2`) are rebindable in **Settings → Controls**.
- **Cooldown & Status Badges:** Potions share a short `1.5s` drink cooldown. Active over-time regens (`REGEN`) and buffs (`ATK+`, `DEF+`, `SPD+`) appear under your HP/MP bars.

---

## 3. Adding or Tuning Potions
Select any `.tres` under `data/items/consumables/` and edit its **Consumable** properties in the Inspector:
- `restore_hp` / `restore_mp` — Instant recovery amount.
- `restore_hp_over_time` / `restore_mp_over_time` & `regen_duration` — Gradual HoT/MoT recovery tail.
- `cure_statuses` — Set `true` to cleanse active elemental ailments.
- `buff_id`, `buff_duration`, `buff_modifiers` — Timed `StatModifier` array (same `buff_id` refreshes duration instead of stacking).
- **Drop Rates:** Potions drop exclusively from **Treasure Chests** (`data/loot/tier_*.tres`), tuned conservatively in preparation for the future Potion Crafting Station.
