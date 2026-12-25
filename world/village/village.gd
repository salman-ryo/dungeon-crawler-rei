extends Node2D

const SlimeAcidScene = preload("res://entities/enemies/variants/slime/slime_acid.tscn")
const SlimeHoneyScene = preload("res://entities/enemies/variants/slime/slime_honey.tscn")
const SlimeGrapeScene = preload("res://entities/enemies/variants/slime/slime_grape.tscn")
const SlimeEmberScene = preload("res://entities/enemies/variants/slime/slime_ember.tscn")
const DashIconTex = preload("res://assets/art/ui/skills/dash.png")
const WeaponDataScript = preload("res://items/weapon_data.gd")
const EnemyScript = preload("res://entities/enemies/enemy.gd")
const TutorialBarrierScript = preload("res://world/village/tutorial_barrier.gd")

signal room_ready(floor_layer: TileMapLayer, spawn_position: Vector2)
signal zone_exit_requested(target_zone_path: String, target_spawn_name: String)

@onready var floor_layer: TileMapLayer = $FloorBg

var _spawn_name: String = "Default"
var _is_transitioning: bool = false

var _tutorial_ambush_active: bool = false
var _intro_started: bool = false
var _wave1_slimes: Array[EnemyScript] = []
var _wave2_slime: EnemyScript = null
var _wave1_remaining: int = 0
var _cutscene_playing: bool = false
var _dialogue_connected: bool = false


func set_spawn_name(spawn_name: String) -> void:
	_spawn_name = spawn_name if not spawn_name.is_empty() else "Default"


func _ready() -> void:
	AudioManager.play_music(&"village")
	var dev_node := get_node_or_null("/root/DevTools")
	if is_instance_valid(dev_node) and dev_node.has_signal(&"quest_gate_bypass_changed"):
		if not dev_node.quest_gate_bypass_changed.is_connected(_on_dev_bypass_changed):
			dev_node.quest_gate_bypass_changed.connect(_on_dev_bypass_changed)
	call_deferred("_activate_village")


func _exit_tree() -> void:
	AudioManager.stop_music(0.0)


func _should_bypass_tutorial() -> bool:
	var dev_node := get_node_or_null("/root/DevTools")
	return is_instance_valid(dev_node) and dev_node.has_method("should_bypass_quest_gates") and bool(dev_node.should_bypass_quest_gates())


func _activate_village() -> void:
	_is_transitioning = true

	var portals: Array[Area2D] = []
	var portals_node: Node = get_node_or_null("Portals")
	if portals_node != null:
		for portal in portals_node.get_children():
			if portal is Area2D and portal.has_signal("player_entered_portal"):
				var portal_area: Area2D = portal as Area2D
				portal_area.monitoring = false
				if not portal_area.is_connected("player_entered_portal", _on_portal_entered):
					portal_area.connect("player_entered_portal", _on_portal_entered)
				portals.append(portal_area)

	var bypass: bool = _should_bypass_tutorial()
	_tutorial_ambush_active = (_spawn_name == "Default") and not StoryFlags.has_flag(&"opening_ambush_cleared") and not bypass

	var effective_spawn: String = "TutorialStart" if _tutorial_ambush_active else _spawn_name
	var spawn_marker: Marker2D = get_node_or_null("SpawnPoints/" + effective_spawn) as Marker2D
	if not is_instance_valid(spawn_marker) and effective_spawn != "Default":
		spawn_marker = get_node_or_null("SpawnPoints/Default") as Marker2D
	var spawn_pos: Vector2 = spawn_marker.global_position if is_instance_valid(spawn_marker) else Vector2.ZERO
	print("Village: ready, spawn=%s (%s)" % [spawn_pos, effective_spawn])
	room_ready.emit(floor_layer, spawn_pos)

	_setup_tutorial_state(bypass)

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	if not is_inside_tree():
		return
	await tree.physics_frame
	if not is_inside_tree():
		return

	for portal_area in portals:
		if is_instance_valid(portal_area):
			if portal_area.name == "DungeonPortal" and not StoryFlags.has_flag(&"dungeon_portal_unlocked") and not bypass:
				portal_area.monitoring = false
			else:
				portal_area.monitoring = true
	_is_transitioning = false

	# If IrisReveal is not active (e.g. returning from dungeon / loading save), start tutorial cues immediately.
	var main_node := tree.current_scene
	var iris := main_node.get_node_or_null("UI/IrisReveal") as CanvasItem if is_instance_valid(main_node) else null
	if not is_instance_valid(iris) or not iris.visible:
		on_intro_iris_finished()


