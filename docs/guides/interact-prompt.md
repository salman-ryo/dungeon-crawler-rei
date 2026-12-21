# Guide: Unified Interact Prompt Component

## What Was Built
Instead of every NPC, shrine, chest, altar, fishing spot, and portal having its own `PromptPivot/PromptPanel/PromptLabel` nodes and duplicated range/input/overlay code, they now all use one shared component:
- **[components/interact_prompt_component.gd](file:///c:/Users/salma/Development/Jiyu/Games/Godot/dungeon-hack-slash/components/interact_prompt_component.gd)** (`InteractPromptComponent`)
- **[ui/interact_prompt_helper.gd](file:///c:/Users/salma/Development/Jiyu/Games/Godot/dungeon-hack-slash/ui/interact_prompt_helper.gd)** (`InteractPromptHelper` — renders the crisp HD prompt pill in `main`'s overlay)

We also fixed the NPC prompt height in **[entities/npc/npc_base.gd](file:///c:/Users/salma/Development/Jiyu/Games/Godot/dungeon-hack-slash/entities/npc/npc_base.gd)** so it sits cleanly **above** the NPC's head (`top_y - 16.0 + head_ui_offset_y`) instead of overlapping their face.

---

## How It Works (Godot Pattern)
1. **Composition over duplication:** `InteractPromptComponent` is a `Node2D` child you drop into any interactable scene.
2. **Automatic `Area2D` binding:** By default it looks for a sibling `InteractionArea` (`../InteractionArea`), or uses its parent directly if the parent is an `Area2D` (like `ZonePortal`).
3. **Centralized overlay check:** One list of UI overlays (`DialogueUI`, `StashUI`, `SettingsMenuUI`, `FishingUI`, etc.) suppresses prompts and `interact` presses whenever a menu is open.
4. **Signal-driven interaction:** When the player presses `interact` in range, the component marks the input handled and emits `interacted()`. The parent script just connects to `interacted` and runs its own action (open stash, start dialogue, cast rod, etc.).

---

## How to Add an Interact Prompt to a New Building or Prop
1. Make sure your building/prop has an `Area2D` named `InteractionArea` (with a `CollisionShape2D` covering the interact range).
2. Add a `Node2D` child named `InteractPromptComponent`, attach `res://components/interact_prompt_component.gd`, and position it where you want the prompt pill to appear (e.g. `position = Vector2(0, -48)`).
3. In the Inspector:
   - Set **Prompt Verb** (e.g. `"Enter"`, `"Shop"`, `"Read"`).
   - Pick a **Color Variant** (`GOLD`, `SHRINE`, `STASH`, `ALTAR`, `FISHING`, `PORTAL`, or `CUSTOM`).
4. In your building/prop script, connect to the signal:
   ```gdscript
   const InteractPromptComponentScript = preload("res://components/interact_prompt_component.gd")
   @onready var interact_prompt: InteractPromptComponentScript = $InteractPromptComponent

   func _ready() -> void:
       interact_prompt.interacted.connect(_on_interacted)

   func _on_interacted() -> void:
       print("Player interacted!")
   ```
5. If your object is temporarily busy (like a chest that's already open), set `interact_prompt.enabled = false` and set it back to `true` when done.
