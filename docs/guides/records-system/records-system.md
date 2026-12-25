# Records & Compendium System Guide

## What Was Built
- **`RecordsManager` Autoload (`core/records/records_manager.gd`):** Tracks every fish species you've caught (`count`, `best_size_cm`, `first_size_cm`, `last_size_cm`) and is structured with categories (`&"fish"`, `&"monsters"`, etc.) so a future Compendium/Bestiary Book UI can display pages for each category.
- **First-Catch Discovery Animation (`ui/fishing_ui.gd`):** The **first time** you catch a new fish species, `FishingUI` plays a celebratory pop-and-bob animation with its sprite, rarity, size, stats, and description.
- **Fast Repeat Catches:** Catching a fish you've already recorded skips the popup, shows a quick overhead bubble (noting if you beat your personal-best size!), and returns control immediately so you can manually cast again.

## How to Extend for Monsters / Book Pages
- Call `RecordsManager.record_discovery(&"monsters", enemy_id, {"display_name": ...})` when an enemy is defeated or inspected.
- Query `RecordsManager.get_all_records(&"fish")` or `RecordsManager.get_all_records(&"monsters")` to populate future Compendium Book pages.
- All records automatically save and load with `SaveManager` slots.
