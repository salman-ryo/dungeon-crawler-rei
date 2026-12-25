extends Node
## Global QuestManager autoload managing quest definitions, serializable runtime
## state, event-driven objective progress, NPC marker queries, and reward turn-in.

const QuestDataScript = preload("res://quests/quest_data.gd")
const QuestObjectiveScript = preload("res://quests/quest_objective.gd")
const CollectObjectiveScript = preload("res://quests/collect_objective.gd")
const QuestRewardScript = preload("res://quests/quest_reward.gd")
const ItemDataScript = preload("res://items/item_data.gd")

enum QuestState {
	NOT_STARTED,
	ACTIVE,
	READY_TO_TURN_IN,
	COMPLETED,
	DECLINED_SWAPPED,
}

enum MarkerState {
	NONE,
	MAIN_AVAILABLE,
	SIDE_AVAILABLE,
	IN_PROGRESS,
	READY_TO_TURN_IN,
}

signal quest_started(quest_id: StringName)
signal quest_updated(quest_id: StringName)
signal quest_ready_to_turn_in(quest_id: StringName)
signal quest_completed(quest_id: StringName)
signal tracked_quest_changed(quest_id: StringName)
signal npc_marker_updated(npc_id: StringName)
signal reward_toast_requested(reward_labels: Array[String])

const QUESTS_DIR := "res://data/quests/"
const ITEMS_DIR := "res://data/items/"

# quest_id (StringName) -> QuestData
var _quests: Dictionary = {}
# fallback quest_id -> parent quest_id that swaps into it
var _fallback_parents: Dictionary = {}
# Serializable runtime state:
# quest_id (StringName) -> { "state": int (QuestState), "progress": Dictionary (obj_id -> int) }
var _quest_states: Dictionary = {}
var _tracked_quest_id: StringName = &""
var _item_cache: Dictionary = {}
var _item_cache_built: bool = false


func _ready() -> void:
	_load_quests_from_dir(QUESTS_DIR)


func register_quest(quest: QuestDataScript) -> void:
	if quest == null or quest.quest_id == &"":
		return
	_quests[quest.quest_id] = quest
	if not _quest_states.has(quest.quest_id):
		_quest_states[quest.quest_id] = _make_default_entry(quest)
	if quest.fallback_quest != null and quest.fallback_quest.quest_id != &"":
		_fallback_parents[quest.fallback_quest.quest_id] = quest.quest_id
		register_quest(quest.fallback_quest)


func get_quest(quest_id: StringName) -> QuestDataScript:
	return _quests.get(quest_id, null) as QuestDataScript


func get_quest_state(quest_id: StringName) -> QuestState:
	if not _quest_states.has(quest_id):
		return QuestState.NOT_STARTED
	return int(_quest_states[quest_id].get("state", QuestState.NOT_STARTED)) as QuestState


func get_objective_progress(quest_id: StringName, objective_id: StringName) -> int:
	if not _quest_states.has(quest_id):
		return 0
	var progress: Dictionary = _quest_states[quest_id].get("progress", {})
	return int(progress.get(objective_id, 0))


func get_tracked_quest_id() -> StringName:
	return _tracked_quest_id


func set_tracked_quest(quest_id: StringName) -> void:
	if quest_id != &"":
		var st: QuestState = get_quest_state(quest_id)
		if st != QuestState.ACTIVE and st != QuestState.READY_TO_TURN_IN:
			return
	if _tracked_quest_id == quest_id:
		return
	_tracked_quest_id = quest_id
	tracked_quest_changed.emit(_tracked_quest_id)


func get_active_quests() -> Array[QuestDataScript]:
	var result: Array[QuestDataScript] = []
	for qid in _quests.keys():
		var st: QuestState = get_quest_state(qid)
		if st == QuestState.ACTIVE or st == QuestState.READY_TO_TURN_IN:
			result.append(_quests[qid] as QuestDataScript)
	result.sort_custom(func(a: QuestDataScript, b: QuestDataScript) -> bool:
		if a.category != b.category:
			return a.category < b.category
		return a.title < b.title
	)
	return result


