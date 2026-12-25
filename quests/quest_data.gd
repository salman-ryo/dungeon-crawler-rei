@tool
extends Resource
class_name QuestData
## Complete quest definition including objectives, rewards, NPC bindings,
## prerequisite quests, and rejection/fallback branching.

const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const QuestObjectiveScript = preload("res://quests/quest_objective.gd")
const QuestRewardScript = preload("res://quests/quest_reward.gd")

enum Category {
	MAIN,
	SIDE,
}

enum RejectionBehavior {
	REPEAT_OFFER,
	SWAP_TO_FALLBACK,
}

@export var quest_id: StringName = &""
@export var title: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.SIDE
@export var auto_accept: bool = false
@export var auto_complete: bool = false
@export var rejection_behavior: RejectionBehavior = RejectionBehavior.REPEAT_OFFER
@export var fallback_quest: QuestData = null

@export_group("Objectives & Rewards")
@export var objectives: Array[QuestObjectiveScript] = []
@export var rewards: Array[QuestRewardScript] = []

@export_group("NPC & Prerequisites")
@export var giver_npc_id: StringName = &""
@export var turn_in_npc_id: StringName = &""
@export var prerequisite_quest_ids: Array[StringName] = []
## Optional custom label shown in the NPC quest hub list instead of "[!] <title>".
@export var hub_choice_label: String = ""

@export_group("Dialogue Overrides (Optional)")
@export var offer_dialogue: DialogueDataScript = null
@export var in_progress_dialogue: DialogueDataScript = null
@export var ready_dialogue: DialogueDataScript = null
@export var completed_dialogue: DialogueDataScript = null

@export_group("Audio (Optional)")
## Optional MusicConfig ID to play during scripted quest encounters/cutscenes (empty = keep zone BGM).
@export var bgm_id: StringName = &""
