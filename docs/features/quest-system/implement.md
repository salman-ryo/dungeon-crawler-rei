# Quest System — Implementation Spec

## Purpose
Provide a modular, extensible RPG quest system supporting polymorphic objectives and rewards, a serializable `QuestManager` autoload, state-aware NPC dialogue with rejection/fallback branching, *Arcuz 2*-style overhead NPC markers, a `[Q] Quests` journal tab, and a compact right-side HUD tracker.

## Files
- **Resources (`resources/quests/`):**
  - `quest_objective.gd` (`QuestObjective`), `kill_objective.gd` (`KillObjective`), `collect_objective.gd` (`CollectObjective`), `talk_objective.gd` (`TalkObjective`), `interact_objective.gd` (`InteractObjective`)
  - `quest_reward.gd` (`QuestReward`), `xp_reward.gd` (`XPReward`), `gold_reward.gd` (`GoldReward`), `item_reward.gd` (`ItemReward`), `skill_point_reward.gd` (`SkillPointReward`)
  - `quest_data.gd` (`QuestData`)
- **Runtime Manager:** `systems/quests/quest_manager.gd` (Autoload `QuestManager` in `project.godot`)
- **NPC & Markers:** `scripts/npc/npc_base.gd`, `scenes/npc/npc_base.tscn`, `scripts/npc/quest_marker.gd`, `scenes/npc/quest_marker.tscn`
- **UI:** `scripts/ui/tabs/quests_tab.gd`, `scenes/ui/tabs/quests_tab.tscn`, `scripts/ui/quest_tracker_hud.gd`, `scenes/ui/quest_tracker_hud.tscn`, `scenes/main.tscn`, `scripts/arena/main.gd`, `scripts/ui/dialogue_ui.gd`
- **Hooks:** `scripts/enemy/enemy.gd`, `scripts/player/player_progression.gd`, `scripts/player/player_inventory.gd`, `scripts/arena/cat_god_shrine.gd`, `scripts/player/player_skills.gd`
- **Sample Quests (`data/quests/`):** `main_cat_god_blessing.tres`, `side_cull_dungeon_beasts.tres`, `side_cull_dungeon_beasts_fallback.tres`

## Key Behavior
- **Quest States:** `NOT_STARTED`, `ACTIVE`, `READY_TO_TURN_IN`, `COMPLETED`, `DECLINED_SWAPPED`.
- **Dialogue Priority:** `NPCBase` queries `QuestManager.get_priority_quest_for_npc(npc_id)` in order: `READY_TO_TURN_IN` → `ACTIVE` → `NOT_STARTED` (`MAIN` before `SIDE`) → `COMPLETED`, after any first-time `completed_flag` intro completes.
- **Rejection / Fallback:** Side quests (`auto_accept = false`) inject `Accept Quest` / `Decline` choices; declining a `SWAP_TO_FALLBACK` quest marks it `DECLINED_SWAPPED` and unlocks `fallback_quest`.
- **Markers:** Bright gold `!` (Main available), warm amber `!` (Side available), silver `?` (In progress), pulsing bright gold `?` (Ready to turn in), or hidden.
- **Controls:** `Q` (`toggle_quests`) opens `[Q] Quests`; `skill_slot_1..4` use `1`–`4`.
