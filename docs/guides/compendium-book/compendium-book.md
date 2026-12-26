# Learning Guide: Compendium Book (`BookUI`)

This guide explains how the **Compendium Book** works under the hood, which Godot patterns power it, and how you can customize or add new Fish, Monsters, Mutations, and Calamities.

---

## 1. What Was Built
Pressing **`[B]`** (or clicking the grimoire icon in the top-right HUD or **Book [B]** in the Player Menu) opens an illustrated dark-gilded grimoire with warm parchment pages and four ribbon tabs:
1. **Fish (`BookFishPage`):** Lists every unique fish species you've caught, showing personal-best length (`cm`), catch count, reel difficulty, edible HP/MP restore, sell price, and habitat/weather notes.
2. **Monsters (`BookMonstersPage`):** Lists defeated monster species with live animated idle sprites, base stats, elemental affinities/weaknesses, habitats, and lore.
3. **Mutations (`BookMutationsPage`):** Records anomalous **Elemental Variants**, **Elites**, and **Mini-Bosses** (`Orc Ravager` plus infused strains like *Blazing Abomination* or *Frozen Alpha*), complete with shader-tinted previews, stat multipliers, mutated abilities (`Death Nova`, `Shockwave Slam`, etc.), and observed host species.
4. **Calamities (`BookCalamitiesPage`):** Dedicated crimson-and-gold two-page spreads reserved for vanquished **Bosses** (such as `Pyreclaw` / `DragonBoss`), featuring a live animated rig showcase, lore chronicle, elemental resistances, and tactical attack patterns.

Unseen entries stay completely hidden until you catch or defeat them!

---

## 2. How the Godot & GDScript Patterns Work

### A. `AtlasTexture` Slicing (`book_tabs.png` & `book_ornaments.png`)
Instead of saving 20 separate tiny PNG files, the Book packs tabs, frames, arrows, pips, and dividers onto two spritesheets and slices regions in code using `AtlasTexture`:
- In `ui/modals/book_ui.gd`, `_slice_atlas(tex, Rect2(x, y, w, h))` wraps a rectangular region of the sheet without duplicating pixel memory.
- Every `TextureRect` / `TextureButton` sets `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` (`1` in `.tscn`) so pixel art stays razor-sharp at `1920x1080`.

### B. Runtime `ImageTexture` Fallback (`load_book_texture`)
When new PNGs are added before the Godot Editor runs an import scan, `preload("res://...png")` would fail if `.import` files don't exist yet. `BookUI.load_book_texture(path)` checks `ResourceLoader.exists(path)` first and falls back to `Image.load_from_file(...)` + `ImageTexture.create_from_image(...)`, caching the result in `_tex_cache`.

### C. `PROCESS_MODE_ALWAYS` for Live Portraits While Paused
Opening the Book pauses `get_tree().paused = true` so monsters can't ambush you while reading. Because `BookUI` and all animated portrait nodes (`AnimatedSprite2D` and `AnimationPlayer` in `BookPageHelper`) set `process_mode = Node.PROCESS_MODE_ALWAYS`, page animations, buttons, and idle monster previews keep playing smoothly!

### D. Modular Page Controllers (`register_page_controller`)
`BookUI` only manages the outer grimoire frame, ribbon tabs, pagination buttons, SFX, and empty states. Each section (`BookFishPage`, `BookMonstersPage`, `BookMutationsPage`, `BookCalamitiesPage`) is a separate child script registered via `register_page_controller(tab_id, controller)`. That makes adding future chapters (like *Relics* or *Zones*) as simple as registering one more controller.

---

## 3. How to Extend or Customize

### Adding a New Monster or Calamity
1. Add its entry in `core/records/bestiary_registry.gd` inside `_build_monsters()` (via `_add_m(...)`) or `_build_calamities()`.
2. Make sure the scene's `enemy_id` (or scene filename, e.g. `ice_golem.tscn` -> `&"ice_golem"`) matches the `id` in `BestiaryRegistry`.
3. If it's a Boss/Calamity, ensure `add_to_group("bosses")` is called in its `_ready()`.

### Adding a New Fish
- Create a new `FishData` `.tres` in `data/items/fish/` and add its path to `DEFAULT_FISH_PATHS` in `items/fish_registry.gd`. `BookFishPage` loads from `FishRegistry.load_default_pool()` automatically!

### Swapping or Editing Book Art
- Open any PNG in `assets/art/ui/book/` (`book_spread.png`, `calamity_spread_overlay.png`, `book_tabs.png`, `book_ornaments.png`) in Aseprite while keeping the same grid coordinates, or update the `Rect2(...)` regions in `book_ui.gd` and `book_page_helper.gd`.
