@tool
extends "res://resources/quests/quest_objective.gd"
class_name CollectObjective
## Quest objective satisfied by holding or collecting items matching item_id.

@export var item_id: StringName = &""
@export var consume_on_turn_in: bool = true


func matches_event(event_type: StringName, target_id: StringName) -> bool:
	if event_type != &"item_collected":
		return false
	return item_id != &"" and item_id == target_id
