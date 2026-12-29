# Guide: Centralized UI Controls & Keyboard Navigation

## What Was Built
Previously, each menu and popup handled keyboard keys independently (e.g., `ZoneSelectUI` only listened for `ui_cancel`, while `InventoryTab` hardcoded `KEY_E` and `KEY_DELETE`, and many buttons had `focus_mode = FOCUS_NONE`).

Now:
1. **`SettingsManager`** (`core/settings/settings_manager.gd`) automatically merges your live `move_*` keys into `ui_up/down/left/right` and your `interact` key (`G`) into `ui_accept`, while registering `ui_tab_prev` (`[` / `PageUp`), `ui_tab_next` (`]` / `PageDown`), `ui_secondary` (`E`), and `ui_drop` (`Delete`/`Backspace`).
2. **`UINav`** (`ui/common/ui_nav.gd`) provides reusable focus-wiring (`wire_vertical_list`, `wire_horizontal_list`, `wire_grid`), auto-scrolling (`connect_scroll_on_focus`), and input checks (`UINav.is_confirm`, `UINav.is_cancel`, etc.).

## How Godot Focus Works Here
- Any `Control` with `focus_mode = Control.FOCUS_ALL` can receive keyboard focus via `grab_focus()`.
- Setting `focus_neighbor_top/bottom/left/right` explicitly prevents Godot's spatial heuristic from skipping rows or getting stuck across containers.
- Connecting `focus_entered` to `UINav.ensure_visible_in_scroll()` keeps `ScrollContainer`s scrolled to the active item.

## How to Extend for New UIs
1. Preload `const UINav = preload("res://ui/common/ui_nav.gd")` in your new UI script.
2. Keep `focus_mode = Control.FOCUS_ALL` on interactive buttons/slots and style the `"focus"` state (or use `MenuThemeScript.apply_selectable_button_styles()`).
3. Wire neighbors in `_ready()` or after rebuilding dynamic lists using `UINav.wire_vertical_list()` / `UINav.wire_grid()`.
4. Call `UINav.focus_first(...)` when opening the menu so keyboard users immediately have a highlighted selection.
