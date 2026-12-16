# Cat God Shrine HP & MP Restore System — Implementation Spec

## Purpose
Allows the player to approach the **Cat God Statue** in the Village Shrine Island (`Buildings/CatGodStatue`), choose whether to **Pray** or **Ignore**, and—upon praying—watch a spotlight blessing cinematic that plays `mystic_meow.wav`, displays recovery text, and restores full HP and MP.

## Key Files
- `scripts/arena/cat_god_shrine.gd` (`CatGodShrine`) — Proximity interactable attached to `Buildings/CatGodStatue` in `scenes/zones/village/village.tscn`.
- `scripts/ui/spotlight_cinematic_overlay.gd`, `scripts/ui/shrine_cinematic_overlay.gd` & `scenes/ui/shrine_cinematic_overlay.tscn` (`ShrineCinematicOverlay` extending `SpotlightCinematicOverlay`) — Full-screen spotlight cinematic overlay instanced under `UI` in `scenes/main.tscn`.
- `scripts/dialogue/dialogue_choice.gd` (`action_id`) & `scripts/ui/dialogue_ui.gd` (`choice_selected` signal) — Choice action hook for **Pray** (`&"pray"`) and **Ignore** (`&"ignore"`).
- `config/audio/sfx_config.gd` — `&"cat_god_meow"` SFX entry (`res://assets/audio/sfx/npcs/cat_god/mystic_meow.wav`).
- `scripts/arena/main.gd` — Binds `player` to `ShrineCinematicOverlay` and blocks menu shortcuts while the cinematic is open.

## Node Hierarchy
### `Village/Buildings/CatGodStatue` (`StaticBody2D`, `cat_god_shrine.gd`)
- `SpriteShadow` (`Sprite2D`)
- `Sprite2D` (`Sprite2D`, `cat_god32OA-export.png`)
- `CollisionPolygon2D`
- `InteractionArea` (`Area2D`, `collision_layer = 0`, `collision_mask = 2`) → `InteractionShape` (`CircleShape2D`, `radius = 44.0`)
- `PromptPivot` (`Node2D`) → `PromptPanel` (`PanelContainer`) → `PromptLabel` (`Label`, `"[G / Space] Pray"`)

### `Main/UI/ShrineCinematicOverlay` (`Control`, `shrine_cinematic_overlay.gd`)
- `Backdrop` (`ColorRect` with `assets/shaders/cinematic_spotlight.gdshader`)
- `VBox`
  - `TitleLabel` (`"CAT GOD STATUE"`)
  - `SubtitleLabel` (`"Shrine of Mystic Restoration"`)
  - `SpriteBox` (`CenterContainer`) → `GlowAura` (`TextureRect`, additive `glow_warm.png`) + `CenterSprite` (`TextureRect`, `cat_god32OA-export.png`)
  - `MessagePanel` (`PanelContainer`) → `RecoveryText` (`RichTextLabel`) + `ContinueHint` (`"[G / Space] Continue"`)

## Required Behavior
1. **Proximity Prompt:** `[G / Space] Pray` bobs above `CatGodStatue` only when `Player` is inside `InteractionArea` and no dialogue/intro/shrine overlay is open.
2. **Pray / Ignore Choice:** Pressing `interact` opens `DialogueUI` with **Pray** (`action_id = &"pray"`) and **Ignore** (`action_id = &"ignore"`). Choosing **Ignore** closes the prompt with no effect.
3. **Spotlight Cinematic & Restore:** Choosing **Pray** locks player input, stops the active zone BGM (`AudioManager.stop_music()`), fades in an opaque dark backdrop (`min_spotlight_alpha = 1.0`) so the game world is completely hidden, expands an overhead golden spotlight around the glowing centered Cat God statue, plays `&"cat_god_meow"` via `AudioManager`, restores full HP (`player.restore_hp(player.get_max_hp())`) and MP (`player.restore_mp(player.get_max_mp())`), and reveals the recovery text until dismissed with `interact`, `ui_accept`, or left-click (restoring the previous zone BGM on close).
