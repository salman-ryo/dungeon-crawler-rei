# Quest System — Implementation Spec

## Purpose
Provide a modular, extensible RPG quest system supporting polymorphic objectives and rewards, a serializable `QuestManager` autoload, state-aware NPC dialogue with rejection/fallback branching, *Arcuz 2*-style overhead NPC markers, a `[Q] Quests` journal tab, and a compact right-side HUD tracker.

## Files
- **Resources (`resources/quests/`):**
  - `quest_objective.gd` (`QuestObjective`), `kill_objective.gd` (`KillObjective`), `collect_objective.gd` (`CollectObjective`), `talk_objective.gd` (`TalkObjective`), `interact_objective.gd` (`InteractObjective`)
  - `quest_reward.gd` (`QuestReward`), `xp_reward.gd` (`XPReward`), `gold_reward.gd` (`GoldReward`), `item_reward.gd` (`ItemReward`), `skill_point_reward.gd` (`SkillPointReward`)
  - `quest_data.gd` (`QuestData`)
- **Runtime Manager:** `systems/quests/quest_manager.gd` (Autoload `QuestManager` in `project.godot`)
- **NPC, Dialogue & Markers:** `scripts/npc/npc_base.gd`, `scripts/npc/quest_dialogue_builder.gd`, `scenes/npc/npc_base.tscn`, `scripts/npc/quest_marker.gd`, `scenes/npc/quest_marker.tscn`
- **UI:** `scripts/ui/tabs/quests_tab.gd`, `scenes/ui/tabs/quests_tab.tscn`, `scripts/ui/quest_tracker_hud.gd`, `scenes/ui/quest_tracker_hud.tscn`, `scenes/main.tscn`, `scripts/arena/main.gd`, `scripts/ui/dialogue_ui.gd`, `scenes/ui/dialogue_ui.tscn`
- **Hooks:** `scripts/enemy/enemy.gd`, `scripts/player/player_progression.gd`, `scripts/player/player_inventory.gd`, `scripts/arena/cat_god_shrine.gd`, `scripts/player/player_skills.gd`
- **Sample Quests (`data/quests/`):** `main_cat_god_blessing.tres`, `side_cull_dungeon_beasts.tres`, `side_cull_dungeon_beasts_fallback.tres`

## Key Behavior
- **Quest States:** `NOT_STARTED`, `ACTIVE`, `READY_TO_TURN_IN`, `COMPLETED`, `DECLINED_SWAPPED`.
- **Arcuz 2-Style NPC Quest Hub:** `QuestManager.get_npc_quests_by_state(npc_id)` groups `ready`, `available`, and `active` quests. When an NPC has 2+ quests, `NPCBase` opens a conversational Hub menu listing `[?] Ready`, `[!] Available`, `[…] In Progress`, `Just Chat`, and `Leave`, seamlessly transitioning via `DialogueUI.transition_dialogue()`. Completed quests no longer override normal `repeat_dialogue`.
- **Conversational Quest Dialogue & QuestCard:** `QuestDialogueBuilder` wraps offers in natural conversational openers & bridges (never showing `quest.title` in the NPC's spoken offer text, while showing `quest.title` on turn-in), tracks per-NPC familiarity (`met_npc_<npc_id>` / `completed_flag` in `StoryFlags`) so NPCs address **Rei** by name once met, and `DialogueUI/QuestCard` previews Objectives and Rewards during Offer, In-Progress, and Turn-In.
- **Abandon & Tracking:** `QuestManager.abandon_quest(quest_id)` allows dropping `SIDE` quests (`Drop` button in `QuestsTab`); `QuestTrackerHUD` displays `"✓ Return to <NPC>!"` when ready to turn in, and `turn_in_quest()` plays `&"level_up"` SFX.
- **Rejection / Fallback:** Side quests (`auto_accept = false`) inject `Accept Quest` / `Decline` choices; declining a `SWAP_TO_FALLBACK` quest marks it `DECLINED_SWAPPED` and unlocks `fallback_quest`.
- **Markers:** Bright gold `!` (Main available), warm amber `!` (Side available), silver `?` (In progress), pulsing bright gold `?` (Ready to turn in), or hidden.
- **Controls:** `Q` (`toggle_quests`) opens `[Q] Quests`; `skill_slot_1..4` use `1`–`4`.
