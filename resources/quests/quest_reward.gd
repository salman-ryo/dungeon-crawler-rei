@tool
extends Resource
class_name QuestReward
## Base resource for a quest completion reward.
## Subclass this and override grant() and get_display_text() for new reward types.


func grant(_player: Node) -> void:
	pass


func get_display_text() -> String:
	return ""