func get_completed_quests() -> Array[QuestDataScript]:
	var result: Array[QuestDataScript] = []
	for qid in _quests.keys():
		if get_quest_state(qid) == QuestState.COMPLETED:
			result.append(_quests[qid] as QuestDataScript)
	result.sort_custom(func(a: QuestDataScript, b: QuestDataScript) -> bool:
		return a.title < b.title
	)
	return result


func is_quest_available(quest_id: StringName) -> bool:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null:
		return false
	if get_quest_state(quest_id) != QuestState.NOT_STARTED:
		return false
	if _fallback_parents.has(quest_id):
		var parent_id: StringName = _fallback_parents[quest_id]
		if get_quest_state(parent_id) != QuestState.DECLINED_SWAPPED:
			return false
	for prereq_id in quest.prerequisite_quest_ids:
		if prereq_id != &"" and get_quest_state(prereq_id) != QuestState.COMPLETED:
			return false
	return true


func start_quest(quest_id: StringName) -> bool:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null or not is_quest_available(quest_id):
		return false
	var entry: Dictionary = _make_default_entry(quest)
	entry["state"] = QuestState.ACTIVE
	_quest_states[quest_id] = entry

	# Sync any existing inventory items for CollectObjectives immediately.
	var player: Node = _get_player()
	if is_instance_valid(player):
		var inv: Node = player.get("inventory") as Node
		if is_instance_valid(inv) and inv.has_method("get_item_count"):
			for obj in quest.objectives:
				if obj is CollectObjectiveScript:
					var c_obj := obj as CollectObjectiveScript
					var held: int = int(inv.get_item_count(c_obj.item_id))
					if held > 0:
						(entry["progress"] as Dictionary)[obj.id] = mini(held, maxi(1, obj.target_count))

	var should_track: bool = (_tracked_quest_id == &"")
	if not should_track and quest.category == QuestDataScript.Category.MAIN:
		var cur_tracked: QuestDataScript = get_quest(_tracked_quest_id)
		if cur_tracked != null and cur_tracked.category == QuestDataScript.Category.SIDE and get_quest_state(_tracked_quest_id) != QuestState.READY_TO_TURN_IN:
			should_track = true
	if should_track:
		_tracked_quest_id = quest_id
		tracked_quest_changed.emit(_tracked_quest_id)

	if quest.bgm_id != &"" and quest_id != &"main_opening_ambush":
		var am := get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("push_music_override"):
			am.push_music_override(StringName("quest_" + String(quest_id)), quest.bgm_id)

	quest_started.emit(quest_id)
	_check_ready_transition(quest_id)
	_emit_markers_for_quest(quest)
	return true


func decline_quest(quest_id: StringName) -> void:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null:
		return
	if get_quest_state(quest_id) != QuestState.NOT_STARTED:
		return
	if quest.rejection_behavior == QuestDataScript.RejectionBehavior.SWAP_TO_FALLBACK and quest.fallback_quest != null:
		if not _quest_states.has(quest_id):
			_quest_states[quest_id] = _make_default_entry(quest)
		_quest_states[quest_id]["state"] = QuestState.DECLINED_SWAPPED
		_emit_markers_for_quest(quest)
		_emit_markers_for_quest(quest.fallback_quest)


func abandon_quest(quest_id: StringName) -> bool:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null or quest.category == QuestDataScript.Category.MAIN:
		return false
	var st: QuestState = get_quest_state(quest_id)
	if st != QuestState.ACTIVE and st != QuestState.READY_TO_TURN_IN:
		return false
	_quest_states[quest_id] = _make_default_entry(quest)
	if _tracked_quest_id == quest_id:
		_tracked_quest_id = &""
		var remaining: Array[QuestDataScript] = get_active_quests()
		if not remaining.is_empty():
			_tracked_quest_id = remaining[0].quest_id
		tracked_quest_changed.emit(_tracked_quest_id)
	quest_updated.emit(quest_id)
	_emit_markers_for_quest(quest)
	return true


