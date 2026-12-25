# Fishing System & Fish Items — Implementation Spec

## Purpose
Adds a cozy, interactive timing-bar fishing minigame on shorelines/piers (starting at Oakhaven Village's `BoathousePier`) and introduces 8 tiered fish items that act as **HP/MP-restoring consumables** and **sellable items**.

## Files
- **Item Data & Registry:**
  - `items/item_data.gd` — added optional `restore_hp`, `restore_mp` (`@export_group("Consumable")`), and `is_usable_consumable()`.
  - `items/weapon_data.gd` — added `WeaponType.FISHING_ROD`.
  - `items/fish_data.gd` (`class_name FishData`) — extends `ItemData` with `size_range_cm`, `catch_difficulty`, `catch_weight`, `required_hits`, `roll_size_cm()`, `get_difficulty_label()`, and `@export_group("Habitat & Conditions")` (`min_dungeon_floor`, `max_dungeon_floor`, `allowed_zone_ids`, `min_pond_cells`, `preferred_weather`, `weather_exclusive`, `deep_floor_weight_bonus`).
  - `items/bait_data.gd` (`class_name BaitData`) — extends `ItemData` with `bite_speed_mult`, `rarity_boost`, and `zone_bonus`.
  - `items/fish_registry.gd` (`class_name FishRegistry`) — loads the default fish pool and rolls weighted catches (`roll_fish()` / `roll_fish_with_context()`) using rod/bait/cast bonuses, dungeon floor depth, pond size, zone ID, and weather modifiers.
  - `core/weather/weather_manager.gd` (`WeatherManager` autoload) — tracks `CLEAR`, `OVERCAST`, `RAIN`, `STORM`, `MIST` weather states and provides `get_fishing_modifiers(in_dungeon)` for Town bite-speed and rarity scaling.
- **Fishing Rod & Bait Resources:**
  - `data/items/weapons/wooden_fishing_rod.tres` (`WeaponType.FISHING_ROD`, `WEAPON` slot, `weight = 1.0`, `60g` buy / `24g` sell).
  - `data/items/fish/bait/earthworm_bait.tres` (Common, `0.85x` bite wait, `+0%` rarity, `+4%` zone).
  - `data/items/fish/bait/shiny_lure_bait.tres` (Uncommon, `0.72x` bite wait, `+35%` rarity, `+6%` zone).
  - `data/items/fish/bait/golden_crumb_bait.tres` (Rare, `0.62x` bite wait, `+75%` rarity, `+10%` zone).
- **Water-Anywhere Casting:**
  - `world/props/water_fish_helper.gd` (`class_name WaterFishHelper`) — probes `WaterLayer` tiles near the player and spawns a temporary `DynamicFishingRig` with animated ripples, bobber, `!` bite badge, and curved rod/line `_draw()`.
  - `entities/player/player.gd` — `has_fishing_rod_equipped()`, `try_cast_fishing_rod()` (on `attack` or unhandled `interact`), and temporary `grant_test_fishing_bundle` flag.
  - `entities/player/player_combat.gd` — renders rod icon cleanly without melee slash/elemental VFX.
- **Fish Resources (`data/items/fish/`):**
  - `river_minnow.tres` (Common, `+4 HP`, `12g`, difficulty `0.25`, weight `34`, `1` hit)
  - `golden_carp.tres` (Common, `+6 HP / +3 MP`, `18g`, difficulty `0.32`, weight `26`, `1` hit)
  - `jade_trout.tres` (Uncommon, `+10 HP / +4 MP`, `32g`, difficulty `0.45`, weight `16`, `1` hit)
  - `ruby_snapper.tres` (Uncommon, `+14 HP`, `40g`, difficulty `0.50`, weight `12`, `1` hit)
  - `storm_eel.tres` (Rare, `+6 HP / +16 MP`, `65g`, difficulty `0.64`, weight `6`, `2` hits)
  - `frost_pike.tres` (Rare, `+20 HP / +8 MP`, `75g`, difficulty `0.68`, weight `4`, `2` hits)
  - `ember_koi.tres` (Epic, `+28 HP / +18 MP`, `140g`, difficulty `0.82`, weight `1.6`, `3` hits)
  - `sunscale_leviathan.tres` (Legendary, `+50 HP / +40 MP`, `300g`, difficulty `0.92`, weight `0.4`, `3` hits)
- **Pixel Art Assets:**
  - `assets/art/items/fish/*.png` (`16x16` icons for all 8 fish + `fishing_rod.png`)
  - `assets/art/props/fishing_spot/fishing_bobber.png` (`8x8`)
  - `assets/art/props/fishing_spot/fishing_ripple_sheet.png` (`48x16`, 3-frame horizontal sheet)
  - *Note:* Generated via Python stdlib PNG script because Aseprite MCP was disconnected during implementation.
- **World Prop:**
  - `world/props/fishing_spot.tscn` / `fishing_spot.gd` (`class_name FishingSpot`)
  - Placed in `world/village/village.tscn` as `NPCs/PierFishingSpot` at `(796, 513)` (`water_offset = (56, 0)`).
- **UI & Integration:**
  - `ui/fishing_timing_bar.gd` (`class_name FishingTimingBar`) — custom `_draw()` timing bar with emerald sweet-spot zone, gold moving needle, ticks, and hit/miss flash.
  - `ui/fishing_ui.tscn` / `fishing_ui.gd` (`class_name FishingUI`) — bottom-center overlay in group `"fishing_ui"`.
  - `ui/tabs/inventory_tab.gd` / `ui/tabs/inventory_slot.gd` — consuming HP/MP consumables via Right-Click / Double-Click / `[E]`; converting the off-hand `SHD` paperdoll slot into a live `BAIT` slot whenever a Fishing Rod is equipped (drag-and-drop equip/unequip, click-to-cycle, `"EQP"` badge on active bag stack, and fixed bag slot rebuilding so double-clicks register reliably); plus tooltip lines for restore amount, bait bonuses, rod tier stats, & fish catch difficulty.
  - `core/main.tscn` / `core/main.gd` — registers `UI/FishingUI`, binds player, blocks menu shortcuts while fishing, and hides `SkillHotbar`/`QuestTrackerHUD` during active fishing.
  - `core/audio/sfx_config.gd` — adds `fish_cast`, `fish_bite`, `fish_hit_zone`, `fish_catch`, `fish_catch_rare`, `fish_escape`, and `consume_fish`.

## Node Hierarchies

### `FishingSpot` (`world/props/fishing_spot.tscn`)
```text
FishingSpot (Node2D, fishing_spot.gd, z_index = 2)
├── RippleSprite (AnimatedSprite2D, z_index = -6, position = water_offset)
├── BobberSprite (Sprite2D, z_index = 1, hidden until casting)
├── BiteBadge (Label "!", z_index = 5, bouncing during bite window)
├── InteractionArea (Area2D, mask = Layer 2 Player, Circle radius = 28)
└── PromptPivot (Node2D, y = -24)
    └── PromptPanel (PanelContainer)
        └── PromptLabel (Label "[G] Fish")
```

### `FishingUI` (`ui/fishing_ui.tscn`)
```text
FishingUI (Control, fishing_ui.gd, group = "fishing_ui")
└── MainPanel (PanelContainer, bottom-center 252×76)
    └── Margin (MarginContainer)
        └── Root (VBoxContainer)
            ├── HeaderRow (TitleIcon, TitleLabel, Spacer, StatusBadge)
            ├── StatusLabel
            ├── BiteBar (ProgressBar, shown during BITE)
            ├── TimingBar (FishingTimingBar, shown during REELING)
            ├── ResultRow (IconFrame/FishIcon + FishName/FishMeta/FishNote)
            └── HintLabel
```

## Exports & Behavior

### `FishingSpot` Exports
- `prompt_verb: String = "Fish"`
- `water_offset: Vector2 = Vector2(56.0, 0.0)`
- `fish_pool: Array[FishData] = []` (empty falls back to `FishRegistry.load_default_pool()`)
- `bite_time_min: float = 1.5`, `bite_time_max: float = 3.6`
- `ripple_texture` / `ripple_texture_path`, `bobber_texture` / `bobber_texture_path` (loads safely via `ResourceLoader.exists` with `Image.load_from_file` fallback)

### `FishingUI` State Flow
1. **`CASTING`**: Oscillating gradient throw-power bar (`FishingTimingBar.cast_mode = true`). `BaitButton` lets the player cycle equipped bait before casting. While charging, `WaterFishHelper.update_aim_preview()` draws a live dashed parabolic aim arc and landing reticle (**cyan/emerald ring** over water, **red X** over land) plus `Aim: WATER ✓ / LAND ✕ (X px)` status. Tap `Space`/`G`/`Click` to lock `cast_power` (`0.0–1.0`): strict `check_water_point()` runs with **no auto-correct** — landing on water launches a parabolic bobber arc; hitting anything else cancels immediately with no bait lost.
2. **`WAITING`**: Bobber floats on water; rod shaft is tinted by `rod.rod_color`. Wait time scales with `rod_bite_speed_mult * bait.bite_speed_mult / weather_bite_speed_mult`. Dungeon casts show floor + pond tier (`Medium Pond` `36–59`, `Large Pond` `60–99` `+0.18`, `Deep Basin` `100+` `+0.35`); Town casts show active non-clear weather. Pressing `Esc` cancels and **keeps** bait.
3. **`BITE`**: Consumes `1` equipped bait right as the fish bites (`consume_equipped_bait()`). Rolls fish via `FishRegistry.roll_fish_with_context()` using `rod_rarity_bonus + bait.rarity_boost + cast_power * 0.45 + weather_rarity_boost + pond_size_bonus` (+`0.15` per dungeon floor deeper than F1). Missing the `1.75s` bite window or canceling loses both the fish and the bait.
4. **`REELING` (Word-Timing Minigame & Grip Bar):** Lays out a rarity-scaled word across letter tiles inside `FishingTimingBar` with a sweeping gold underbar underneath. Players strike (`Space`/`G`/Left-Click) when the underbar crosses the glowing gold target letter in order (`Spell: F [I] s h`). Common words (`FISH`, `SWIM`, `HOOK`, `FIN`) are in order; Uncommon (`FISH`, `CATCH`, `REEL`, `POND`) swap 1 adjacent pair; Rare (`TROUT`, `RIVER`, `SCALE`, `CATCH`), Epic (`SPLASH`, `ANGLER`, `HOOKED`, `STRIKE`), and Legendary (`SERPENT`, `CURRENT`, `TEMPEST`, `HUNTERS`) are fully jumbled with optional direction flips on hit. Needle speed scales from `0.56 → 1.05` (+`6%` per matched letter) and rod/bait `zone_bonus` adds hit padding around each letter tile. Replaces hook counts with a smooth-draining **`GripBar` (`0–100%`)** shifting color (`emerald → amber → crimson`): misses drain `25/30/34/38/42%` by rarity, correct letters recover `+6%`, and hitting `0%` grip (or pressing `Esc`) loses both fish and bait.
5. **`RESULT`**: Shows caught fish sprite (32×32 nearest-neighbor), rarity color, rolled `cm` length, HP/MP restore, sell value, `Cast %`, and bag status — or escape message noting `"Lost 1 <Bait>."` when bait was consumed.

### Audio & Input Safety
- All SFX route through `AudioManager` using `AudioDefaults` categories.
- A `0.14s` `_input_guard` prevents the keypress that starts fishing or finishes a phase from accidentally triggering the next phase.
- Player movement is disabled while fishing and cleanly restored on close/cancel.
