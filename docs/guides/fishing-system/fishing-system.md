# Fishing System Guide

This guide explains how the **Fishing System** and **Fish Items** work in Godot, and how you can tune them, add new fish, or place fishing spots in other zones.

---

## 1. What Was Built
- **Interactive Fishing Spot** on Oakhaven Village's `BoathousePier` (`world/props/fishing_spot.tscn/.gd`).
  - Walk to the east end of the pier to see `[G] Fish` bobbing above your character.
  - While fishing, your character holds a bamboo rod with a curved line connected to a floating bobber over the animated water ripples.
- **Timing-Bar Word Minigame** (`ui/fishing_ui.tscn/.gd` + `ui/fishing_timing_bar.gd`).
  - **Wait** for a bite → **Hook (`!`)** with `Space` / `G` / Click before the yellow bar empties → **Spell to Reel!** Press `Space` / `G` / Click as the sweeping gold underbar reaches each **glowing gold target letter** in order (`Spell: F [I] s h`).
  - Difficulty scales with fish rarity: **Common** words (`FISH`, `SWIM`, `HOOK`, `FIN`) stay in order with `4` hooks; **Uncommon** swaps one pair; **Rare / Epic / Legendary** use longer **fully jumbled** 5–7 letter words (`TROUT`, `SPLASH`, `SERPENT`, etc.) with faster sweeps and direction flips!
  - Higher-tier rods & baits add extra hit forgiveness padding around each target letter box.
  - **Grip Bar:** Instead of a plain hit counter, a dynamic **`GRIP` bar (`0–100%`)** tracks your hold on the line — misses drain grip (faster on rarer fish) and shift the bar **green → amber → red**, while hitting a letter recovers `+6%` grip. If your grip hits `0%`, the fish escapes and you lose the bait!
- **8 Tiered Fish Items** (`data/items/fish/` + `items/fish_data.gd` + `items/fish_registry.gd`).
  - Fish are **stackable consumables** (eat in your Bag with **Right-Click**, **Double-Click**, or **`[E]`** to restore HP/MP!) and have **sell prices** scaled by rarity.
- **7 Registered Fishing SFX** in `core/audio/sfx_config.gd` routed through `AudioManager`.

---

## 2. Key Godot Patterns Used

### Extending `ItemData` Safely (`FishData`)
`items/fish_data.gd` extends `ItemData` rather than creating a separate inventory system. Because of that, fish automatically work with:
- Bag stacking (`max_stack = 20`)
- Weight tracking
- Rarity borders & tooltips in `InventoryTab`
- `StashChest` storage & `SaveManager` save/load!

We also added two small optional exports to `ItemData`:
```gdscript
@export_group("Consumable")
@export var restore_hp: int = 0
@export var restore_mp: int = 0
```
Any future potion or cooked meal can now be eaten in `InventoryTab` just by setting those two numbers!

### Offset Visuals (`water_offset`)
On `FishingSpot`, the `InteractionArea` sits on the **pier** where the player can walk, while `RippleSprite`, `BobberSprite`, and `BiteBadge` sit out over the **water** at `water_offset = Vector2(56, 0)`. That way you never have to mess with water collision shapes.

### Custom Pixel-Crisp Controls (`_draw()`)
Instead of fighting `ProgressBar` themes for the timing minigame, `ui/fishing_timing_bar.gd` overrides `_draw()` and calls `draw_rect()` with rounded pixel coordinates. Calling `queue_redraw()` each frame draws the recessed track, green sweet-spot zone, bright gold needle, and hit/miss flash cleanly at `639x270`.

### Input Guard Against Double-Triggers
Every time `FishingUI` changes state (`WAITING → BITE → REELING → RESULT`), it sets `_input_guard = 0.14` seconds so a single held/double-tapped `G` or `Space` never accidentally skips the bite window or dismisses your catch screen immediately.

---

## 3. How to Customize & Extend

### Add a New Fish
1. Draw a `16x16` PNG icon and save it to `assets/art/items/fish/your_fish.png`.
2. Duplicate any `.tres` file in `data/items/fish/` (e.g., `river_minnow.tres`) and rename it `your_fish.tres`.
3. In the Godot Inspector, adjust:
   - `id`, `display_name`, `description`, `icon_path`
   - `rarity` (`0` Common → `4` Legendary)
   - `restore_hp` / `restore_mp` and `sell_price`
   - `size_range_cm`, `catch_difficulty` (`0.15`–`0.98`), `catch_weight`, and `required_hits` (`1`–`4`)
