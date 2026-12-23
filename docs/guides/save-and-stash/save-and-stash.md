# Learning Guide: Save/Load, Roguelike Death & Town Stash Chest

## What Was Built
1. **Town Stash Chest (`StashManager` + `StashChest` + `StashUI`):**
   - A chest right in Oakhaven Village Town Square (`(408, 348)`).
   - Starts with **24 unlocked slots** out of **48 total** (the extra 24 show as `LOCK` slots for future gold upgrades).
   - Stores **items only** (gold stays on your character).
   - Move items effortlessly with **right-click**, **double-click**, **Shift+Click**, or **drag-and-drop**.
   - Includes **Quick Stack >>** (Terraria-style: deposits bag items that already exist in the chest), **Deposit All >>**, **Sort Chest**, and category filters (`All`, `Gear`, `Use`, `Misc`).

2. **Pre-Run Dungeon Snapshot & Death Rollback (`SaveManager`):**
   - Whenever you enter a dungeon, `SaveManager` takes a snapshot of your character (`level`, `EXP`, `gold`, `attributes`, `skills`, `equipment`, and `inventory`).
   - If you **die** in the dungeon and click **Retry**, you respawn back in Oakhaven Village reverted to that exact pre-run snapshot — losing everything gained during that failed run. Anything stored in the **Town Chest** stays completely safe!

3. **Final Fantasy–Style Save/Load (`SaveLoadUI`):**
   - Open Pause (`Esc`) → **Save** or **Load** to pick from **4 save slots** (`user://saves/slot_1.json` .. `slot_4.json`).
   - Occupied slots show Location, Level, Gold, Playtime, and Last Saved timestamp.
   - Click any slot card directly: saving over an occupied slot asks for overwrite confirmation, and selecting a slot to load asks `Yes`/`Cancel` before loading.
   - **Saving is disabled inside dungeons** — you must be in town to save.

## How It Works in Godot
- **Autoload Singletons:** `StashManager` and `SaveManager` are registered in `project.godot` so they survive zone changes and scene reloads.
- **Data Serialization:** Every system (`PlayerInventory`, `PlayerEquipment`, `PlayerProgression`, `PlayerSkills`, `StoryFlags`, `QuestManager`, `DungeonManager`, `StashManager`) exposes `export_save_data()` and `import_save_data(data)` returning plain JSON-safe Dictionaries and Arrays.
- **Item Lookup:** Items are saved with both `resource_path` and `item_id` so loading works even if files move later (falling back to `QuestManager.find_item_by_id()`).
- **Signal-Driven UI:** `SettingsMenuUI` emits `save_requested` / `load_requested`; `Main` coordinates pausing, opening `SaveLoadUI`, and reloading Oakhaven Village after loading a save.

## How to Customize / Extend
- **Swap Chest Art:** Replace `assets/art/props/stash_chest/stash_chest_closed.png` and `stash_chest_open.png` with your own `24x24` pixel art (or export from Aseprite to the same filenames).
- **Unlock More Chest Slots (Gold Upgrade):** Call `StashManager.unlock_more_slots(8)` from an NPC or shop interaction after charging gold.
- **Change Save Slot Count:** Adjust `const MAX_SLOTS: int = 4` in `core/save/save_manager.gd`.
- **Add New Persistent Data:** Add a key to `payload` in `SaveManager.save_to_slot()` and restore it in `SaveManager.load_from_slot()`.