func turn_in_quest(quest_id: StringName, player: Node = null) -> bool:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null or get_quest_state(quest_id) != QuestState.READY_TO_TURN_IN:
		return false

	var target_player: Node = player if is_instance_valid(player) else _get_player()
	if is_instance_valid(target_player):
		var inv: Node = target_player.get("inventory") as Node
		if is_instance_valid(inv) and inv.has_method("consume_item"):
			for obj in quest.objectives:
				if obj is CollectObjectiveScript:
					var c_obj := obj as CollectObjectiveScript
					if c_obj.consume_on_turn_in:
						inv.consume_item(c_obj.item_id, maxi(1, obj.target_count))

	var reward_labels: Array[String] = []
	for reward in quest.rewards:
		if reward == null:
			continue
		reward.grant(target_player)
		var txt: String = reward.get_display_text()
		if not txt.is_empty():
			reward_labels.append(txt)

	_quest_states[quest_id]["state"] = QuestState.COMPLETED
	if _tracked_quest_id == quest_id:
		_tracked_quest_id = &""
		var remaining: Array[QuestDataScript] = get_active_quests()
		if not remaining.is_empty():
			_tracked_quest_id = remaining[0].quest_id
		tracked_quest_changed.emit(_tracked_quest_id)

	quest_completed.emit(quest_id)
	_emit_markers_for_quest(quest)
	_emit_markers_for_newly_unlocked(quest_id)

	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am):
		if quest.bgm_id != &"" and am.has_method("pop_music_override"):
			am.pop_music_override(StringName("quest_" + String(quest_id)))
		if am.has_method("play_sfx"):
			am.play_sfx(&"level_up")

	if not reward_labels.is_empty():
		reward_toast_requested.emit(reward_labels)
		var dialogue_ui := _get_dialogue_ui()
		if is_instance_valid(dialogue_ui) and dialogue_ui.is_open() and dialogue_ui.has_method("show_reward_toast"):
			dialogue_ui.show_reward_toast(reward_labels)

	return true


func report_enemy_killed(enemy_id: StringName) -> void:
	_process_objective_event(&"enemy_killed", enemy_id, 1)


func report_item_collected(item_id: StringName, count: int = 1) -> void:
	_process_objective_event(&"item_collected", item_id, maxi(1, count))


func report_npc_talked(npc_id: StringName) -> void:
	_process_objective_event(&"npc_talked", npc_id, 1)


func report_object_interacted(object_id: StringName) -> void:
	_process_objective_event(&"object_interacted", object_id, 1)


func get_npc_quests_by_state(npc_id: StringName) -> Dictionary:
	## Returns { "ready": Array[QuestData], "available": Array[QuestData], "active": Array[QuestData] }
	## for the given NPC, each sorted MAIN before SIDE, then alphabetically by title.
	var empty: Dictionary = {"ready": [], "available": [], "active": []}
	if npc_id == &"":
		return empty

	var ready_list: Array[QuestDataScript] = []
	var available_list: Array[QuestDataScript] = []
	var active_list: Array[QuestDataScript] = []

	for qid in _quests.keys():
		var q: QuestDataScript = _quests[qid] as QuestDataScript
		if q == null:
			continue
		var st: QuestState = get_quest_state(qid)
		var turn_in_id: StringName = q.turn_in_npc_id if q.turn_in_npc_id != &"" else q.giver_npc_id
		if st == QuestState.READY_TO_TURN_IN and turn_in_id == npc_id:
			ready_list.append(q)
		elif st == QuestState.NOT_STARTED and q.giver_npc_id == npc_id and is_quest_available(qid):
			available_list.append(q)
		elif st == QuestState.ACTIVE and (turn_in_id == npc_id or q.giver_npc_id == npc_id):
			active_list.append(q)

	var sort_by_cat := func(a: QuestDataScript, b: QuestDataScript) -> bool:
		if a.category != b.category:
			return a.category < b.category
		return a.title < b.title

	ready_list.sort_custom(sort_by_cat)
	available_list.sort_custom(sort_by_cat)
	active_list.sort_custom(sort_by_cat)
	return {"ready": ready_list, "available": available_list, "active": active_list}


