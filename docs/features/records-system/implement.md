# Records & Compendium System — Implementation Spec

## Purpose
Provides a persistent, category-based discovery and record-tracking autoload (`RecordsManager`) for fish, monsters, and future compendium book pages, plus an animated first-time fish discovery reveal in `FishingUI`.

## Files
- `core/records/records_manager.gd` — `RecordsManager` autoload (`CATEGORY_FISH`, `CATEGORY_MONSTERS`, `record_fish_catch()`, `record_discovery()`, `has_record()`, `get_record()`, `get_all_records()`, `export_save_data()`, `import_save_data()`).
- `project.godot` — Registers `RecordsManager` autoload.
- `core/save/save_manager.gd` — Persists `records` dictionary in save slots (`save_to_slot` / `load_from_slot`).
- `ui/fishing_ui.tscn` / `ui/fishing_ui.gd` — Integrates `RecordsManager.record_fish_catch()` in `_finish_catch()`, hiding the bottom `MainPanel` and presenting a centered full-screen `DiscoveryOverlay` (`cinematic_spotlight.gdshader`, `GlowAura`, `192×192` leaping/bobbing fish sprite, particle splash burst, and centered info card) only on first-time species discovery, while closing immediately with a head bubble on repeat catches.

## Required Behavior
- **First Catch:** `record_fish_catch(fish, size_cm)` marks `is_new_species = true` the first time a `fish.id` is caught. `FishingUI` displays `NEW FISH RECORD!` with fish sprite, stats, description, elastic pop/flash/bob animation, and waits for manual dismissal before returning to manual casting.
- **Repeat Catch:** `is_new_species = false`. `FishingUI` skips the discovery card, shows a brief overhead bubble (`Caught <Name>! (<size> cm)` or `New Best! ...`), and closes immediately so the player can manually cast again.
- **Extensibility:** `record_discovery(category, entry_id, meta)` and `get_all_records(category)` support future compendium pages (monsters, items, etc.) without changing the save format.
