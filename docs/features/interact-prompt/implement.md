# Feature Spec — Unified Interact Prompt Component

## Purpose
Provide a single reusable `InteractPromptComponent` (`components/interact_prompt_component.gd`) so all interactive world entities (NPCs, shrines, stashes, elemental altars, fishing spots, portals, and future buildings) share one implementation for player range detection, UI overlay suppression, HD prompt rendering with color variants, bobbing animation, and `interact` input handling.

## Key Files
- `components/interact_prompt_component.gd` (`InteractPromptComponent`)
- `ui/interact_prompt_helper.gd` (`InteractPromptHelper`)
- Migrated interactables:
  - `entities/npc/npc_base.tscn` / `entities/npc/npc_base.gd`
  - `world/village/village.tscn` (`Buildings/CatGodStatue`) / `world/village/cat_god_shrine.gd`
  - `world/props/stash_chest.tscn` / `world/props/stash_chest.gd`
  - `world/props/elemental_altar_pole.tscn` / `world/props/elemental_altar_pole.gd`
  - `world/props/fishing_spot.tscn` / `world/props/fishing_spot.gd`
  - `world/props/zone_portal.gd`

## Node Hierarchy & Binding
Attach `InteractPromptComponent` (`Node2D`) as a child of any interactable entity, positioned at the desired anchor point (e.g., above an NPC's head or above a building/prop):
- By default, `interaction_area_path = NodePath("../InteractionArea")` binds to a sibling `InteractionArea` (`Area2D`).
- If `interaction_area_path` is empty or missing and the parent itself is an `Area2D` (as in `ZonePortal`), it binds to the parent `Area2D` automatically.

## Exports & Color Variants
- `prompt_verb: String = "Interact"` — formatted as `[Key] Verb` via `InteractPromptHelper.get_prompt_text()`.
- `prompt_text_override: String = ""` — optional full-text override (e.g., `"Equip Rod to Fish"`).
- `color_variant: ColorVariant` — preset palettes:
  - `GOLD` (0): Navy/Gold (NPCs, general)
  - `SHRINE` (1): Indigo/Gold (`CatGodShrine`)
  - `STASH` (2): Bronze/Amber (`StashChest`)
  - `ALTAR` (3): Deep Teal/Cyan (`ElementalAltarPole`)
  - `FISHING` (4): Sea-Slate/Aqua (`FishingSpot`)
  - `PORTAL` (5): Violet/Lavender (`ZonePortal`)
  - `CUSTOM` (6): Uses `custom_bg_color`, `custom_border_color`, `custom_text_color`
- `world_offset: Vector2 = Vector2.ZERO` — additional offset from the component's `global_position`.
- `bob_amplitude: float = 1.5`, `bob_speed: float = 4.5` — vertical bobbing animation.
- `require_living_player: bool = true` — ignores dead player bodies.
- `enabled: bool = true` — owner can disable when busy (chest open, fishing active, portal disabled).

## Signals & Required Behavior
- `interacted()` — emitted when `enabled` is true, player is in range, no UI overlay is open, and `interact` is pressed (automatically marks input handled).
- `player_range_changed(in_range: bool)`
- `prompt_visibility_changed(is_visible: bool)` — used by `NPCBase` to suppress `QuestMarker` while the prompt is shown.
- **NPC Head Placement:** `NPCBase._apply_sprite_visuals()` places `InteractPromptComponent` at `top_y - 16.0 + head_ui_offset_y` (fallback `-48.0 + head_ui_offset_y`) so the pill renders cleanly above the NPC's head rather than over their face.
