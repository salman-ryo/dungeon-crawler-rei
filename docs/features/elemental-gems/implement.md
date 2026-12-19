# Elemental Gems System — Implementation Spec

## Purpose
Allows players to collect elemental gems (`FIRE`, `ICE`, `LIGHTNING`, `POISON`), combine **3 lower-tier gems → 1 higher-tier gem** (`SMALL` → `MEDIUM` → `LARGE`), and consume a gem to **imbue a weapon** with bonus elemental damage, an on-hit status proc, and scaling blade VFX (**Large** produces intense multi-layered elemental effects).

## Key Files
- **Data & Registry:**
  - `items/gem_data.gd` — `GemData` resource extending `ItemData` (`element`, `gem_tier`, `next_tier_gem`, `combine_count`, `combine_gold_cost`, `imbue_gold_cost`, `bonus_elemental_damage`, `status_proc`, `vfx_intensity`).
  - `items/gem_registry.gd` — Central lookup for gem paths, tier labels, and extensible element VFX palettes (`get_element_vfx_config()`).
  - `data/items/gems/<element>/<element>_gem_{small,medium,large}.tres` — 12 gem resources (`fire`, `ice`, `lightning`, `poison`).
- **Weapon & Persistence:**
  - `items/weapon_data.gd` — Added `imbued_gem_tier`, `imbued_element`, `has_active_element()`, `get_display_element()`, `get_vfx_tier()`, `get_formatted_name()`, `duplicate_for_imbue()`, `apply_imbue_from_gem()`, `export_imbue_data()`, `apply_imbue_data()`.
  - `entities/player/player_equipment.gd` & `entities/player/player_inventory.gd` — Serialize/restore optional `"imbue"` dictionary on weapons without mutating shared `.tres` files.
- **VFX & Combat:**
  - `combat/vfx/weapon_element_vfx.gd` — Procedural + `CPUParticles2D` additive VFX attached to `_weapon_sprite` in `entities/player/player_combat.gd`.
- **Town Prop & UI:**
  - `world/props/elemental_altar_pole.tscn/.gd` — Placed in `world/village/village.tscn` at `(368, 348)`.
  - `ui/gem_altar_ring.gd` — Animated Arcuz 2–style circular rune ring & radial burst flash.
  - `ui/gem_altar_slot.gd` — Reusable drag-and-drop / double-click / right-click / hover slot widget for both Altar slots and Equipped/Bag slots.
  - `ui/gem_altar_ui.tscn/.gd` — Side-by-side Altar + Equipped Weapons (`MAIN`/`OFF`) + 4×4 Inventory grid mounted under `UI/GemAltarUI` in `core/main.tscn` (`gem_altar_ui` group), with hover tooltip card and overwrite warning modal.
- **Audio (`core/audio/sfx_config.gd`):**
  - `altar_open`, `gem_combine`, `weapon_imbue`, `altar_error` (all `AudioDefaults.SfxCategory.UI`).
- **Art:**
  - `assets/art/items/gems/<element>/<element>_gem_{small,medium,large}.png` (`16x16`)
  - `assets/art/village/props/elemental_altar_pole.png` (`24x42`)
- **Testing & Loot:**
  - `entities/player/player.gd` — Temporary `@export var grant_test_gem_bundle: bool = true` (grants 3 Small of each element + 1000g).
  - `data/loot/tier_normal.tres` (Small gems) & `data/loot/tier_boss.tres` (Medium gems).

## Balancing Defaults
| Tier | Combine Cost (3 → 1) | Imbue Cost | Bonus Elem. DMG | Status Proc | VFX Tier |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Small (I) | 50g (→ Medium) | 75g | +4 | 15% | Subtle glow & sparse sparks |
| Medium (II) | 200g (→ Large) | 200g | +10 | 28% | Pulsing aura & element shapes |
| Large (III) | — | 500g | +22 | 45% | Layered bloom, arcs/flames/shards/orbs, orbiting sparks & flare ring |

## Required Behavior
- **Overwrite Warning:** Imbuing a weapon where `has_active_element()` is `true` shows a confirmation overlay before replacing the previous element/tier.
- **Weapon Selection:** Lists Equipped main-hand (`[EQ]`), Equipped off-hand (`[OFF]` when dual-wielding), and Inventory weapons (`[BAG]`).
- **Gold Check:** Both combining and imbuing deduct gold from `PlayerProgression` and play `altar_error` if funds/gems/bag space are insufficient.