func get_priority_quest_for_npc(npc_id: StringName) -> Dictionary:
	## Returns { "quest": QuestData, "state": QuestState } in priority order:
	## READY_TO_TURN_IN -> ACTIVE -> NOT_STARTED (MAIN before SIDE).
	var grouped: Dictionary = get_npc_quests_by_state(npc_id)
	var ready_list: Array = grouped.get("ready", [])
	if not ready_list.is_empty():
		return {"quest": ready_list[0], "state": QuestState.READY_TO_TURN_IN}
	var active_list: Array = grouped.get("active", [])
	if not active_list.is_empty():
		return {"quest": active_list[0], "state": QuestState.ACTIVE}
	var available_list: Array = grouped.get("available", [])
	if not available_list.is_empty():
		return {"quest": available_list[0], "state": QuestState.NOT_STARTED}
	return {}


func get_npc_display_name(npc_id: StringName) -> String:
	if npc_id == &"":
		return ""
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group(&"npcs"):
			if is_instance_valid(node) and node.get("npc_id") == npc_id:
				var n_name: String = str(node.get("npc_name"))
				if not n_name.is_empty():
					return n_name
	return String(npc_id).replace("_", " ").capitalize()


func get_npc_marker_state(npc_id: StringName) -> MarkerState:
	var info: Dictionary = get_priority_quest_for_npc(npc_id)
	if info.is_empty():
		return MarkerState.NONE
	var q: QuestDataScript = info["quest"] as QuestDataScript
	var st: QuestState = int(info["state"]) as QuestState
	match st:
		QuestState.READY_TO_TURN_IN:
			return MarkerState.READY_TO_TURN_IN
		QuestState.NOT_STARTED:
			if q.category == QuestDataScript.Category.MAIN:
				return MarkerState.MAIN_AVAILABLE
			return MarkerState.SIDE_AVAILABLE
		QuestState.ACTIVE:
			return MarkerState.IN_PROGRESS
	return MarkerState.NONE


func find_item_by_id(item_id: StringName) -> ItemDataScript:
	if item_id == &"":
		return null
	if not _item_cache_built:
		_item_cache_built = true
		_scan_items_dir(ITEMS_DIR)
	return _item_cache.get(item_id, null) as ItemDataScript


func export_save_data() -> Dictionary:
	var serialized: Dictionary = {}
	for qid in _quest_states.keys():
		var entry: Dictionary = _quest_states[qid]
		serialized[String(qid)] = {
			"state": int(entry.get("state", QuestState.NOT_STARTED)),
			"progress": (entry.get("progress", {}) as Dictionary).duplicate(),
		}
	return {
		"tracked_quest_id": String(_tracked_quest_id),
		"quests": serialized,
	}


func import_save_data(data: Dictionary) -> void:
	_tracked_quest_id = StringName(str(data.get("tracked_quest_id", "")))
	var saved_quests: Dictionary = data.get("quests", {})
	for qid_str in saved_quests.keys():
		var qid := StringName(str(qid_str))
		var saved_entry: Dictionary = saved_quests[qid_str]
		var progress_copy: Dictionary = {}
		var saved_prog: Dictionary = saved_entry.get("progress", {})
		for obj_key in saved_prog.keys():
			progress_copy[StringName(str(obj_key))] = int(saved_prog[obj_key])
		_quest_states[qid] = {
			"state": int(saved_entry.get("state", QuestState.NOT_STARTED)),
			"progress": progress_copy,
		}
	tracked_quest_changed.emit(_tracked_quest_id)
	for qid in _quests.keys():
		_emit_markers_for_quest(_quests[qid] as QuestDataScript)


