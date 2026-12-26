# Feature Spec — Compendium Book

## Purpose
Standalone, illustrated pixel-art Compendium Book (`BookUI`) accessible anytime via `[B]` (`toggle_book`), the top-right HUD Book button (`BookShortcutHUD`), or the `Book [B]` shortcut inside `PlayerMenuUI`. Records and displays discovered entries across four dedicated sections—**Fish**, **Monsters**, **Mutations** (Elemental Variants, Elites & Mini-Bosses), and **Calamities** (Bosses)—while keeping unseen entries completely hidden until caught or defeated.

## Key Files
- **Pixel-Art Sprites (Aseprite MCP):**
  - `assets/art/ui/book/book_spread.png` (`360×220`) — Dark gilded grimoire cover, brass clasps, stacked page block, warm parchment two-page spread, and stitched spine.
  - `assets/art/ui/book/calamity_spread_overlay.png` (`360×220`) — Crimson-and-gold filigree borders and bottom-spine wax seal overlay for **Calamities**.
  - `assets/art/ui/book/book_tabs.png` (`256×48`, `64×24` cells) — Ribbon bookmark tabs for Fish, Monsters, Mutations, and Calamities (inactive & active states).
  - `assets/art/ui/book/book_ornaments.png` (`192×96`) — Gold & Crimson-Gold portrait frames, HUD book icon, unread pip, star seal, `[X]` clasps, page-turn arrows, and dividers.
- **Audio & Input:**
  - `assets/audio/sfx/ui/book_open.wav`, `book_close.wav`, `book_page_flip.wav`
  - `core/audio/sfx_config.gd` (`&"book_open"`, `&"book_close"`, `&"book_page_flip"`, `&"book_tab_switch"`)
  - `project.godot` (`toggle_book` bound to `[B]`) & `core/settings/settings_manager.gd` (`REBINDABLE_ACTIONS`)
- **Data & Tracking:**
  - `core/records/bestiary_entry_data.gd` (`BestiaryEntryData`)
  - `core/records/bestiary_registry.gd` (`BestiaryRegistry` — 25 monster variants + `mage`, 15 mutation strains + `orc_miniboss`, and Calamities `dragon_boss` & Floor-Boss `orc`)
  - `core/records/records_manager.gd` (`CATEGORY_FISH`, `CATEGORY_MONSTERS`, `CATEGORY_MUTATIONS`, `CATEGORY_CALAMITIES`, `record_enemy_defeat()`, unread tracking)
  - `entities/enemies/enemy_variant_applier.gd` (preserves `enemy.variant_data`)
  - `entities/enemies/enemy.gd` (`_handle_death()` hooks `RecordsManager.record_enemy_defeat(self)` and `PromptManager.show_unlock_banner()`)
- **UI & Integration:**
  - `ui/modals/book_ui.tscn` / `ui/modals/book_ui.gd` (`BookUI`)
  - `ui/modals/book_pages/book_page_helper.gd` (`BookPageHelper`)
  - `ui/modals/book_pages/book_fish_page.gd` (`BookFishPage`)
  - `ui/modals/book_pages/book_monsters_page.gd` (`BookMonstersPage`)
  - `ui/modals/book_pages/book_mutations_page.gd` (`BookMutationsPage`)
  - `ui/modals/book_pages/book_calamities_page.gd` (`BookCalamitiesPage`)
  - `ui/hud/book_shortcut_hud.tscn` / `ui/hud/book_shortcut_hud.gd` (`BookShortcutHUD`)
  - `ui/menus/player_menu_ui.tscn` / `ui/menus/player_menu_ui.gd` (`BookButton` / `book_requested`)
  - `core/main.tscn` / `core/main.gd` (`_is_book_shortcut_blocked()`, `_on_book_ui_visibility_toggled()`)

## Node Hierarchy (`BookUI`)
- `BookUI` (`Control`, `PROCESS_MODE_ALWAYS`, `1920x1080` HD UI)
  - `Backdrop` (`ColorRect`)
  - `CenterContainer/BookRoot` (`Control`, `1440×880` — exact `4×` pixel scale)
    - `TabRow` (`HBoxContainer`) — 4 ribbon tabs with unread crimson wax pips
    - `BookSpread` (`TextureRect`, `TEXTURE_FILTER_NEAREST`)
    - `CalamityOverlay` (`TextureRect`, `TEXTURE_FILTER_NEAREST`)
    - `LeftPageArea` / `RightPageArea` (`Control`) — empty-state boxes + mounted page controllers
    - `PrevPageButton` / `NextPageButton` (`TextureButton`), `PageLabel`, `CloseButton`, `FooterHintLabel`

## Required Behavior
- **Discovery Only (No Silhouettes):** Uncaught fish and undefeated monsters, mutations, or calamities are completely hidden. Empty sections display a clean parchment prompt explaining how to record entries.
- **Routing Defeats:**
  - Enemies in group `"bosses"` record into `calamities` (e.g. `dragon_boss`, or `orc` when spawned as a Floor Boss). If also carrying a variant tier, the mutation records into `mutations`.
  - Non-boss `orc` encounters without a variant record into `mutations` (`&"orc_miniboss"`).
  - Standard/variant monsters record into `monsters`; if carrying `ELEMENTAL_VARIANT`, `ELITE`, or `MINI_BOSS`, their `<strain>_<tier>` mutation also records into `mutations` with observed host species and extra abilities (`unlocked_extras`).
- **Pausing & Blocking:** Opening `BookUI` pauses `get_tree().paused` (keeping music running), closes `PlayerMenuUI` if open, disables player input, hides overlapping HUD widgets, and clears unread pips on the viewed section.
