# Feature: Unified Tabbed Player Menu UI

## Purpose
Consolidate separate player modal windows (Inventory/Equipment, Attributes/Character Info, and Skill Tree) into a single tabbed `PlayerMenuUI` container that supports direct shortcut keys per tab and allows future systems (e.g. Quests, Crafting, Bestiary) to register their own tabs at runtime.

## Files
- `project.godot` — Added `toggle_attributes` (`C`, physical keycode `67`) alongside `toggle_inventory` (`I` / `Tab`) and `toggle_skill_tree` (`K`).
- `scenes/ui/player_menu_ui.tscn` / `scripts/ui/player_menu_ui.gd` (`PlayerMenuUI`) — Centered `540x234` modal shell with `TabBar`, shared `LV | AP | SP` `SummaryLabel`, `CloseButton`, `TabContent`, and automatic shortcut handling.
- `scenes/ui/tabs/inventory_tab.tscn` / `scripts/ui/tabs/inventory_tab.gd` (`InventoryTab`) — Left-side Arcuz 2–inspired `PaperdollPanel` (`HeroPreview` + `Pedestal` in the center, active `ACC` top-left, `WPN` top-right, `ARM` over chest, plus `HLM`, `GLV`, `SHD`, `NCK`, `BTS`, `BLT` placeholder slots) and quick combat summary; right-side 16-slot `BagGrid` + item details & `Equip`/`Unequip` action.
- `scenes/ui/tabs/attributes_tab.tscn` / `scripts/ui/tabs/attributes_tab.gd` (`AttributesTab`) — Left-side Character Info (Level, EXP progress bar, Next LV EXP, HP/MP) + `AP` & `STR`/`AGI`/`VIT`/`INT` allocation; right-side Combat Stats breakdown + Equipped Summary.
- `scenes/ui/tabs/skill_tree_tab.tscn` / `scripts/ui/tabs/skill_tree_tab.gd` (`SkillTreeTab`) — Bottom-to-top scrollable 3-branch skill tree, skill details, Learn/Upgrade button, and 4-slot hotbar assignment grid.
- `scenes/main.tscn` / `scripts/arena/main.gd` — Instantiates `PlayerMenuUI`, registers default tabs (`inventory`, `attributes`, `skills`), and wires top-right HUD buttons (`[C] Stats`, `[K] Skills`, `[I] Bag`).

## Extensibility API (`PlayerMenuUI`)
- `register_tab(tab_id: StringName, title: String, control: Control, shortcut_action: StringName = &"", shortcut_hint: String = "")` — Adds a tab button to `TabBar`, reparents `control` into `TabContent` (`PRESET_FULL_RECT`), binds `_player` if `control.has_method("bind_player")`, and registers its `shortcut_action` for `_unhandled_input`.
- `unregister_tab(tab_id: StringName)` — Removes a tab and cleans up its button.
- `open_tab(tab_id)` / `toggle_tab(tab_id)` / `select_tab(tab_id)` / `close()` — Programmatic navigation. Pressing a tab's shortcut while closed opens that tab; pressing it while open on another tab switches tabs; pressing it while already on that tab closes the menu.
- Optional tab lifecycle hooks: `bind_player(player)`, `refresh()`, and `on_tab_selected()`.