func _setup_tutorial_state(bypass: bool) -> void:
	var barriers_node := get_node_or_null("TutorialAmbush/Barriers")
	var dash_trigger := get_node_or_null("TutorialAmbush/BridgeDashTrigger") as Area2D

	if is_instance_valid(dash_trigger) and not dash_trigger.body_entered.is_connected(_on_bridge_dash_trigger_entered):
		dash_trigger.body_entered.connect(_on_bridge_dash_trigger_entered)

	_connect_dialogue_hooks()
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm):
		if qm.has_signal(&"quest_started") and not qm.quest_started.is_connected(_on_quest_started):
			qm.quest_started.connect(_on_quest_started)
		if qm.has_signal(&"quest_completed") and not qm.quest_completed.is_connected(_on_quest_completed):
			qm.quest_completed.connect(_on_quest_completed)
		if qm.has_signal(&"quest_updated") and not qm.quest_updated.is_connected(_on_quest_updated):
			qm.quest_updated.connect(_on_quest_updated)

	if bypass:
		_set_barriers_sealed(false)
		if is_instance_valid(dash_trigger):
			dash_trigger.monitoring = false
		_complete_tutorial_flags_silently()
		return

	if _tutorial_ambush_active:
		_set_barriers_sealed(true)
		if is_instance_valid(dash_trigger):
			dash_trigger.monitoring = false
		_spawn_wave1_slimes()
		if is_instance_valid(qm) and qm.has_method("start_quest") and qm.is_quest_available(&"main_opening_ambush"):
			qm.start_quest(&"main_opening_ambush")
		return

	# Ambush already cleared previously
	_set_barriers_sealed(false)
	var portal_sealed: bool = not StoryFlags.has_flag(&"dungeon_portal_unlocked")
	var portal_barrier := get_node_or_null("TutorialAmbush/Barriers/PortalBarrier") as TutorialBarrierScript
	if is_instance_valid(portal_barrier):
		portal_barrier.set_sealed(portal_sealed)
	if is_instance_valid(dash_trigger):
		dash_trigger.monitoring = not StoryFlags.has_flag(&"received_starter_gear")


func on_intro_iris_finished() -> void:
	if _intro_started:
		return
	_intro_started = true

	if _should_bypass_tutorial():
		return

	if _tutorial_ambush_active:
		_push_ambush_music()
		if is_instance_valid(PromptManager):
			PromptManager.show_blocking_alert(
				&"ambush_alert",
				"It's an ambush!",
				"Slimes have surrounded you! Defeat them with your fists to clear a path.",
				"Press any key or click to fight",
				Color(1.0, 0.42, 0.36, 1.0),
				[
					{"movement": true, "text": "Move"},
					{"action": &"attack", "text": "Attack"},
				]
			)
			var closed_id: StringName = await PromptManager.blocking_alert_closed
			while closed_id != &"ambush_alert" and is_inside_tree() and PromptManager.is_blocking_alert_open():
				closed_id = await PromptManager.blocking_alert_closed
		if not is_inside_tree() or _should_bypass_tutorial():
			return
		for slime in _wave1_slimes:
			if is_instance_valid(slime) and not bool(slime.get("_is_dead")):
				slime.set_physics_process(true)
	elif not StoryFlags.has_flag(&"received_starter_gear"):
		_show_kidnot_guidance_prompt()
	elif not StoryFlags.has_flag(&"opening_tutorial_done"):
		_show_open_bag_prompt()


func _set_barriers_sealed(active: bool) -> void:
	var barriers_node := get_node_or_null("TutorialAmbush/Barriers")
	if barriers_node == null:
		return
	for child in barriers_node.get_children():
		if child is TutorialBarrierScript:
			(child as TutorialBarrierScript).set_sealed(active)


