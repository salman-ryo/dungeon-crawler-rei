# Save/Load, Roguelike Run Snapshot & Town Stash Chest

## Purpose
Implements a Final Fantasy–style multi-slot Save/Load system, a safe Town Stash Chest in Oakhaven Village, and a roguelike dungeon death penalty where dying reverts the player to their pre-run snapshot (losing all items, equipment, gold, EXP, and levels gained during that run) while keeping chest items safe.

## Files
- **Autoloads:**
  - `core/save/stash_manager.gd` — persistent town chest storage (`24` unlocked slots, `48` max for future gold upgrades), smart stacking, Quick Stack, Deposit All, sorting, and filtering.
  - `core/save/save_manager.gd` — 4-slot JSON saves in `user://saves/slot_N.json`, playtime tracking, town-only save guard, and pre-run dungeon snapshot capture/restore.
- **World Prop & Art:**
  - `assets/art/props/stash_chest/stash_chest_closed.png` & `stash_chest_open.png` (`24x24` placeholder sprites; replace anytime).
  - `world/props/stash_chest.tscn/.gd` — interactive chest with `[G] Stash` prompt (`InteractPromptHelper`).
  - Placed in `world/village/village.tscn` under `NPCs/StashChest` at `(408, 348)`.
- **UI:**
  - `ui/stash_slot.gd`, `ui/stash_ui.tscn/.gd` — side-by-side Bag ↔ Stash Chest overlay with right-click/double-click/Shift+Click quick transfer, drag-and-drop, Quick Stack, Deposit All, Sort, category filter pills, and hover tooltip card.
  - `ui/save_load_ui.tscn/.gd` — 4-slot Final Fantasy–style Save/Load menu with full clickable slot cards (no side buttons), overwrite confirmation when selecting an occupied slot in Save mode, load confirmation (`Yes`/`Cancel`) in Load mode, and level/gold/location/playtime/timestamp cards.
  - Wired into `ui/settings_menu_ui.gd` (`save_requested`, `load_requested`, dungeon save block) and `core/main.tscn/.gd`.
- **Serialization Hooks Added:**
  - `core/story/story_flags.gd`
  - `entities/player/player_inventory.gd`
  - `entities/player/player_equipment.gd`
  - `entities/player/player_progression.gd`
  - `entities/player/player_skills.gd`
  - `world/dungeon/dungeon_manager.gd` (`unlocked_zone_ids`)
  - `entities/player/player.gd` (`revive()`)

## Rules & Behavior
- **Pre-run Snapshot (Option B):** When `DungeonManager.run_started` fires, `SaveManager` snapshots the player's `progression`, `skills`, `equipment`, and `inventory`. `StashManager` is **excluded** from the snapshot so chest items always survive.
- **Death Penalty:** Pressing Retry on death restores the pre-run snapshot (losing run gold, EXP, levels, AP/SP, skill ranks, and loot), resets `DungeonManager`, revives the player to full HP/MP, and returns to `Oakhaven Village` with a loss summary banner.
- **Gold:** Carried by the player only; cannot be stored in the chest.
- **Dungeon Save Restriction:** Saving from `SettingsMenuUI` is blocked while `DungeonManager.is_in_dungeon` is true.
- **Chest Capacity:** Starts with `24` unlocked slots (`6x4`), `48` total (`6x8` scrollable) with locked slots ready for future gold upgrades via `StashManager.unlock_more_slots()`.
