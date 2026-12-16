# Feature: NPC & Dialogue System

## Purpose
Provides a reusable NPC entity (`NPCBase`), a Final Fantasy–style portrait & branching dialogue UI (`DialogueUI`), persistent story/dialogue flags (`StoryFlags`), and the first main Village NPC (**Sir Kidnot**) who gives the player their comical intro talk, first sword (`iron_sword.tres`), and starter gear while the player begins completely empty-handed.

## Key Files
- `project.godot` — `StoryFlags` autoload and `interact` input action (`G`, `Space`).
- `systems/story/story_flags.gd` — Global `StoryFlags` registry (`has_flag`, `set_flag`, `clear_all`, `flag_changed`).
- `scripts/dialogue/dialogue_gift.gd` — `DialogueGift` resource (`item`, `auto_equip`, `quantity`).
- `scripts/dialogue/dialogue_choice.gd` — `DialogueChoice` resource (`label`, `next_node_id`).
- `scripts/dialogue/dialogue_node.gd` — `DialogueNode` resource (`node_id`, `text`, overrides, `next_node_id`, `choices`, `gifts`, `sets_flag`).
- `scripts/dialogue/dialogue_data.gd` — `DialogueData` resource (`speaker_name`, `portrait`, `bgm_id`, `talk_sfx_id`, `start_node_id`, `nodes`).
- `config/audio/audio_defaults.gd`, `config/audio/sfx_config.gd` & `assets/audio/sfx/npcs/` — `SfxCategory.NPC_VOICE` default levels, `&"npc_talk"` (`default_voice.wav`), and `&"npc_talk_female"` (`female_voice.wav`).
- `config/audio/music_config.gd` & `assets/audio/music/npcs/` — Default `&"npc_intro_default"` (`default_npc_intro.wav`) and `&"npc_talk_bgm_default"` (`default_npc_talk.wav`) BGM loops.
- `assets/shaders/npc_intro_spotlight.gdshader`, `scripts/npc/npc_intro_data.gd` & `scenes/ui/npc_intro_overlay.tscn` — Opt-in first-time cinematic intro (`NPCIntroData`, `NPCIntroOverlay`) with animated overhead spotlight shader, floating dust motes, centered NPC sprite pop-in, title/subtitle, and typewriter monologue.
- `systems/audio/audio_manager.gd` — Added `get_current_music_id()` for BGM restore after NPC dialogue.
- `scenes/ui/dialogue_ui.tscn` & `scripts/ui/dialogue_ui.gd` — Final Fantasy–style bottom dialogue panel (`DialogueUI`) with portrait frame, typewriter reveal, talking blip SFX (immediately silenced on skip), keyboard/mouse branching choices, item gift toast, player input lock, and optional per-NPC BGM override/restore.
- `scenes/npc/npc_base.tscn` & `scripts/npc/npc_base.gd` — Reusable Y-sorted `NPCBase` (`StaticBody2D`) with placeholder sprite/shadow, `InteractionArea` (`collision_mask = 2`), floating `[G / Space] Talk` prompt bubble, and `intro_dialogue` / `repeat_dialogue` switching via `completed_flag`.
- `assets/sprites/npcs/placeholder_npc.png` & `placeholder_elder_portrait.png` — Placeholder sprite & 64×64 portrait.
- `data/dialogue/sir_kidnot_intro.tres` & `sir_kidnot_repeat.tres` — Sir Kidnot's comical intro (branching `"Wow, you're so smart"` vs `"..."` choice) and repeat dialogue.
- `scenes/player.tscn` — Cleared `starting_weapon` and `starting_inventory` so the player starts empty-handed.
- `scripts/arena/zone_portal.gd` & `scenes/zones/village/village.tscn` — Added `required_flag` / `locked_message` gating on `DungeonPortal` (`&"received_starter_gear"`) and placed `NPCs/SirKidnot` in the Town Square at `(496, 356)`.

## Required Behavior
1. Player spawns in `Village` with no weapon or inventory items (unarmed punches only).
2. Stepping into `DungeonPortal` before `&"received_starter_gear"` is set blocks transition and shows a `DialogueUI` notice.
3. Approaching `SirKidnot` displays `[G / Space] Talk`; pressing `G` or `Space` opens `DialogueUI` with his portrait, typewriter text, talking blip SFX, skip-to-full-line on `interact`/click, and selectable choices.
4. Choosing `"Wow, you're so smart"` lets the player pick between `iron_sword.tres` or `heavy_axe.tres` (auto-equipped, setting `&"received_starter_gear"` and unlocking `DungeonPortal`), then prompts `"Thank you O wise one!"` (grants `leather_vest.tres` and `vitality_ring.tres`) vs. `"alright..."` (tells the player to go already without bonus gear); choosing `"..."` ends without granting gear.