func _dissolve_bridge_barriers() -> void:
	var barriers_node := get_node_or_null("TutorialAmbush/Barriers")
	if barriers_node == null:
		return
	for child in barriers_node.get_children():
		if child is TutorialBarrierScript and child.name != "PortalBarrier":
			(child as TutorialBarrierScript).dissolve(0.48)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"weapon_imbue", {"pitch_min": 1.08, "pitch_max": 1.15, "volume_db": -6.0})


func _dissolve_portal_barrier() -> void:
	var portal_barrier := get_node_or_null("TutorialAmbush/Barriers/PortalBarrier") as TutorialBarrierScript
	if is_instance_valid(portal_barrier):
		portal_barrier.dissolve(0.55)
	var dungeon_portal := get_node_or_null("Portals/DungeonPortal") as Area2D
	if is_instance_valid(dungeon_portal):
		dungeon_portal.monitoring = true
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"weapon_imbue", {"pitch_min": 1.12, "pitch_max": 1.20, "volume_db": -5.0})


func _spawn_wave1_slimes() -> void:
	var start_marker := get_node_or_null("SpawnPoints/TutorialStart") as Marker2D
	var center: Vector2 = start_marker.global_position if is_instance_valid(start_marker) else Vector2(1136.0, 248.0)

	var specs := [
		{"scene": SlimeAcidScene, "offset": Vector2(-58.0, -18.0)},
		{"scene": SlimeHoneyScene, "offset": Vector2(56.0, -24.0)},
		{"scene": SlimeGrapeScene, "offset": Vector2(40.0, 38.0)},
	]

	_wave1_slimes.clear()
	_wave1_remaining = 0

	for spec in specs:
		var packed: PackedScene = spec["scene"] as PackedScene
		var slime := _create_tutorial_slime(packed, center + (spec["offset"] as Vector2), 15, 3, 36.0, 240.0, 10)
		if slime != null:
			slime.set_physics_process(false)
			slime.defeated.connect(_on_wave1_slime_defeated.bind(slime.get_instance_id()))
			_wave1_slimes.append(slime)
			_wave1_remaining += 1


func _create_tutorial_slime(
	packed: PackedScene,
	world_pos: Vector2,
	hp_val: int,
	dmg_val: int,
	spd_val: float,
	detect_radius: float,
	xp_val: int
) -> EnemyScript:
	if packed == null:
		return null
	var slime := packed.instantiate() as EnemyScript
	if slime == null:
		return null
	slime.enemy_id = &"tutorial_slime"
	slime.max_hp = hp_val
	slime.contact_damage = dmg_val
	slime.move_speed = spd_val
	slime.detection_radius = detect_radius
	slime.exp_reward = xp_val
	slime.gold_reward_min = 0
	slime.gold_reward_max = 0
	slime.loot_chance_multiplier = 0.0
	slime.global_position = world_pos
	add_child(slime)

	var tree := get_tree()
	var main_node := tree.current_scene if tree != null else null
	if is_instance_valid(main_node) and main_node.has_method("register_dynamic_enemy"):
		main_node.call("register_dynamic_enemy", slime)
	return slime


func _on_wave1_slime_defeated(slime_iid: int) -> void:
	if not _tutorial_ambush_active or _should_bypass_tutorial():
		return
	var inst := instance_from_id(slime_iid)
	if inst is EnemyScript:
		_wave1_slimes.erase(inst as EnemyScript)
	_wave1_remaining = maxi(0, _wave1_remaining - 1)
	if _wave1_remaining <= 0 and not _cutscene_playing:
		call_deferred("_play_portal_slime_cutscene")


