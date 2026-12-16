@tool
extends "res://resources/quests/quest_reward.gd"
class_name XPReward
## Grants experience points to the player on quest turn-in.

@export var amount: int = 25


func grant(player: Node) -> void:
	if not is_instance_valid(player):
		return
	var prog: Node = player.get("progression") as Node
	if is_instance_valid(prog) and prog.has_method("gain_exp"):
		prog.gain_exp(maxi(0, amount))


func get_display_text() -> String:
	return "%d XP" % maxi(0, amount)
