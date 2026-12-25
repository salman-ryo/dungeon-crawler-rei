extends Node
## Global SaveManager autoload handling Final Fantasy-style save slots (user://saves/slot_N.json),
## playtime tracking, and roguelike pre-run snapshots for death rollback.

const SAVE_DIR := "user://saves/"
const SAVE_VERSION: int = 1
const MAX_SLOTS: int = 4

signal save_completed(slot_index: int)
signal load_completed(slot_index: int)
signal slot_deleted(slot_index: int)
signal run_snapshot_captured
signal run_snapshot_restored(summary: Dictionary)

var playtime_seconds: float = 0.0
var _run_snapshot: Dictionary = {}
var _has_run_snapshot: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if is_instance_valid(DungeonManager):
		if not DungeonManager.run_started.is_connected(_on_dungeon_run_started):
			DungeonManager.run_started.connect(_on_dungeon_run_started)
		if not DungeonManager.run_ended.is_connected(_on_dungeon_run_ended):
			DungeonManager.run_ended.connect(_on_dungeon_run_ended)


func _process(delta: float) -> void:
	playtime_seconds += delta


func _on_dungeon_run_started(_zone: Variant, _subzone: Variant) -> void:
	var player := _get_player()
	if is_instance_valid(player):
		capture_run_snapshot(player)


func _on_dungeon_run_ended() -> void:
	# Snapshot stays clear once safely exited or restored.
	_clear_run_snapshot()


func can_save_now() -> Dictionary:
	if is_instance_valid(DungeonManager) and DungeonManager.is_in_dungeon:
		return {"ok": false, "reason": "Cannot save inside a dungeon!"}
	var player := _get_player()
	if not is_instance_valid(player) or (player.has_method("is_dead") and bool(player.is_dead())):
		return {"ok": false, "reason": "Cannot save right now."}
	return {"ok": true, "reason": ""}


func has_run_snapshot() -> bool:
	return _has_run_snapshot and not _run_snapshot.is_empty()


func capture_run_snapshot(player: Node) -> void:
	if not is_instance_valid(player):
		return
	_run_snapshot = _export_player_data(player)
	_has_run_snapshot = true
	run_snapshot_captured.emit()


func restore_run_snapshot(player: Node) -> Dictionary:
	var summary := {
		"restored": false,
		"levels_lost": 0,
		"gold_lost": 0,
	}
	if not has_run_snapshot() or not is_instance_valid(player):
		return summary

	var prog := player.get("progression") as Node
	var cur_level: int = int(prog.get("level")) if is_instance_valid(prog) else 1
	var cur_gold: int = int(prog.get("gold")) if is_instance_valid(prog) else 0

	var snap_prog: Dictionary = _run_snapshot.get("progression", {})
	var snap_level: int = int(snap_prog.get("level", cur_level))
	var snap_gold: int = int(snap_prog.get("gold", cur_gold))

	summary["levels_lost"] = maxi(0, cur_level - snap_level)
	summary["gold_lost"] = maxi(0, cur_gold - snap_gold)
	summary["restored"] = true

	_import_player_data(player, _run_snapshot)
	_clear_run_snapshot()
	run_snapshot_restored.emit(summary)
	return summary


func _clear_run_snapshot() -> void:
	_run_snapshot.clear()
	_has_run_snapshot = false


func get_slot_path(slot_index: int) -> String:
	return SAVE_DIR.path_join("slot_%d.json" % (slot_index + 1))


func get_slot_summary(slot_index: int) -> Dictionary:
	var empty := {
		"slot_index": slot_index,
		"occupied": false,
		"location": "",
		"level": 0,
		"gold": 0,
		"playtime": 0.0,
		"timestamp": "",
	}
	if slot_index < 0 or slot_index >= MAX_SLOTS:
		return empty
	var path: String = get_slot_path(slot_index)
	if not FileAccess.file_exists(path):
		return empty

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return empty
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return empty
	var d := parsed as Dictionary
	var meta: Dictionary = d.get("meta", {})
	return {
		"slot_index": slot_index,
		"occupied": true,
		"location": String(meta.get("location", "Oakhaven Village")),
		"level": int(meta.get("level", 1)),
		"gold": int(meta.get("gold", 0)),
		"playtime": float(meta.get("playtime_seconds", 0.0)),
		"timestamp": String(meta.get("timestamp", "")),
	}


