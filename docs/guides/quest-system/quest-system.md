# Quest System Guide

## What Was Built
1. **Data-Driven Quests (`resources/quests/`):**
   - `QuestData` resources define quests in `.tres` files (`data/quests/`).
   - **Objectives** extend `QuestObjective` (`KillObjective`, `CollectObjective`, `TalkObjective`, `InteractObjective`).
   - **Rewards** extend `QuestReward` (`XPReward`, `GoldReward`, `ItemReward`, `SkillPointReward`).
2. **`QuestManager` Autoload (`systems/quests/quest_manager.gd`):**
   - Automatically loads `.tres` quests from `res://data/quests/`.
   - Tracks progress in a serializable dictionary (`export_save_data()` / `import_save_data()`) and listens to world events (`report_enemy_killed`, `report_item_collected`, `report_npc_talked`, `report_object_interacted`).
3. **NPC Dialogue, Quest Hub & Overhead Markers:**
   - Set `npc_id` on any `NPCBase` instance to bind quests to it.
   - `QuestDialogueBuilder` (`scripts/npc/quest_dialogue_builder.gd`) adds natural conversational openers and bridges so NPCs talk to you rather than reading raw quest descriptions, and builds an *Arcuz 2*-style Hub Menu when an NPC has 2+ quests (`[?] Ready`, `[!] Available`, `[…] In Progress`, `Just Chat`).
   - `DialogueUI` (`QuestCard`) previews Objectives and Rewards above the dialogue box during Offer, In-Progress, and Turn-In.
   - `QuestMarker` (`!`/`?`) updates automatically via `QuestManager.npc_marker_updated`.
4. **UI (`[Q] Quests` & HUD Tracker):**
   - Press `Q` (or click `[Q] Quests`) to view active quests, pin one to the right-side HUD tracker, drop (`Drop`) side quests, see the Turn-In NPC, or expand **Completed Quests**.
   - `QuestTrackerHUD` shows `"✓ Return to <NPC>!"` when ready to turn in and automatically hides while talking to NPCs.

## How to Add a New Quest
1. Create a new `.tres` resource of type `QuestData` in `res://data/quests/`.
2. Set a unique `quest_id`, `title`, `description`, `category` (`MAIN` or `SIDE`), `giver_npc_id`, and `turn_in_npc_id`.
3. Add one or more `QuestObjective` sub-resources and `QuestReward` sub-resources.
4. For a side quest with a fallback: set `auto_accept = false`, `rejection_behavior = SWAP_TO_FALLBACK`, and assign `fallback_quest`.
5. `QuestManager` loads all `.tres` files in `res://data/quests/` on startup—no code changes needed.

## How to Add a New Objective or Reward Type
- **Objective:** Create a script extending `res://resources/quests/quest_objective.gd`, give it a `class_name`, and override `matches_event(event_type, target_id)`.
- **Reward:** Create a script extending `res://resources/quests/quest_reward.gd`, give it a `class_name`, and override `grant(player)` and `get_display_text()`.
