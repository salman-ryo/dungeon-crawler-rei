@tool
extends "res://resources/quests/quest_objective.gd"
class_name InteractObjective
## Quest objective satisfied by interacting with a world object matching object_id.

@export var object_id: StringName = &""


func matches_event(event_type: StringName, target_id: StringName) -> bool:
	if event_type != &"object_interacted":
		return false
	return object_id != &"" and object_id == target_id
