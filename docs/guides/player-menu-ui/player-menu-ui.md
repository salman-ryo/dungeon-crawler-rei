# Guide: Unified Tabbed Player Menu UI

## Inventory Controls (`Bag [I]`)
The Bag tab skips the static "Select an item" box and shows your **4×4 square item grid** directly beside the paperdoll:
- **Hover** over any item or equipment slot to pop open a floating **`HoverCard`** tooltip (automatically flipped/clamped inside the screen so it never clips).
- **Equip / Unequip** using any of:
  - **`[E]` key** while a slot is selected
  - **Double-click** or **Right-click** on the slot
  - **Drag-and-drop** a bag item onto its matching paperdoll slot (or drag equipped gear onto an empty bag slot)
- **Swap bag slots** by dragging one bag item onto another.
- **Target Slot Glow:** Press and hold (or drag) any equippable item and its matching slot on the paperdoll pulses with a bright golden glow immediately.

## How Scrolling Works (No Ugly Scrollbars!)
All scrollable areas in `PlayerMenuUI` hide their scrollbars (`StyleBoxEmpty` zero-width rails in `ui/player_menu_theme.gd`) while preserving full **mousewheel (and drag)** scrolling. `ui/scroll_cue.gd` displays a subtle pulsing gold indicator (`▼ scroll`, `▲ ▼`, `▲ top`) only when hidden content overflows.

## Key Files
- `ui/player_menu_theme.gd` — Shared theme, colors, and button/scrollbar styling.
- `ui/scroll_cue.gd` — Reusable overflow scroll indicator (`attach_inline` / `attach_overlay`).
- `ui/tabs/inventory_slot.gd` — Reusable drag-and-drop / glowing slot button used for both bag and paperdoll slots.
