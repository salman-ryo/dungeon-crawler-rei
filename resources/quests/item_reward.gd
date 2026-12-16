@tool
extends "res://resources/quests/quest_reward.gd"
class_name ItemReward
## Grants one or more copies of an ItemData resource on quest turn-in.

const ItemDataScript = preload("res://scripts/items/item_data.gd")

@export var item_id: StringName = &""
@export var item_resource: ItemDataScript = null
@export var quantity: int = 1


func grant(player: Node) -> void:
	if not is_instance_valid(player):
		return
	var inv: Node = player.get("inventory") as Node
	if not is_instance_valid(inv) or not inv.has_method("add_item"):
		return
	var resolved: ItemDataScript = _resolve_item()
	if resolved != null:
		inv.add_item(resolved, maxi(1, quantity))


func get_display_text() -> String:
	var resolved: ItemDataScript = _resolve_item()
	var item_name: String = ""
	if resolved != null and not resolved.display_name.is_empty():
		item_name = resolved.display_name
	elif item_id != &"":
		item_name = String(item_id).replace("_", " ").capitalize()
	else:
		item_name = "Item"
	var qty: int = maxi(1, quantity)
	return "%s x%d" % [item_name, qty] if qty > 1 else item_name


func _resolve_item() -> ItemDataScript:
	if item_resource != null:
		return item_resource
	if item_id == &"":
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var qm: Node = tree.root.get_node_or_null("QuestManager") if tree != null else null
	if is_instance_valid(qm) and qm.has_method("find_item_by_id"):
		return qm.find_item_by_id(item_id) as ItemDataScript
	return null
