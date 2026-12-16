# NPC & Dialogue System Guide

This guide explains how the **NPC & Final Fantasy–style Dialogue System** works and how to add new NPCs, swap placeholder art, and author branching conversations.

## What Was Built
1. **Empty Start & Story Flags (`StoryFlags`):**
   - `Player` now starts with no equipped weapon and an empty bag (`scenes/player.tscn`).
   - `StoryFlags` (`systems/story/story_flags.gd`, autoloaded in `project.godot`) tracks boolean flags such as `&"received_starter_gear"` across zones and rooms.
2. **Dialogue Resources (`scripts/dialogue/`):**
   - `DialogueData` holds a conversation's `speaker_name`, `portrait`, optional `bgm_id`, `talk_sfx_id` (default `&"npc_talk"`), and an array of `DialogueNode`s.
   - Each `DialogueNode` has `node_id`, `text`, optional `choices` (`DialogueChoice` buttons), `next_node_id`, `gifts` (`DialogueGift` items with `auto_equip`), and `sets_flag`.
3. **Final Fantasy–Style `DialogueUI` (`scenes/ui/dialogue_ui.tscn`):**
   - Compact `62px` royal-blue gradient window with a double-beveled gold-ivory rim, a `68x68` pop-out `PortraitFrame` extending above the top-left border, an adjacent `SpeakerBadge` nameplate, `12px` typewriter text automatically paginated into 2-line pages (no scrollbar) with `&"npc_talk"` speech blips, and a separate floating `ChoicesPanel` above the right side of the dialogue box with a `▶` cursor indicator (`SkillHotbar` automatically hides while dialogue is open).
   - Pressing `G`, `Space`, or clicking while text is typing **skips to the full sentence** and stops the talking sound immediately; pressing again advances or selects the highlighted choice.
   - Pressing `Esc` (`ui_cancel`) or clicking `[Esc] Close` closes the dialogue immediately (and `Esc` also closes `NPCIntroOverlay`, `ShrineCinematicOverlay`, and `PlayerMenuUI`).
   - If `DialogueData.bgm_id` is set (registered in `config/audio/music_config.gd`), it plays during the talk and restores the zone's BGM afterward.
4. **Reusable `NPCBase` (`scenes/npc/npc_base.tscn`):**
   - Y-sorted `StaticBody2D` with a floating `[G / Space] Talk` prompt bubble when the player enters `InteractionArea`.
   - Switches from `intro_dialogue` to `repeat_dialogue` once `completed_flag` is set in `StoryFlags`.

## How to Customize or Add a New NPC
- **Swap Placeholder Art:** Replace `sprite_texture` on the `NPCBase` node in the Inspector (e.g., in `scenes/zones/village/village.tscn`) and `portrait` on its `DialogueData` `.tres` resource.
- **Add a Custom NPC Voice or Music (3-Sound NPC Audio Hierarchy):**
  1. **Voiceline (`SfxCategory.NPC_VOICE`):** Drop a `.wav` in `assets/audio/sfx/npcs/`, register it in `config/audio/sfx_config.gd` (e.g. `&"npc_talk_female"`), and set `talk_sfx_id` on `DialogueData` or `talk_sfx_id_override` on `NPCBase` (defaults to `&"npc_talk"`).
  2. **Interaction / Talk BGM:** Drop a loop in `assets/audio/music/npcs/`, register it in `config/audio/music_config.gd`, and set `bgm_id` on `DialogueData` or `talk_bgm_id_override` on `NPCBase` (defaults to `&"npc_talk_bgm_default"`).
  3. **Cinematic Intro BGM:** Set `intro_bgm_id` on `NPCIntroData`. If blank, it uses the NPC's custom talk BGM; if that is also blank, it falls back to `&"npc_intro_default"`.
- **Enable a First-Time Cinematic Intro:** Create an `NPCIntroData` `.tres` resource (`enabled = true`, unique `seen_flag`, `title`, `subtitle`, `center_sprite`, `monologue_lines`) and assign it to `cinematic_intro` on `NPCBase`. Leave `cinematic_intro` empty (or `enabled = false`) for normal NPCs that should skip the intro.
- **Create a New Conversation:** Create a new `DialogueData` `.tres` resource in `data/dialogue/`, add `DialogueNode` entries with unique `node_id`s, wire `next_node_id` or `choices`, and optionally attach `DialogueGift` items or a `bgm_id` from `MusicConfig`.
- **Gate a Portal:** Set `required_flag` and `locked_message` on any `ZonePortal` (`scripts/arena/zone_portal.gd`) to require a `StoryFlags` flag before allowing zone travel.
