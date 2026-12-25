extends RefCounted
class_name QuestDialogueBuilder
## Builds concise, modern RPG quest dialogue for NPCs:
## - Greets the player at most once per interaction (never re-greets after a hub choice).
## - Uses the player's name ("Rei") sparingly so dialogue feels natural.
## - Never shows quest.title in spoken dialogue (shown only on the quest card/hub list).

const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const QuestDataScript = preload("res://quests/quest_data.gd")

const HUB_GREETINGS_NEW: Array[String] = [
	"Hello there. What can I help you with?",
	"Got a few things going on—what's on your mind?",
]

const HUB_GREETINGS_KNOWN: Array[String] = [
	"Good to see you, Rei. What's on your mind?",
	"Hey, Rei. Need something, or checking in on a task?",
	"Back again? Let me know what you need.",
]

# Used only when opening a quest directly (not from the hub menu).
const DIRECT_OFFER_OPENERS_NEW: Array[String] = [
	"Good timing—I could use a hand. ",
	"Mind helping me out with something? ",
	"Got a moment? ",
]

const DIRECT_OFFER_OPENERS_KNOWN: Array[String] = [
	"Rei, got a moment? ",
	"Good timing—mind lending a hand? ",
	"Could use your help with something. ",
]

# Used when the player already picked a quest from the hub menu (no re-greeting).
const HUB_OFFER_BRIDGES: Array[String] = [
	"Here's the deal: ",
	"Here's what I need: ",
	"Sure—",
]

const IN_PROGRESS_DIRECT: Array[String] = [
	"Still working on that? Check your objectives and come back once you're done.",
	"You've still got a bit left to finish. Let me know when you're ready!",
]

const IN_PROGRESS_FROM_HUB: Array[String] = [
	"Still a bit left on that one—check your objectives and let me know when you're done.",
	"Looks like that's still in progress. Come back once you've finished it!",
]

const READY_DIRECT: Array[String] = [
	"Nice work, Rei! You handled that cleanly. Ready to claim your reward?",
	"You pulled it off! Everything's taken care of—here's your reward.",
]

const READY_FROM_HUB: Array[String] = [
	"All done! Ready for your reward?",
	"Nice work wrapping that up. Go ahead and claim your reward.",
]


static func build_hub_dialogue(
	npc_name: String,
	portrait: Texture2D,
	grouped_quests: Dictionary,
	has_chat_dialogue: bool,
	knows_player: bool = false
) -> DialogueDataScript:
	var dlg := DialogueDataScript.new()
	dlg.speaker_name = npc_name
	dlg.portrait = portrait
	dlg.start_node_id = &"hub"

	var node := DialogueNodeScript.new()
	node.node_id = &"hub"
	var seed_idx: int = absi(npc_name.hash())
	var greetings: Array[String] = HUB_GREETINGS_KNOWN if knows_player else HUB_GREETINGS_NEW
	node.text = greetings[seed_idx % greetings.size()]

	var choices: Array[DialogueChoiceScript] = []
	var ready_list: Array = grouped_quests.get("ready", [])
	var available_list: Array = grouped_quests.get("available", [])
	var active_list: Array = grouped_quests.get("active", [])

	for q_var in ready_list:
		var q := q_var as QuestDataScript
		if q != null:
			var c := DialogueChoiceScript.new()
			c.label = "[?] %s (Ready!)" % q.title
			c.action_id = StringName("quest_select:" + String(q.quest_id))
			choices.append(c)

	for q_var in available_list:
		var q := q_var as QuestDataScript
		if q != null:
			var c := DialogueChoiceScript.new()
			c.label = q.hub_choice_label if not q.hub_choice_label.is_empty() else ("[!] %s" % q.title)
			c.action_id = StringName("quest_select:" + String(q.quest_id))
			choices.append(c)

	for q_var in active_list:
		var q := q_var as QuestDataScript
		if q != null:
			var c := DialogueChoiceScript.new()
			c.label = "[…] %s (In Progress)" % q.title
			c.action_id = StringName("quest_select:" + String(q.quest_id))
			choices.append(c)

	if has_chat_dialogue:
		var chat_c := DialogueChoiceScript.new()
		chat_c.label = "Just Chat"
		chat_c.action_id = &"npc_chat"
		choices.append(chat_c)

	var leave_c := DialogueChoiceScript.new()
	leave_c.label = "Leave"
	leave_c.action_id = &"npc_leave"
	choices.append(leave_c)

	node.choices = choices
	dlg.nodes = [node]
	return dlg


