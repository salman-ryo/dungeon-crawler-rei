@tool
extends Resource
class_name QuestObjective
## Base resource for a single trackable quest objective.
## Subclass this to add new objective types without modifying QuestManager.

@export var id: StringName = &""
@export var description: String = ""
@export var target_count: int = 1
@export var show_count: bool = true


func is_complete(current_count: int) -> bool:
	return current_count >= maxi(1, target_count)


func get_progress_text(current_count: int) -> String:
	var label: String = description if not description.is_empty() else String(id)
	if not show_count:
		return label
	var clamped: int = clampi(current_count, 0, maxi(1, target_count))
	return "%s: %d/%d" % [label, clamped, maxi(1, target_count)]


func matches_event(_event_type: StringName, _target_id: StringName) -> bool:
	return false
