@tool
extends "res://resources/quests/quest_objective.gd"
class_name TalkObjective
## Quest objective satisfied by speaking with an NPC matching npc_id.

@export var npc_id: StringName = &""


func matches_event(event_type: StringName, target_id: StringName) -> bool:
	if event_type != &"npc_talked":
		return false
	return npc_id != &"" and npc_id == target_id
