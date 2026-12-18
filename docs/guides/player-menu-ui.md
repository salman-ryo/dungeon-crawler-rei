# Guide: Unified Tabbed Player Menu UI

## How Scrolling Works (No Ugly Scrollbars!)
Like modern RPGs, all scrollable areas in `PlayerMenuUI` **hide their scrollbars completely** while keeping full **mousewheel (and drag)** scrolling:
- `ui/player_menu_theme.gd` sets `VScrollBar` and `HScrollBar` tracks, grabbers, and arrow icons to empty/transparent so no grey bar ever eats space or overlaps text.
- `ui/scroll_cue.gd` attaches a subtle pulsing gold indicator (`▼ scroll`, `▲ ▼`, or `▲ top`) that **only appears when there is actually more content to scroll** and disappears automatically when everything fits.

## Layout Architecture (`576×246` Shell → `560×205` Inner Content)
- **Bag (`[I]` / `Tab`):** Left column has the compact `PaperdollPanel` + unclipped `SummaryPanel` (stats + weight bar). Right column uses an **8×2 square-slot RPG grid** so the `DetailsPanel` inspector gets generous room (`~109px` tall) for item stats and scrollable descriptions.
- **Attributes (`[C]`):** Framed Character Info + Attribute allocation on the left; clean key/value Combat Stats (scrollable when elemental stats grow, with inline `ScrollCue`) + clipped Equipped Summary on the right.
- **Skills (`[K]`):** 2D-scrollable tree (drag or wheel) + clipped inspector with scrollable description (inline `ScrollCue` in `AssignRow`) and clipped hotbar buttons.
- **Quests (`[Q]`):** Full-width scrollable quest cards with an overlay `ScrollCue` at the bottom-right.

## How to Customize
- **Colors & buttons:** Edit the constants in `ui/player_menu_theme.gd`.
- **Adding a new scrollable section:** Use `ScrollContainer` with `vertical_scroll_mode = 3` (`SHOW_NEVER`), then attach a cue via `ScrollCue.attach_inline(header_hbox, scroll_node)` or `ScrollCue.attach_overlay(parent_control, scroll_node)`.
