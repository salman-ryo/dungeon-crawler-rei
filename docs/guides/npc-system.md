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
   - Shows the NPC's portrait on the left, speaker name, typewriter text with `&"npc_talk"` speech blips, and branching choice buttons.
   - Pressing `G`, `Space`, or clicking while text is typing **skips to the full sentence** and stops the talking sound immediately; pressing again advances or selects the highlighted choice.
   - If `DialogueData.bgm_id` is set (registered in `config/audio/music_config.gd`), it plays during the talk and restores the zone's BGM afterward.
4. **Reusable `NPCBase` (`scenes/npc/npc_base.tscn`):**
   - Y-sorted `StaticBody2D` with a floating `[G / Space] Talk` prompt bubble when the player enters `InteractionArea`.
   - Switches from `intro_dialogue` to `repeat_dialogue` once `completed_flag` is set in `StoryFlags`.

## How to Customize or Add a New NPC
- **Swap Placeholder Art:** Replace `sprite_texture` on the `NPCBase` node in the Inspector (e.g., in `scenes/zones/village/village.tscn`) and `portrait` on its `DialogueData` `.tres` resource.
- **Add a Custom NPC Voice (e.g., Female or Gruff Voice):**
  1. Drop the `.wav` file into `assets/audio/sfx/npcs/` (e.g. `female_voice.wav`).
  2. Register a new ID in `config/audio/sfx_config.gd` with `"category": AudioDefaults.SfxCategory.NPC_VOICE` (for example `&"npc_talk_female"`, which is already included).
  3. Set `talk_sfx_id` on that NPC's `DialogueData` `.tres` (or `talk_sfx_id_override` on `NPCBase` in the Inspector). Leaving it blank automatically uses the `&"npc_talk"` default.
- **Create a New Conversation:** Create a new `DialogueData` `.tres` resource in `data/dialogue/`, add `DialogueNode` entries with unique `node_id`s, wire `next_node_id` or `choices`, and optionally attach `DialogueGift` items or a `bgm_id` from `MusicConfig`.
- **Gate a Portal:** Set `required_flag` and `locked_message` on any `ZonePortal` (`scripts/arena/zone_portal.gd`) to require a `StoryFlags` flag before allowing zone travel.
