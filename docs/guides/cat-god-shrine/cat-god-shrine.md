# Cat God Statue Shrine Guide

## What Was Built
The **Cat God Statue** on the Village Shrine Island (`scenes/zones/village/village.tscn`) now acts as a healing shrine:
1. Walk close to the statue and a floating **`[G / Space] Pray`** prompt appears.
2. Press `G` or `Space` to open a choice box with **Pray** and **Ignore**.
3. Choosing **Ignore** closes the box cleanly.
4. Choosing **Pray** dims the screen, illuminates the glowing Cat God statue in a centered spotlight, plays `res://assets/audio/sfx/npcs/cat_god/mystic_meow.wav`, restores your HP and MP to 100%, and shows a recovery message.

## How It Works (Godot Patterns)
- **Proximity Detection (`Area2D`):** `CatGodStatue/InteractionArea` sets `collision_layer = 0` and `collision_mask = 2` (the `Player` layer) so enemies or props never trigger it.
- **Action-Tagged Dialogue Choices (`DialogueChoice.action_id`):** `DialogueChoice` has an `action_id: StringName` field, and `DialogueUI` emits `choice_selected(action_id)`. That lets any interactable reuse the bottom RPG dialogue box for custom choices without creating one-off UIs.
- **Shader Spotlight & Safe Tween Lambdas (`ShrineCinematicOverlay`):** `ShrineCinematicOverlay` reuses `assets/shaders/npc_intro_spotlight.gdshader` on a full-screen `ColorRect` and animates `spotlight_radius` and `spotlight_intensity` using `tween_method` with `get_instance_id()` / `instance_from_id()` so freed nodes can never crash callbacks.
- **Centralized Audio (`AudioManager`):** `&"cat_god_meow"` is registered in `config/audio/sfx_config.gd` and played via `AudioManager.play_sfx(&"cat_god_meow")`.

## How to Customize
- **Tune text or statue art:** Select `Buildings/CatGodStatue` in `scenes/zones/village/village.tscn` and edit `prompt_text`, `shrine_title`, `shrine_subtitle`, `recovery_text`, or `shrine_dialogue` in the Inspector.
- **Adjust interaction range:** Resize `CatGodStatue/InteractionArea/InteractionShape` (`CircleShape2D`, default `44.0` px).
- **Adjust sound volume or pitch:** Edit `&"cat_god_meow"` in `config/audio/sfx_config.gd`.
