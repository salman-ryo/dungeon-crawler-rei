# Feature Spec — Item Drop, Manual Ground Pickup & Quantity Picker

## Purpose
Allow players to drop unwanted items from their Bag onto the ground (without confirmation for non-quest items), require explicit `[Interact]` pickup for ground `ItemDrop`s, and provide a reusable `QuantityPickerUI` modal for splitting/choosing stack quantities when dropping or transferring to/from Stash.

## Key Files
- `items/item_drop.tscn` & `items/item_drop.gd` (`ItemDrop`) — Replaced auto-magnet/walk-over collection with `InteractPromptComponent` (`[G] <Item Name>` / `[G] <Item Name> x<qty>`), safe-probed spawn hop (`collision_mask = 1`), and Bag Full / Too Heavy feedback.
- `ui/modals/quantity_picker_ui.gd` (`QuantityPickerUI`) — Reusable modal with `HSlider`, direct numeric `LineEdit`, `1` / `Half` / `Max` presets, `Enter` confirm, `Esc` cancel, input clamping (`1..max_qty`), and instant `1`-unit bypass when `max_qty <= 1`.
- `ui/tabs/inventory_tab.gd` & `ui/tabs/inventory_slot.gd` — Added bottom `Use` & `Drop (or Drag Out)` buttons, `Delete`/`Backspace` drop shortcut, drag-outside-panel drop detection, `Drop` button drop-target forwarding, and `ItemDrop` spawning at the player's position.
- `core/save/stash_manager.gd` & `ui/modals/stash_ui.gd` — Added `amount: int = -1` parameter to `transfer_from_bag()` / `transfer_to_bag()` and integrated `QuantityPickerUI` on `Shift+Click` or dragging stacks (`qty > 1`) between Bag and Stash.

## Behavior Notes
- **Protected Items (`Quest` / `Key`):** Cannot be dropped (`is_protected_item()` disables the Drop button and blocks drag-out/hotkey drops).
- **No Confirmation:** Non-protected items drop immediately (opening `QuantityPickerUI` first if `quantity > 1`).
- **Room/Zone-Scoped Parenting:** `InventoryTab._resolve_drop_world_parent()` parents dropped `ItemDrop` nodes into the active room (`CurrentRoom` child's `Props`/root) or active zone (`CurrentZone` child's `Props`/root) instead of persistent `WorldYSort`, ensuring dropped items stay in their room/floor and are freed when changing rooms, floors, or zones.
- **Bag Consumption:** Consumables in the Bag can be used via right-click, double-click, `[E]` when selected, or the new `Use` button.
