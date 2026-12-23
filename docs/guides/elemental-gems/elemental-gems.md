# Guide: Elemental Gems System

## What Was Built
You can now find, combine, and socket **Elemental Gems** (`Fire`, `Ice`, `Lightning`, `Poison`) at the **Elemental Altar Pole** in Oakhaven Village (right next to the Town Stash Chest at `(368, 348)`).

- **Combine Gems (3 → 1):** Put 3 Small gems into the circular rune altar to forge 1 Medium gem (`50g`), or 3 Medium gems to forge 1 Large gem (`200g`).
- **Imbue Weapons:** Pick your Equipped main-hand, Off-hand (if dual-wielding), or any Inventory weapon + 1 gem to imbue it with:
  - Bonus elemental damage (`+4` / `+10` / `+22`)
  - On-hit status proc (`Burn`, `Chill`, `Shock`, `Poison`)
  - Escalating blade VFX (Small = subtle glow, Medium = pulsing aura & shapes, Large = blazing bloom, dynamic arcs/flames/shards/orbs, orbiting sparks, and a pulse ring)
- **Overwrite Warning:** If a weapon already has an element, the altar asks for confirmation before replacing it.

## How It Works Under the Hood
1. **Data-Driven Resources (`GemData`):** Each gem is a `.tres` file inheriting from `ItemData` (`items/gem_data.gd`). Its `next_tier_gem` points directly to the next tier resource, so crafting chains automatically without hardcoding IDs.
2. **Safe Per-Instance Imbuing:** When you imbue a sword, `WeaponData.duplicate_for_imbue(gem)` makes a copy of the weapon resource so the base `.tres` file on disk is never modified. Save/load stores an `"imbue"` dictionary alongside the item path in `PlayerEquipment` and `PlayerInventory`.
3. **Live Weapon VFX (`WeaponElementVfx`):** `combat/vfx/weapon_element_vfx.gd` is added as a child of the player's `WeaponSprite` inside `PlayerCombat.setup()`. Because it is a child of the sprite, it automatically swings, rotates, and flips with your weapon in combat and when sheathed on your back.
4. **Circular Altar (`GemAltarRing`):** `ui/gem_altar_ring.gd` uses Godot's `_draw()` method to render rotating rune ticks, conduit lines, and a radial flash burst on craft/imbue success.

## How to Customize & Extend
- **Disable the test starter gems later:** Open `entities/player/player.tscn` (or `player.gd`) and uncheck `grant_test_gem_bundle` (`false`).
- **Tune gold costs or damage:** Open any `.tres` file under `data/items/gems/<element>/` in the Godot Inspector and edit `combine_gold_cost`, `imbue_gold_cost`, `bonus_elemental_damage`, or `status_proc`.
- **Add a new element (e.g. `Arcane`):**
  1. Create `data/items/gems/arcane/arcane_gem_{small,medium,large}.tres` (and matching `16x16` PNGs in `assets/art/items/gems/arcane/`).
  2. Add `{"element": ElementType.Element.ARCANE, "key": "arcane"}` to `GEM_ELEMENTS` in `items/gem_registry.gd` and add its paths to `DEFAULT_GEM_PATHS`.
  3. Customize its VFX colors in `GemRegistry.get_element_vfx_config()` (an `ARCANE` palette is already stubbed there!).
- **Replace the placeholder art in Aseprite:** Simply overwrite the PNGs in:
  - `assets/art/items/gems/<element>/<element>_gem_{small,medium,large}.png` (`16x16`)
  - `assets/art/village/props/elemental_altar_pole.png` (`24x42`)
  Godot will re-import them automatically with `Nearest` filtering.
