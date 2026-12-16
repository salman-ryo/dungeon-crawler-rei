# Feature: NPC & Dialogue System

## Purpose
Provides a reusable NPC entity (`NPCBase`), a Final Fantasy–style portrait & branching dialogue UI (`DialogueUI`), persistent story/dialogue flags (`StoryFlags`), and the first main Village NPC (**Sir Kidnot**) who gives the player their comical intro talk, first sword (`iron_sword.tres`), and starter gear while the player begins completely empty-handed.

## Key Files
- `project.godot` — `StoryFlags` autoload and `interact` input action (`G`, `Space`).
- `systems/story/story_flags.gd` — Global `StoryFlags` registry (`has_flag`, `set_flag`, `clear_all`, `flag_changed`).
- `scripts/dialogue/dialogue_gift.gd` — `DialogueGift` resource (`item`, `auto_equip`, `quantity`).
- `scripts/dialogue/dialogue_choice.gd` — `DialogueChoice` resource (`label`, `next_node_id`, `action_id`, `disabled`).
- `scripts/dialogue/dialogue_node.gd` — `DialogueNode` resource (`node_id`, `text`, overrides, `next_node_id`, `choices`, `gifts`, `sets_flag`).
- `scripts/dialogue/dialogue_data.gd` — `DialogueData` resource (`speaker_name`, `portrait`, `bgm_id`, `talk_sfx_id`, `start_node_id`, `nodes`).
- `config/audio/audio_defaults.gd`, `config/audio/sfx_config.gd` & `assets/audio/sfx/npcs/` — `SfxCategory.NPC_VOICE` default levels, `&"npc_talk"` (`default_voice.wav`), and `&"npc_talk_female"` (`female_voice.wav`).
- `config/audio/music_config.gd` & `assets/audio/music/npcs/` — Default `&"npc_intro_default"` (`default_npc_intro.wav`) and `&"npc_talk_bgm_default"` (`default_npc_talk.wav`) BGM loops.
- `assets/shaders/cinematic_spotlight.gdshader`, `scripts/ui/spotlight_cinematic_overlay.gd`, `scripts/npc/npc_intro_data.gd` & `scenes/ui/npc_intro_overlay.tscn` — Opt-in first-time cinematic intro (`NPCIntroData`, `NPCIntroOverlay` extending `SpotlightCinematicOverlay`) with opaque overhead spotlight shader, floating dust motes, centered NPC sprite pop-in, title/subtitle, and typewriter monologue.
- `systems/audio/audio_manager.gd` — Added `get_current_music_id()` for BGM restore after NPC dialogue.
- `scenes/ui/dialogue_ui.tscn`, `scripts/ui/dialogue_ui.gd` & `scripts/arena/main.gd` — Compact `74px` Final Fantasy–style bottom dialogue panel (`DialogueUI`) with royal-blue vertical gradient, double-beveled gold-ivory border, `72x72` pop-out portrait frame extending above the top border, adjacent `SpeakerBadge` nameplate, generously padded `38px` vertically centered `TextContainer` (`BodyText` `12px`, `fit_content = true`, `scroll_active = false`, `SIZE_SHRINK_CENTER`) with automatic 2-line word-boundary pagination, talking blip SFX (silenced on skip), separate floating `ChoicesPanel` with `▶` cursor indicator (shown after the final page), `GiftToastBadge`, contextual footer (`[Esc] Close` / `▼ [G / Space]` vs. `[↑/↓] Select  [G] Confirm` during choices), `ui_cancel` (`Esc`) close support, `SkillHotbar` auto-hide while active, player input lock, and optional per-NPC BGM override/restore.
- `scenes/npc/npc_base.tscn` & `scripts/npc/npc_base.gd` — Reusable Y-sorted `NPCBase` (`StaticBody2D`) with placeholder sprite/shadow, `InteractionArea` (`collision_mask = 2`), floating `[G / Space] Talk` prompt bubble, and `intro_dialogue` / `repeat_dialogue` switching via `completed_flag`.
- `assets/sprites/npcs/placeholder_npc.png` & `placeholder_elder_portrait.png` — Placeholder sprite & 64×64 portrait.
- `data/dialogue/sir_kidnot_intro.tres` & `sir_kidnot_repeat.tres` — Sir Kidnot's comical intro (paced line-by-line across short speech beats with `"Anyway, since we did not have the budget..."` opening the budget monologue, and branching `"Wow, you're so smart"` vs `"..."` choice) and repeat dialogue.
- `scenes/player.tscn` — Cleared `starting_weapon` and `starting_inventory` so the player starts empty-handed.
- `scripts/arena/zone_portal.gd` & `scenes/zones/village/village.tscn` — Added `required_flag` / `locked_message` gating on `DungeonPortal` (`&"received_starter_gear"`) and placed `NPCs/SirKidnot` in the Town Square at `(496, 356)`.

## Required Behavior
1. Player spawns in `Village` with no weapon or inventory items (unarmed punches only).
2. Stepping into `DungeonPortal` before `&"received_starter_gear"` is set blocks transition and shows a `DialogueUI` notice.
3. Approaching `SirKidnot` displays `[G / Space] Talk`; pressing `G` or `Space` opens `DialogueUI` with his portrait, typewriter text, talking blip SFX, skip-to-full-line on `interact`/click, and selectable choices.
4. Choosing `"Wow, you're so smart"` offers `"Why do I need a weapon?"` (re-presents the options after `"Stop asking silly questions and choose!"` with the 1st option grayed out), `"Give me the sword!"`, `"Give me the axe!"`, `"Give me the greatsword!"`, or `"These fists are all I need"`. Picking the sword, axe, or greatsword auto-equips `iron_sword.tres`, `heavy_axe.tres`, or `greatsword.tres`, sets `&"received_starter_gear"`, and prompts `"Thank you O wise one!"` (grants `leather_vest.tres` and `vitality_ring.tres`) vs. `"alright..."` (no bonus gear). Picking `"These fists are all I need"` grants no weapon, sets `&"received_starter_gear"`, and gives `leather_vest.tres` + `vitality_ring.tres`. Choosing `"..."` (`silence_response`) also sets `&"received_starter_gear"` so `DungeonPortal` unlocks once the conversation finishes, even without gear.
