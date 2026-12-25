@tool
extends "res://quests/quest_objective.gd"
class_name TalkObjective
## Quest objective satisfied by speaking with an NPC matching npc_id.

@export var npc_id: StringName = &""


func matches_event(event_type: StringName, target_id: StringName) -> bool:
	if event_type != &"npc_talked":
		return false
	return npc_id != &"" and npc_id == target_id


func get_progress_text(current_count: int) -> String:
	if target_count <= 1:
		return description if not description.is_empty() else String(id)
	return super.get_progress_text(current_count)