func _process_objective_event(event_type: StringName, target_id: StringName, delta_count: int) -> void:
	if target_id == &"" and event_type != &"enemy_killed":
		return
	for qid in _quests.keys():
		if get_quest_state(qid) != QuestState.ACTIVE:
			continue
		var quest: QuestDataScript = _quests[qid] as QuestDataScript
		if quest == null:
			continue
		var entry: Dictionary = _quest_states[qid]
		var progress: Dictionary = entry["progress"]
		var changed: bool = false
		for obj in quest.objectives:
			if obj == null or not obj.matches_event(event_type, target_id):
				continue
			var cap: int = maxi(1, obj.target_count)
			var prev: int = int(progress.get(obj.id, 0))
			if prev >= cap:
				continue
			var next_val: int = mini(cap, prev + delta_count)
			if next_val != prev:
				progress[obj.id] = next_val
				changed = true
		if changed:
			quest_updated.emit(qid)
			_check_ready_transition(qid)


func _check_ready_transition(quest_id: StringName) -> void:
	if get_quest_state(quest_id) != QuestState.ACTIVE:
		return
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null:
		return
	var progress: Dictionary = _quest_states[quest_id].get("progress", {})
	for obj in quest.objectives:
		if obj == null:
			continue
		var cur: int = int(progress.get(obj.id, 0))
		if not obj.is_complete(cur):
			return
	_quest_states[quest_id]["state"] = QuestState.READY_TO_TURN_IN
	quest_ready_to_turn_in.emit(quest_id)
	_emit_markers_for_quest(quest)
	if quest.auto_complete:
		turn_in_quest(quest_id)


func force_complete_tutorial_quest(quest_id: StringName) -> void:
	var quest: QuestDataScript = get_quest(quest_id)
	if quest == null:
		return
	var entry: Dictionary = _quest_states.get(quest_id, _make_default_entry(quest))
	var progress: Dictionary = entry.get("progress", {})
	for obj in quest.objectives:
		if obj != null and obj.id != &"":
			progress[obj.id] = maxi(1, obj.target_count)
	entry["progress"] = progress
	entry["state"] = QuestState.COMPLETED
	_quest_states[quest_id] = entry
	if _tracked_quest_id == quest_id:
		_tracked_quest_id = &""
		var remaining: Array[QuestDataScript] = get_active_quests()
		if not remaining.is_empty():
			_tracked_quest_id = remaining[0].quest_id
		tracked_quest_changed.emit(_tracked_quest_id)
	quest_completed.emit(quest_id)
	_emit_markers_for_quest(quest)
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and quest.bgm_id != &"" and am.has_method("pop_music_override"):
		am.pop_music_override(StringName("quest_" + String(quest_id)))


func _make_default_entry(quest: QuestDataScript) -> Dictionary:
	var progress: Dictionary = {}
	for obj in quest.objectives:
		if obj != null and obj.id != &"":
			progress[obj.id] = 0
	return {
		"state": QuestState.NOT_STARTED,
		"progress": progress,
	}


func _emit_markers_for_quest(quest: QuestDataScript) -> void:
	if quest == null:
		return
	if quest.giver_npc_id != &"":
		npc_marker_updated.emit(quest.giver_npc_id)
	if quest.turn_in_npc_id != &"" and quest.turn_in_npc_id != quest.giver_npc_id:
		npc_marker_updated.emit(quest.turn_in_npc_id)


func _emit_markers_for_newly_unlocked(completed_id: StringName) -> void:
	for qid in _quests.keys():
		var q: QuestDataScript = _quests[qid] as QuestDataScript
		if q != null and completed_id in q.prerequisite_quest_ids:
			_emit_markers_for_quest(q)


func _load_quests_from_dir(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		var full_path: String = dir_path.path_join(fname)
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_load_quests_from_dir(full_path)
		elif fname.ends_with(".tres"):
			var res := load(full_path)
			if res is QuestDataScript:
				register_quest(res as QuestDataScript)
		fname = dir.get_next()
	dir.list_dir_end()


func _scan_items_dir(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		var full_path: String = dir_path.path_join(fname)
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_scan_items_dir(full_path)
		elif fname.ends_with(".tres"):
			var res := load(full_path)
			if res is ItemDataScript:
				var item := res as ItemDataScript
				if item.id != &"":
					_item_cache[item.id] = item
		fname = dir.get_next()
	dir.list_dir_end()


func _get_player() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group(&"player") if tree != null else null


func _get_dialogue_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group(&"dialogue_ui") if tree != null else null
