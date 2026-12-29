# Centralized UI Controls & Keyboard Navigation

## Purpose
Centralize all UI navigation, confirmation, cancellation, tab-switching, and context-action inputs in `SettingsManager` and `UINav` so every menu, modal, tab, and overlay can be operated cleanly without a mouse and stays synchronized with player key rebinds.

## Key Files
- `core/settings/settings_manager.gd` — registers `ui_tab_prev`, `ui_tab_next`, `ui_secondary`, `ui_drop`; syncs `ui_up/down/left/right` with `move_*` + Arrows and `ui_accept` with `interact` + `Enter`; provides `get_action_key_label()`.
- `ui/common/ui_nav.gd` — shared static helper (`UINav`) for input queries (`is_confirm`, `is_cancel`, `is_secondary`, `is_drop`, `is_tab_prev`, `is_tab_next`, `is_nav_*`), focus wiring (`wire_vertical_list`, `wire_horizontal_list`, `wire_grid`), `focus_first`, and `ScrollContainer` auto-scrolling (`connect_scroll_on_focus`, `ensure_visible_in_scroll`).
- **Revamped Modals & Menus:**
  - `ui/modals/zone_select_ui.gd`
  - `ui/modals/quantity_picker_ui.gd`
  - `ui/menus/save_load_ui.gd`
  - `ui/menus/settings_menu_ui.gd`, `ui/menus/settings_panel_rows.gd`, `ui/menus/controls_rebind_tab.gd`
  - `ui/modals/dialogue_ui.gd`, `ui/modals/book_ui.gd`, `ui/modals/fishing_ui.gd`
  - `ui/overlays/spotlight_cinematic_overlay.gd`, `npc_intro_overlay.gd`, `shrine_cinematic_overlay.gd`
  - `ui/menus/player_menu_ui.gd`, `ui/tabs/attributes_tab.gd`, `ui/tabs/quests_tab.gd`, `ui/tabs/skill_tree_tab.gd`, `ui/tabs/skill_slot.gd`, `ui/tabs/inventory_tab.gd`, `ui/tabs/inventory_slot.gd`
  - `ui/modals/stash_ui.gd`, `ui/modals/stash_slot.gd`
  - `ui/modals/gem_altar_ui.gd`, `ui/modals/gem_altar_slot.gd`

## Default Control Mapping
| Action | Default Keys | Usage |
| :--- | :--- | :--- |
| Navigate (`ui_up/down/left/right`) | `WASD` (follows `move_*` rebinds) + Arrow keys | Move focus across lists, grids, sliders, and skill tree nodes |
| Confirm (`ui_accept` / `interact`) | `G` (follows `interact` rebind) + `Enter` | Select option, press focused button, quick-transfer in Stash, assign in Gem Altar |
| Cancel / Back (`ui_cancel`) | `Esc` | Close active modal/menu or return to previous view |
| Tab Prev / Next (`ui_tab_prev` / `ui_tab_next`) | `[` / `]` and `PageUp` / `PageDown` | Switch tabs in Player Menu, Settings, Book, Gem Altar, and Stash pages |
| Secondary (`ui_secondary`) | `E` | Quick Equip/Unequip/Use in Inventory, Learn skill in Skill Tree, Quick-transfer in Stash |
| Drop (`ui_drop`) | `Delete` / `Backspace` | Drop selected item from Bag |