static func build_quest_dialogue(
	quest: QuestDataScript,
	q_state: int,
	npc_name: String,
	portrait: Texture2D,
	qm: Node,
	knows_player: bool = false,
	from_hub: bool = false
) -> DialogueDataScript:
	# QuestManager.QuestState: NOT_STARTED=0, ACTIVE=1, READY_TO_TURN_IN=2
	var seed_idx: int = absi(String(quest.quest_id).hash())
	match q_state:
		2:
			if quest.ready_dialogue != null:
				return _inject_turn_in_choices(quest.ready_dialogue)
			var ready_pool: Array[String] = READY_FROM_HUB if from_hub else READY_DIRECT
			var line: String = ready_pool[seed_idx % ready_pool.size()]
			var dlg := _make_single_node_dialogue(npc_name, portrait, line)
			return _inject_turn_in_choices(dlg)
		1:
			if quest.in_progress_dialogue != null:
				return _resolve_dynamic_tokens(quest.in_progress_dialogue)
			var prog_pool: Array[String] = IN_PROGRESS_FROM_HUB if from_hub else IN_PROGRESS_DIRECT
			var line: String = prog_pool[seed_idx % prog_pool.size()]
			return _make_single_node_dialogue(npc_name, portrait, line)
		0:
			if quest.offer_dialogue != null:
				var resolved_offer := _resolve_dynamic_tokens(quest.offer_dialogue)
				if not quest.auto_accept:
					return _inject_accept_decline_choices(resolved_offer)
				return resolved_offer
			var lead: String = ""
			if from_hub:
				lead = HUB_OFFER_BRIDGES[seed_idx % HUB_OFFER_BRIDGES.size()]
			else:
				var openers: Array[String] = DIRECT_OFFER_OPENERS_KNOWN if knows_player else DIRECT_OFFER_OPENERS_NEW
				lead = openers[seed_idx % openers.size()]
			var body_text: String = _naturalize_offer_description(lead, quest.description)
			var dlg := _make_single_node_dialogue(npc_name, portrait, body_text)
			if not quest.auto_accept:
				return _inject_accept_decline_choices(dlg)
			var ack := DialogueChoiceScript.new()
			ack.label = "I'll do it"
			ack.action_id = &"quest_accept"
			if not dlg.nodes.is_empty():
				dlg.nodes[0].choices = [ack]
			return dlg
	return _make_single_node_dialogue(npc_name, portrait, "")


static func build_quest_card_info(quest: QuestDataScript, q_state: int, qm: Node) -> Dictionary:
	if quest == null:
		return {}
	if q_state != 0 and q_state != 1 and q_state != 2:
		return {}

	var obj_lines: Array[String] = []
	for obj in quest.objectives:
		if obj == null:
			continue
		var cur: int = 0
		if is_instance_valid(qm):
			cur = int(qm.get_objective_progress(quest.quest_id, obj.id))
		if q_state == 2:
			cur = obj.target_count
		var done: bool = obj.is_complete(cur)
		obj_lines.append(("✓ " if done else "• ") + obj.get_progress_text(cur))

	var rew_lines: Array[String] = []
	for rew in quest.rewards:
		if rew == null:
			continue
		var txt: String = rew.get_display_text()
		if not txt.is_empty():
			rew_lines.append(txt)

	var header_text: String = ""
	if q_state == 2:
		header_text = "★ QUEST COMPLETE"
	elif q_state == 1:
		header_text = "ACTIVE OBJECTIVES"
	else:
		header_text = "MAIN QUEST" if quest.category == QuestDataScript.Category.MAIN else "SIDE QUEST"

	return {
		"header": header_text,
		"is_main": quest.category == QuestDataScript.Category.MAIN,
		"is_ready": q_state == 2,
		"objectives": obj_lines,
		"rewards": rew_lines,
	}


