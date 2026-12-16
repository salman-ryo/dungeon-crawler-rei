@tool
extends "res://resources/quests/quest_reward.gd"
class_name SkillPointReward
## Grants skill points to the player on quest turn-in.

@export var amount: int = 1


func grant(player: Node) -> void:
	if not is_instance_valid(player):
		return
	var prog: Node = player.get("progression") as Node
	if is_instance_valid(prog) and prog.has_method("add_skill_points"):
		prog.add_skill_points(maxi(0, amount))


func get_display_text() -> String:
	var pts: int = maxi(0, amount)
	return "%d Skill Pt" % pts if pts == 1 else "%d Skill Pts" % pts
