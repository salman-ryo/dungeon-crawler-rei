@tool
extends "res://resources/quests/quest_reward.gd"
class_name GoldReward
## Grants gold currency to the player on quest turn-in.

@export var amount: int = 10


func grant(player: Node) -> void:
	if not is_instance_valid(player):
		return
	var prog: Node = player.get("progression") as Node
	if is_instance_valid(prog) and prog.has_method("add_gold"):
		prog.add_gold(maxi(0, amount))


func get_display_text() -> String:
	return "%d Gold" % maxi(0, amount)