static func _naturalize_offer_description(bridge: String, description: String) -> String:
	var trimmed: String = description.strip_edges()
	if trimmed.is_empty():
		return bridge.strip_edges()
	if bridge.ends_with("—") and trimmed.length() > 1:
		var first: String = trimmed.substr(0, 1)
		if first != "I" or (trimmed.length() > 1 and trimmed.substr(1, 1) != " "):
			trimmed = first.to_lower() + trimmed.substr(1)
	return bridge + trimmed


static func _make_single_node_dialogue(npc_name: String, portrait: Texture2D, text_body: String) -> DialogueDataScript:
	var dlg := DialogueDataScript.new()
	dlg.speaker_name = npc_name
	dlg.portrait = portrait
	dlg.start_node_id = &"start"
	var node := DialogueNodeScript.new()
	node.node_id = &"start"
	node.text = text_body
	dlg.nodes = [node]
	return dlg


static func _inject_accept_decline_choices(base_dlg: DialogueDataScript) -> DialogueDataScript:
	if base_dlg == null or base_dlg.nodes.is_empty():
		return base_dlg
	var cloned: DialogueDataScript = base_dlg.duplicate(true) as DialogueDataScript
	if cloned == null:
		return base_dlg
	var target_node: DialogueNodeScript = _find_terminal_node(cloned)
	if target_node != null and target_node.choices.is_empty():
		var accept := DialogueChoiceScript.new()
		accept.label = "Accept Quest"
		accept.action_id = &"quest_accept"
		var decline := DialogueChoiceScript.new()
		decline.label = "Decline"
		decline.action_id = &"quest_decline"
		target_node.choices = [accept, decline]
	return cloned


static func _inject_turn_in_choices(base_dlg: DialogueDataScript) -> DialogueDataScript:
	if base_dlg == null or base_dlg.nodes.is_empty():
		return base_dlg
	var cloned: DialogueDataScript = base_dlg.duplicate(true) as DialogueDataScript
	if cloned == null:
		return base_dlg
	var target_node: DialogueNodeScript = _find_terminal_node(cloned)
	if target_node != null and target_node.choices.is_empty():
		var claim := DialogueChoiceScript.new()
		claim.label = "Claim Reward"
		claim.action_id = &"quest_turn_in"
		var later := DialogueChoiceScript.new()
		later.label = "Not Yet"
		later.action_id = &"quest_later"
		target_node.choices = [claim, later]
	return cloned


static func _resolve_dynamic_tokens(base_dlg: DialogueDataScript) -> DialogueDataScript:
	if base_dlg == null:
		return null
	var needs_clone: bool = false
	for n in base_dlg.nodes:
		if n != null and (n.text.contains("{skill_tree_key}") or n.text.contains("{inventory_key}")):
			needs_clone = true
			break
	if not needs_clone:
		return base_dlg
	var cloned: DialogueDataScript = base_dlg.duplicate(true) as DialogueDataScript
	if cloned == null:
		return base_dlg
	var pm_script := preload("res://core/prompts/prompt_manager.gd")
	var sk_keys: Array[String] = pm_script.format_action_keys(&"toggle_skill_tree", 1)
	var inv_keys: Array[String] = pm_script.format_action_keys(&"toggle_inventory", 1)
	var sk_str: String = sk_keys[0] if not sk_keys.is_empty() else "K"
	var inv_str: String = inv_keys[0] if not inv_keys.is_empty() else "I"
	for n in cloned.nodes:
		if n != null:
			if n.text.contains("{skill_tree_key}"):
				n.text = n.text.replace("{skill_tree_key}", sk_str)
			if n.text.contains("{inventory_key}"):
				n.text = n.text.replace("{inventory_key}", inv_str)
	return cloned


static func _find_terminal_node(dlg: DialogueDataScript) -> DialogueNodeScript:
	for n in dlg.nodes:
		if n != null and n.next_node_id == &"" and n.choices.is_empty():
			return n
	return dlg.nodes[dlg.nodes.size() - 1]
