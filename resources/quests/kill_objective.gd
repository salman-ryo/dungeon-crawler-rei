@tool
extends "res://resources/quests/quest_objective.gd"
class_name KillObjective
## Quest objective satisfied by defeating enemies matching enemy_id.

@export var enemy_id: StringName = &""


func matches_event(event_type: StringName, target_id: StringName) -> bool:
	if event_type != &"enemy_killed":
		return false
	if enemy_id == &"":
		return true
	return enemy_id == target_id
