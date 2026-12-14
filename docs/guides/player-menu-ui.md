# Guide: Unified Tabbed Player Menu UI

## What Was Built
Instead of separate overlapping popups for Bag and Skill Tree, the player now has a single tabbed menu (`PlayerMenuUI`) with three tabs:
1. **Bag (`[I]` / `Tab`)** — Arcuz 2–style paperdoll equipment around the hero preview on the left (`ACC`, `WPN`, `ARM` active + `HLM`, `GLV`, `SHD`, `NCK`, `BTS`, `BLT` placeholders) with a quick stat summary, and the 16-slot bag + item inspector on the right.
2. **Attributes (`[C]`)** — Character info (Level, EXP bar, HP/MP), `STR`/`AGI`/`VIT`/`INT` point allocation, full combat stats (`ATK`, `DEF`, `SPD`, `ASPD`, `CRIT`), and equipped gear summary.
3. **Skills (`[K]`)** — The 3-branch skill tree and 4-slot hotbar assignment.

Pressing any tab's shortcut key (or clicking its top-right HUD button) opens the menu directly on that tab. Pressing the same shortcut while that tab is active—or pressing `Esc`—closes the menu.

## How It Works in Godot
- **`PlayerMenuUI` (`scripts/ui/player_menu_ui.gd`)** is a lightweight container (`PanelContainer` + `TabBar` + `TabContent`). It does not hardcode its tabs in the scene; instead, tabs are registered via `register_tab(...)`.
- When a tab `Control` is registered, `PlayerMenuUI` creates a styled `Button` in `TabBar`, adds the `Control` inside `TabContent` with full-rect anchors, and forwards `bind_player(player)` to it.
- `PlayerMenuUI._unhandled_input()` loops through registered tabs and checks each tab's `shortcut_action`, so new tabs get shortcut support automatically.

## How to Add a New Tab in the Future
Suppose you build a `QuestsTab` (`scenes/ui/tabs/quests_tab.tscn`) with optional `bind_player(player)`, `refresh()`, and `on_tab_selected()` methods:
1. *(Optional)* Add an input action in **Project → Project Settings → Input Map** (e.g., `toggle_quests` bound to `J`).
2. Register it on `player_menu` (for example in `scripts/arena/main.gd` or from your quest system):
```gdscript
var quests_tab := preload("res://scenes/ui/tabs/quests_tab.tscn").instantiate() as Control
player_menu.register_tab(&"quests", "Quests", quests_tab, &"toggle_quests", "J")
```
That's it—the tab button, switching, `bind_player`, `refresh()`, and `[J]` shortcut will all work automatically.