func save_to_slot(slot_index: int, player: Node = null) -> Dictionary:
	var check: Dictionary = can_save_now()
	if not bool(check.get("ok", false)):
		return check
	if slot_index < 0 or slot_index >= MAX_SLOTS:
		return {"ok": false, "reason": "Invalid save slot."}

	var target_player: Node = player if is_instance_valid(player) else _get_player()
	if not is_instance_valid(target_player):
		return {"ok": false, "reason": "Player not available."}

	var prog := target_player.get("progression") as Node
	var level_val: int = int(prog.get("level")) if is_instance_valid(prog) else 1
	var gold_val: int = int(prog.get("gold")) if is_instance_valid(prog) else 0

	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
	]

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"meta": {
			"location": "Oakhaven Village",
			"level": level_val,
			"gold": gold_val,
			"playtime_seconds": playtime_seconds,
			"timestamp": stamp,
		},
		"player": _export_player_data(target_player),
		"stash": StashManager.export_save_data() if is_instance_valid(StashManager) else {},
		"story_flags": StoryFlags.export_save_data() if is_instance_valid(StoryFlags) else {},
		"quests": QuestManager.export_save_data() if is_instance_valid(QuestManager) else {},
		"dungeon": DungeonManager.export_save_data() if is_instance_valid(DungeonManager) else {},
		"records": RecordsManager.export_save_data() if is_instance_valid(RecordsManager) else {},
	}

	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(get_slot_path(slot_index), FileAccess.WRITE)
	if file == null:
		return {"ok": false, "reason": "Failed to write save file."}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

	save_completed.emit(slot_index)
	return {"ok": true, "reason": "Saved to Slot %d" % (slot_index + 1)}


func load_from_slot(slot_index: int, player: Node = null) -> Dictionary:
	if slot_index < 0 or slot_index >= MAX_SLOTS:
		return {"ok": false, "reason": "Invalid save slot."}
	var path: String = get_slot_path(slot_index)
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "Slot %d is empty." % (slot_index + 1)}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "reason": "Failed to open save file."}
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "Save file is corrupted."}
	var data := parsed as Dictionary

	var target_player: Node = player if is_instance_valid(player) else _get_player()
	if not is_instance_valid(target_player):
		return {"ok": false, "reason": "Player not available."}

	var meta: Dictionary = data.get("meta", {})
	playtime_seconds = maxf(0.0, float(meta.get("playtime_seconds", 0.0)))

	if is_instance_valid(DungeonManager):
		DungeonManager.reset_run_state()
		DungeonManager.import_save_data(data.get("dungeon", {}))
	if is_instance_valid(StoryFlags):
		StoryFlags.import_save_data(data.get("story_flags", {}))
	if is_instance_valid(QuestManager):
		QuestManager.import_save_data(data.get("quests", {}))
	if is_instance_valid(StashManager):
		StashManager.import_save_data(data.get("stash", {}))
	if is_instance_valid(RecordsManager):
		RecordsManager.import_save_data(data.get("records", {}))

	_import_player_data(target_player, data.get("player", {}))
	_clear_run_snapshot()

	load_completed.emit(slot_index)
	return {"ok": true, "reason": "Loaded Slot %d" % (slot_index + 1)}


func delete_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= MAX_SLOTS:
		return false
	var path: String = get_slot_path(slot_index)
	if not FileAccess.file_exists(path):
		return false
	var err: Error = DirAccess.remove_absolute(path)
	if err == OK:
		slot_deleted.emit(slot_index)
		return true
	return false


static func format_playtime(seconds: float) -> String:
	var total: int = maxi(0, int(seconds))
	@warning_ignore("integer_division")
	var h: int = total / 3600
	@warning_ignore("integer_division")
	var m: int = (total % 3600) / 60
	var s: int = total % 60
	return "%02d:%02d:%02d" % [h, m, s]


func _export_player_data(player: Node) -> Dictionary:
	var prog := player.get("progression") as Node
	var skills := player.get("skills") as Node
	var equip := player.get("equipment") as Node
	var inv := player.get("inventory") as Node
	return {
		"progression": prog.export_save_data() if is_instance_valid(prog) and prog.has_method("export_save_data") else {},
		"skills": skills.export_save_data() if is_instance_valid(skills) and skills.has_method("export_save_data") else {},
		"equipment": equip.export_save_data() if is_instance_valid(equip) and equip.has_method("export_save_data") else {},
		"inventory": inv.export_save_data() if is_instance_valid(inv) and inv.has_method("export_save_data") else {},
	}


func _import_player_data(player: Node, data: Dictionary) -> void:
	var prog := player.get("progression") as Node
	var skills := player.get("skills") as Node
	var equip := player.get("equipment") as Node
	var inv := player.get("inventory") as Node

	if is_instance_valid(prog) and prog.has_method("import_save_data"):
		prog.import_save_data(data.get("progression", {}))
	if is_instance_valid(equip) and equip.has_method("import_save_data"):
		equip.import_save_data(data.get("equipment", {}))
	if is_instance_valid(inv) and inv.has_method("import_save_data"):
		inv.import_save_data(data.get("inventory", {}))
	if is_instance_valid(skills) and skills.has_method("import_save_data"):
		skills.import_save_data(data.get("skills", {}))

	if player.has_method("get_max_hp"):
		var max_hp_val: int = int(player.get_max_hp())
		player.set("hp", max_hp_val)
		if player.has_signal("health_changed"):
			player.emit_signal("health_changed", max_hp_val, max_hp_val)
	if player.has_method("get_max_mp"):
		var max_mp_val: int = int(player.get_max_mp())
		player.set("mp", max_mp_val)
		if player.has_signal("mana_changed"):
			player.emit_signal("mana_changed", max_mp_val, max_mp_val)


func _get_player() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("player") if tree != null else null