4. Add its path to `DEFAULT_FISH_PATHS` in `items/fish_registry.gd` (or drag it straight into a specific `FishingSpot`'s `fish_pool` export!).

### Place a Fishing Spot in Another Zone or Dungeon Room
1. Instance `res://world/props/fishing_spot.tscn` in your scene at the spot where the player stands.
2. Adjust `water_offset` in the Inspector so the ripple sprite floats over water (e.g. `Vector2(-56, 0)` for west-facing water, `Vector2(0, 48)` for south-facing water).
3. Optionally assign a custom `fish_pool` (for example, only `frost_pike.tres` and `storm_eel.tres` in an underground cavern pool!).

### Swap in Custom Aseprite Art
Replace any PNG inside `assets/art/items/fish/` or `assets/art/props/fishing_spot/` keeping the same dimensions (`16x16` for fish/rod/baits, `8x8` for bobber, `48x16` 3-frame horizontal strip for ripples). Godot and `FishingSpot` pick them up automatically!

### Fishing Rod Tiers, Throw Bar, Bait Equipping & Escape Loss
- **4 Rod Tiers (`data/items/weapons/`):**
  - `wooden_fishing_rod.tres` (Common, `58px` cast, `+0%` rarity, `1.0x` bite, `+0%` zone)
  - `copper_fishing_rod.tres` (Uncommon, `72px` cast, `+25%` rarity, `0.9x` bite, `+3%` zone)
  - `silver_fishing_rod.tres` (Rare, `86px` cast, `+55%` rarity, `0.8x` bite, `+6%` zone)
  - `golden_fishing_rod.tres` (Epic, `104px` cast, `+95%` rarity, `0.68x` bite, `+10%` zone)
- **Held Rod & Live Aim Reticle:** Whenever a Fishing Rod is equipped, your character holds it in their hands facing the direction you walk. While charging the throw bar (`CASTING`), a dashed aim arc and pulsing landing reticle move outward showing exactly where your hook will land — **cyan/emerald (`WATER ✓`)** means a good cast, while **red `X` (`LAND ✕`)** means the cast will cancel immediately (no auto-correct and no bait lost!).
- **Equipping Bait:** When a Fishing Rod is equipped in `WPN`, the off-hand **`SHD` slot becomes a live `BAIT` slot**! You can **drag & drop** any bait onto it, **click** the `BAIT` slot to cycle baits, **right-click / double-click / press `[E]`** on a bait stack in your Bag (it gets a gold **`EQP`** badge), **or** click the `BaitButton` right inside `FishingUI` during `CASTING`.
- **Fair Bait Loss:** Bait is only consumed the moment a fish **bites**. Canceling during `CASTING`/`WAITING` or missing water keeps your bait. If the fish escapes, you miss the bite window, or you cut the line during `BITE`/`REELING`, both the fish and `1` bait are lost!
- **Temporary Starter Bundle:** Toggle `grant_test_fishing_bundle` off on `Player` (`entities/player/player.gd`) once you add a shopkeeper NPC who sells rods and baits.

---

## Dungeon Pond Size, Floor Depth & Town Weather
- **Discovery-Based Fishing (No Prompts):** There are no `[G] Fish` prompts—equip any Fishing Rod (`WPN`) and cast into **any** water body with `J` or `G`. Animated **water ripples** (`>= 30`-tile dungeon ponds and Town waters) signal where fish live; casting into empty puddles with no ripples lets you cast and wait, but no fish will bite until you reel back in (`Space`/`J`/`Click`/`Esc`, keeping your bait).
- **Pond Size Rarity Tiers:** Larger dungeon ponds grant rarity bonuses (`Medium Pond` `30–59`, `Large Pond` `60–99` `+0.18`, `Deep Basin` `100+` `+0.35`).
- **Deeper Dungeon Scaling:** Deeper floors automatically add `+0.15` rarity boost per floor below Floor 1. On any `FishData` `.tres`, you can also set `min_dungeon_floor`, `max_dungeon_floor`, `allowed_zone_ids`, `min_pond_cells`, and `deep_floor_weight_bonus` under **Habitat & Conditions**.
- **Town Weather (`WeatherManager`):** Call `WeatherManager.set_weather(...)` or `WeatherManager.cycle_weather()` (`CLEAR`, `OVERCAST`, `RAIN`, `STORM`, `MIST`). Rain/Storm speed up Town bites and boost rare catches (and `preferred_weather` / `weather_exclusive` on `FishData` can boost or gate species like `storm_eel`).