func _play_portal_slime_cutscene() -> void:
	if _cutscene_playing or not is_inside_tree():
		return
	_cutscene_playing = true

	var tree := get_tree()
	var main_node := tree.current_scene if tree != null else null
	var player := tree.get_first_node_in_group(&"player") if tree != null else null
	var portal := get_node_or_null("Portals/DungeonPortal") as Node2D
	var exit_marker := get_node_or_null("SpawnPoints/DungeonExit") as Marker2D

	if is_instance_valid(PromptManager):
		PromptManager.hide_control_hint(&"tutorial_controls")

	if is_instance_valid(player) and player.has_method("set_input_enabled"):
		player.set_input_enabled(false)

	await tree.create_timer(0.28).timeout
	if not is_inside_tree() or _should_bypass_tutorial():
		if is_instance_valid(player) and player.has_method("set_input_enabled"):
			player.set_input_enabled(true)
		_cutscene_playing = false
		return

	var portal_pos: Vector2 = portal.global_position if is_instance_valid(portal) else Vector2(1184.0, 114.0)
	var emerge_pos: Vector2 = exit_marker.global_position if is_instance_valid(exit_marker) else Vector2(1184.0, 156.0)

	if is_instance_valid(main_node) and main_node.has_method("pan_camera_to"):
		await main_node.pan_camera_to(portal_pos, 0.72)
	if not is_inside_tree() or _should_bypass_tutorial():
		if is_instance_valid(main_node) and main_node.has_method("pan_camera_to_player"):
			await main_node.pan_camera_to_player(0.35)
		if is_instance_valid(player) and player.has_method("set_input_enabled"):
			player.set_input_enabled(true)
		_cutscene_playing = false
		return

	if is_instance_valid(portal):
		var glow := portal.get_node_or_null("Glow") as Sprite2D
		if is_instance_valid(glow):
			var g_tw := create_tween()
			g_tw.tween_property(glow, "scale", Vector2(1.75, 1.75), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			g_tw.tween_property(glow, "scale", Vector2(1.25, 1.25), 0.35)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"teleport_spawn")

	_wave2_slime = _create_tutorial_slime(SlimeEmberScene, portal_pos, 20, 4, 46.0, 420.0, 15)
	if is_instance_valid(_wave2_slime):
		_wave2_slime.set_physics_process(false)
		_wave2_slime.scale = Vector2(0.25, 0.25)
		_wave2_slime.defeated.connect(_on_wave2_slime_defeated)
		var hop_tw := create_tween()
		hop_tw.set_parallel(true)
		hop_tw.tween_property(_wave2_slime, "global_position", emerge_pos, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		hop_tw.tween_property(_wave2_slime, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await hop_tw.finished

	await tree.create_timer(0.45).timeout
	if not is_inside_tree():
		return

	if is_instance_valid(main_node) and main_node.has_method("pan_camera_to_player"):
		await main_node.pan_camera_to_player(0.60)
	if not is_inside_tree():
		return

	if is_instance_valid(_wave2_slime) and not bool(_wave2_slime.get("_is_dead")):
		_wave2_slime.set_physics_process(true)
	if is_instance_valid(player) and player.has_method("set_input_enabled"):
		player.set_input_enabled(true)

	_cutscene_playing = false
	if not _should_bypass_tutorial():
		_show_portal_slime_prompt()


func _on_wave2_slime_defeated() -> void:
	if _should_bypass_tutorial():
		return
	_tutorial_ambush_active = false
	StoryFlags.set_flag(&"opening_ambush_cleared", true)
	_dissolve_bridge_barriers()

	var dash_trigger := get_node_or_null("TutorialAmbush/BridgeDashTrigger") as Area2D
	if is_instance_valid(dash_trigger):
		dash_trigger.monitoring = not StoryFlags.has_flag(&"received_starter_gear")

	_show_bridge_rush_prompt()


func _on_bridge_dash_trigger_entered(body: Node2D) -> void:
	if not body.is_in_group(&"player") or _should_bypass_tutorial():
		return
	if not StoryFlags.has_flag(&"opening_ambush_cleared"):
		return

	var dash_trigger := get_node_or_null("TutorialAmbush/BridgeDashTrigger") as Area2D
	if is_instance_valid(dash_trigger):
		dash_trigger.set_deferred("monitoring", false)

	_show_kidnot_guidance_prompt()


func _connect_dialogue_hooks() -> void:
	if _dialogue_connected:
		return
	var tree := get_tree()
	if tree == null:
		return
	var dialogue_ui := tree.get_first_node_in_group(&"dialogue_ui")
	if is_instance_valid(dialogue_ui) and dialogue_ui.has_signal(&"dialogue_finished"):
		if not dialogue_ui.is_connected(&"dialogue_finished", _on_dialogue_finished):
			dialogue_ui.connect(&"dialogue_finished", _on_dialogue_finished)
			_dialogue_connected = true


func _on_dialogue_finished(_dialogue: Resource) -> void:
	if _should_bypass_tutorial():
		return
	if StoryFlags.has_flag(&"received_starter_gear") and not StoryFlags.has_flag(&"opening_tutorial_done"):
		if is_instance_valid(PromptManager):
			PromptManager.hide_world_callout(&"kidnot_callout")
		var player := get_tree().get_first_node_in_group(&"player") if get_tree() != null else null
		if _player_has_equippable_in_bag(player):
			_show_open_bag_prompt()
		else:
			StoryFlags.set_flag(&"opening_tutorial_done", true)
			var qm := get_node_or_null("/root/QuestManager")
			if is_instance_valid(qm) and qm.has_method("report_object_interacted"):
				qm.report_object_interacted(&"equip_starter_gear")
			if is_instance_valid(PromptManager):
				PromptManager.show_control_hint(&"tutorial_controls", [
					{"action": &"interact", "text": "Talk to Sir Kidnot to complete the quest"},
				])


func _player_has_equippable_in_bag(player: Node) -> bool:
	if not is_instance_valid(player):
		return false
	var inv := player.get("inventory") as Node
	if not is_instance_valid(inv) or not inv.has_method("get_slots"):
		return false
	for s in inv.get_slots():
		var item = s.get("item", null)
		if item == null or int(item.get("slot")) == 0:
			continue
		if item is WeaponDataScript and int(item.get("weapon_type")) == WeaponDataScript.WeaponType.FISHING_ROD:
			continue
		return true
	return false


func _show_ambush_combat_prompt() -> void:
	if not is_instance_valid(PromptManager):
		return
	PromptManager.show_control_hint(&"tutorial_controls", [
		{"movement": true, "text": "Move"},
		{"action": &"attack", "text": "Punch Slimes"},
	])


func _show_portal_slime_prompt() -> void:
	if not is_instance_valid(PromptManager):
		return
	PromptManager.show_control_hint(&"tutorial_controls", [
		{"action": &"attack", "text": "Defeat the Portal Slime!"},
	])


func _show_bridge_rush_prompt() -> void:
	if not is_instance_valid(PromptManager):
		return
	PromptManager.show_control_hint(&"tutorial_controls", [
		{"movement": true, "text": "Cross the bridge west to Town Square"},
	], {"auto_pause": false})


func _show_kidnot_guidance_prompt() -> void:
	if not is_instance_valid(PromptManager):
		return
	PromptManager.show_control_hint(&"tutorial_controls", [
		{"action": &"interact", "text": "Talk to Sir Kidnot in Town Square"},
	], {"auto_pause": false})
	var sir_kidnot := get_node_or_null("NPCs/SirKidnot") as Node2D
	if is_instance_valid(sir_kidnot) and not StoryFlags.has_flag(&"received_starter_gear"):
		PromptManager.show_world_callout(&"kidnot_callout", sir_kidnot, "Speak with Sir Kidnot", Vector2(0.0, -58.0), &"interact")


func _show_open_bag_prompt() -> void:
	if not is_instance_valid(PromptManager):
		return
	PromptManager.show_control_hint(&"tutorial_controls", [
		{"action": &"toggle_inventory", "text": "Open Bag to Equip Your Gear"},
	])


func _on_dev_bypass_changed(enabled: bool) -> void:
	if not enabled:
		return
	_tutorial_ambush_active = false
	_cutscene_playing = false
	for slime in _wave1_slimes:
		if is_instance_valid(slime):
			slime.queue_free()
	_wave1_slimes.clear()
	_wave1_remaining = 0
	if is_instance_valid(_wave2_slime):
		_wave2_slime.queue_free()
		_wave2_slime = null

	_set_barriers_sealed(false)
	var dungeon_portal := get_node_or_null("Portals/DungeonPortal") as Area2D
	if is_instance_valid(dungeon_portal):
		dungeon_portal.monitoring = true
	var dash_trigger := get_node_or_null("TutorialAmbush/BridgeDashTrigger") as Area2D
	if is_instance_valid(dash_trigger):
		dash_trigger.set_deferred("monitoring", false)

	var main_node := get_tree().current_scene if get_tree() != null else null
	if is_instance_valid(main_node) and main_node.has_method("pan_camera_to_player"):
		main_node.call_deferred("pan_camera_to_player", 0.25)
	var player := get_tree().get_first_node_in_group(&"player") if get_tree() != null else null
	if is_instance_valid(player) and player.has_method("set_input_enabled"):
		player.set_input_enabled(true)

	_complete_tutorial_flags_silently()


func _complete_tutorial_flags_silently() -> void:
	_pop_ambush_music()
	StoryFlags.set_flag(&"opening_ambush_cleared", true)
	StoryFlags.set_flag(&"dash_unlocked", true)
	StoryFlags.set_flag(&"opening_tutorial_done", true)
	StoryFlags.set_flag(&"dungeon_portal_unlocked", true)
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_method("force_complete_tutorial_quest"):
		qm.call("force_complete_tutorial_quest", &"main_opening_ambush")
	if is_instance_valid(PromptManager):
		PromptManager.clear_all()


func _on_quest_started(quest_id: StringName) -> void:
	if quest_id == &"side_skill_points_intro":
		var tree := get_tree()
		var player := tree.get_first_node_in_group(&"player") if tree != null else null
		var skills := player.get("skills") as Node if is_instance_valid(player) else null
		if is_instance_valid(skills) and skills.has_method("is_unlocked") and bool(skills.is_unlocked(&"dash")) and bool(skills.is_unlocked(&"sprint")):
			var qm := get_node_or_null("/root/QuestManager")
			if is_instance_valid(qm) and qm.has_method("report_object_interacted"):
				qm.report_object_interacted(&"learn_sprint_skill")
			return
		var prog := player.get("progression") as Node if is_instance_valid(player) else null
		if is_instance_valid(prog) and int(prog.get("skill_points")) <= 0:
			prog.set("skill_points", 1)
			if prog.has_signal(&"skill_points_changed"):
				prog.emit_signal(&"skill_points_changed", 1)
		if is_instance_valid(PromptManager):
			PromptManager.show_control_hint(&"skill_tree_tutorial", [
				{"action": &"toggle_skill_tree", "text": "Open Skill Tree to unlock a skill"},
			])


func _on_quest_updated(quest_id: StringName) -> void:
	if quest_id == &"main_opening_ambush":
		var qm := get_node_or_null("/root/QuestManager")
		if is_instance_valid(qm) and qm.has_method("get_objective_progress"):
			if int(qm.get_objective_progress(&"main_opening_ambush", &"talk_kidnot")) >= 1:
				_pop_ambush_music()


func _on_quest_completed(quest_id: StringName) -> void:
	if quest_id == &"main_opening_ambush":
		StoryFlags.set_flag(&"dungeon_portal_unlocked", true)
		_dissolve_portal_barrier()
		_pop_ambush_music()
		if is_instance_valid(PromptManager):
			PromptManager.hide_control_hint(&"tutorial_controls")
			PromptManager.hide_world_callout(&"kidnot_callout")
	elif quest_id == &"side_skill_points_intro":
		if is_instance_valid(PromptManager):
			PromptManager.hide_control_hint(&"skill_tree_tutorial")


func _push_ambush_music() -> void:
	var qm := get_node_or_null("/root/QuestManager")
	if not is_instance_valid(qm) or not qm.has_method("get_quest"):
		return
	var quest = qm.get_quest(&"main_opening_ambush")
	if quest == null:
		return
	var quest_bgm: StringName = quest.get("bgm_id") if quest.get("bgm_id") != null else &""
	if quest_bgm != &"" and is_instance_valid(AudioManager):
		AudioManager.push_music_override(&"opening_ambush", quest_bgm)


func _pop_ambush_music() -> void:
	if is_instance_valid(AudioManager):
		AudioManager.pop_music_override(&"opening_ambush")


func _on_portal_entered(target_zone_path: String, target_spawn_name: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	AudioManager.stop_music()
	zone_exit_requested.emit(target_zone_path, target_spawn_name)
