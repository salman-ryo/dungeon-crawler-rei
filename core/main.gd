extends Node2D

const PlayerScript = preload("res://entities/player/player.gd")
const EnemyScript = preload("res://entities/enemies/enemy.gd")
const PlayerMenuUIScript = preload("res://ui/menus/player_menu_ui.gd")
const SkillHotbarScript = preload("res://ui/hud/skill_hotbar.gd")
const TransitionOverlayScript = preload("res://ui/overlays/transition_overlay.gd")
const DialogueUIScript = preload("res://ui/modals/dialogue_ui.gd")
const NPCIntroOverlayScript = preload("res://ui/overlays/npc_intro_overlay.gd")
const ShrineCinematicOverlayScript = preload("res://ui/overlays/shrine_cinematic_overlay.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const InventoryTabScene = preload("res://ui/tabs/inventory_tab.tscn")
const AttributesTabScene = preload("res://ui/tabs/attributes_tab.tscn")
const SkillTreeTabScene = preload("res://ui/tabs/skill_tree_tab.tscn")
const QuestsTabScene = preload("res://ui/tabs/quests_tab.tscn")
const QuestTrackerHUDScript = preload("res://ui/hud/quest_tracker_hud.gd")
const DungeonMinimapScript = preload("res://ui/hud/dungeon_minimap.gd")
const ZoneSelectUIScript = preload("res://ui/modals/zone_select_ui.gd")
const SettingsMenuUIScript = preload("res://ui/menus/settings_menu_ui.gd")
const StashUIScript = preload("res://ui/modals/stash_ui.gd")
const SaveLoadUIScript = preload("res://ui/menus/save_load_ui.gd")
const FishingUIScript = preload("res://ui/modals/fishing_ui.gd")
const HitComboHUDScript = preload("res://ui/hud/hit_combo_hud.gd")
const BookShortcutHUDScript = preload("res://ui/hud/book_shortcut_hud.gd")
const BookUIScript = preload("res://ui/modals/book_ui.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")
const EnemyBarManagerScript = preload("res://ui/hud/health_bars/enemy_bar_manager.gd")
const BossHealthHUDScript = preload("res://ui/hud/health_bars/boss_health_hud.gd")

@onready var world_viewport_container: SubViewportContainer = $WorldViewportContainer
@onready var world_viewport: SubViewport = $WorldViewportContainer/WorldViewport
@onready var zone_container: Node2D = $WorldViewportContainer/WorldViewport/WorldYSort/CurrentZone
@onready var player: PlayerScript = $WorldViewportContainer/WorldViewport/WorldYSort/Player
@onready var camera: Camera2D = $WorldViewportContainer/WorldViewport/Camera2D
@onready var hd_world_overlay: CanvasLayer = get_node_or_null("HDWorldOverlay") as CanvasLayer
@onready var win_label: Label = $UI/WinLabel
@onready var retry_button: Button = $UI/RetryButton
@onready var player_level_label: Label = $UI/PlayerLevelLabel
@onready var player_hp_bar: ProgressBar = $UI/PlayerHPBar
@onready var player_hp_label: Label = $UI/PlayerHPLabel
@onready var player_mp_bar: ProgressBar = $UI/PlayerMPBar
@onready var player_mp_label: Label = $UI/PlayerMPLabel
@onready var player_points_label: Label = $UI/PlayerPointsLabel
@onready var quest_tracker_hud: QuestTrackerHUDScript = get_node_or_null("UI/QuestTrackerHUD") as QuestTrackerHUDScript
@onready var dungeon_minimap: DungeonMinimapScript = get_node_or_null("UI/DungeonMinimap") as DungeonMinimapScript
@onready var zone_select_ui: ZoneSelectUIScript = get_node_or_null("UI/ZoneSelectUI") as ZoneSelectUIScript
@onready var settings_menu: SettingsMenuUIScript = get_node_or_null("UI/SettingsMenuUI") as SettingsMenuUIScript
@onready var stash_ui: StashUIScript = get_node_or_null("UI/StashUI") as StashUIScript
@onready var save_load_ui: SaveLoadUIScript = get_node_or_null("UI/SaveLoadUI") as SaveLoadUIScript
@onready var fishing_ui: FishingUIScript = get_node_or_null("UI/FishingUI") as FishingUIScript
@onready var hit_combo_hud: HitComboHUDScript = get_node_or_null("UI/HitComboHUD") as HitComboHUDScript
@onready var book_shortcut_hud: BookShortcutHUDScript = get_node_or_null("UI/BookShortcutHUD") as BookShortcutHUDScript
@onready var book_ui: BookUIScript = get_node_or_null("UI/BookUI") as BookUIScript
@onready var skill_hotbar: SkillHotbarScript = $UI/SkillHotbar
@onready var player_menu: PlayerMenuUIScript = $UI/PlayerMenuUI
@onready var dialogue_ui: DialogueUIScript = get_node_or_null("UI/DialogueUI") as DialogueUIScript
@onready var npc_intro_overlay: NPCIntroOverlayScript = get_node_or_null("UI/NPCIntroOverlay") as NPCIntroOverlayScript
@onready var shrine_cinematic_overlay: ShrineCinematicOverlayScript = get_node_or_null("UI/ShrineCinematicOverlay") as ShrineCinematicOverlayScript
@onready var iris_reveal: ColorRect = get_node_or_null("UI/IrisReveal") as ColorRect
@onready var transition_overlay: TransitionOverlayScript = get_node_or_null("TransitionOverlay") as TransitionOverlayScript

@export_file("*.tscn") var starting_zone_path: String = "res://world/village/village.tscn"
@export var camera_follow_speed: float = 10.0
@export var intro_hold_seconds: float = 0.25
@export var intro_expand_seconds: float = 0.7

var _current_zone: Node2D = null
var _match_ended: bool = false
var _intro_played: bool = false
var _intro_tween: Tween = null
var _camera_pos: Vector2 = Vector2.ZERO
var _camera_override_active: bool = false
var _camera_pan_tween: Tween = null
var _player_status_strip: HBoxContainer = null
var _fps_label: Label = null
var _fps_update_timer: float = 0.0


func _ready() -> void:
	$UI.visible = true
	if is_instance_valid(hd_world_overlay) and hd_world_overlay.get_node_or_null("EnemyBarManager") == null:
		var bar_mgr := EnemyBarManagerScript.new()
		bar_mgr.name = "EnemyBarManager"
		hd_world_overlay.add_child(bar_mgr)
	if $UI.get_node_or_null("BossHealthHUD") == null:
		var boss_hud := BossHealthHUDScript.new()
		boss_hud.name = "BossHealthHUD"
		$UI.add_child(boss_hud)
		$UI.move_child(boss_hud, skill_hotbar.get_index())
	win_label.visible = false
	retry_button.visible = false
	retry_button.pressed.connect(_on_retry_button_pressed)

	if is_instance_valid(player):
		player.health_changed.connect(_on_player_health_changed)
		player.mana_changed.connect(_on_player_mana_changed)
		player.died.connect(_on_player_died)
		_on_player_health_changed(player.hp, player.get_max_hp())
		_on_player_mana_changed(player.mp, player.get_max_mp())
		if is_instance_valid(player.progression):
			player.progression.exp_changed.connect(_on_player_exp_changed)
			player.progression.level_up.connect(_on_player_level_up)
			player.progression.skill_points_changed.connect(_on_player_points_changed)
			player.progression.attribute_points_changed.connect(_on_player_points_changed)
			_refresh_hud_progression()
		if is_instance_valid(player_menu):
			player_menu.register_tab(&"inventory", "Bag", InventoryTabScene.instantiate() as Control, &"toggle_inventory", "I")
			player_menu.register_tab(&"attributes", "Attributes", AttributesTabScene.instantiate() as Control, &"toggle_attributes", "C")
			player_menu.register_tab(&"skills", "Skills", SkillTreeTabScene.instantiate() as Control, &"toggle_skill_tree", "K")
			player_menu.register_tab(&"quests", "Quests", QuestsTabScene.instantiate() as Control, &"toggle_quests", "Q")
			player_menu.set_shortcut_blocker(_is_menu_shortcut_blocked)
			player_menu.bind_player(player)
			player_menu.visibility_toggled.connect(_on_player_menu_visibility_toggled)
			if player_menu.has_signal(&"book_requested"):
				player_menu.book_requested.connect(_on_book_shortcut_pressed)
		if is_instance_valid(book_ui):
			book_ui.set_shortcut_blocker(_is_book_shortcut_blocked)
			book_ui.visibility_toggled.connect(_on_book_ui_visibility_toggled)
		if is_instance_valid(book_shortcut_hud):
			book_shortcut_hud.pressed.connect(_on_book_shortcut_pressed)
		if is_instance_valid(skill_hotbar):
			skill_hotbar.bind_player(player)
		if is_instance_valid(dialogue_ui):
			dialogue_ui.bind_player(player)
			dialogue_ui.dialogue_started.connect(_on_dialogue_started)
			dialogue_ui.dialogue_finished.connect(_on_dialogue_finished)
		if is_instance_valid(npc_intro_overlay):
			npc_intro_overlay.bind_player(player)
		if is_instance_valid(shrine_cinematic_overlay):
			shrine_cinematic_overlay.bind_player(player)
		if is_instance_valid(zone_select_ui):
			zone_select_ui.bind_player(player)
		if is_instance_valid(stash_ui):
			stash_ui.bind_player(player)
			stash_ui.visibility_toggled.connect(_on_stash_ui_visibility_toggled)
		if is_instance_valid(fishing_ui):
			fishing_ui.bind_player(player)
			fishing_ui.visibility_toggled.connect(_on_fishing_ui_visibility_toggled)
		if is_instance_valid(hit_combo_hud):
			hit_combo_hud.bind_player(player)
		if is_instance_valid(player.status_effects):
			player.status_effects.status_applied.connect(_on_player_status_changed)
			player.status_effects.status_removed.connect(_on_player_status_removed)
		if is_instance_valid(player.consumables):
			player.consumables.buffs_changed.connect(_refresh_player_status_hud)
		if is_instance_valid(iris_reveal) and iris_reveal.material is ShaderMaterial:
			player.set_input_enabled(false)
			iris_reveal.visible = true
			(iris_reveal.material as ShaderMaterial).set_shader_parameter("radius", 0.06)

	if is_instance_valid(DungeonManager) and not DungeonManager.zone_unlocked.is_connected(_on_dungeon_zone_unlocked):
		DungeonManager.zone_unlocked.connect(_on_dungeon_zone_unlocked)

	if is_instance_valid(transition_overlay):
		transition_overlay.transition_started.connect(_on_transition_started)
		transition_overlay.transition_finished.connect(_on_transition_finished)

	if is_instance_valid(settings_menu):
		settings_menu.visibility_toggled.connect(_on_settings_menu_visibility_toggled)
		settings_menu.save_requested.connect(_on_save_requested)
		settings_menu.load_requested.connect(_on_load_requested)
	if is_instance_valid(save_load_ui):
		save_load_ui.closed.connect(_on_save_load_closed)
		save_load_ui.action_completed.connect(_on_save_load_completed)
	_setup_fps_counter()

	load_zone(starting_zone_path, "Default", false)


func _process(delta: float) -> void:
	if is_instance_valid(_fps_label) and _fps_label.visible:
		_fps_update_timer -= delta
		if _fps_update_timer <= 0.0:
			_fps_update_timer = 0.25
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _setup_fps_counter() -> void:
	_fps_label = Label.new()
	_fps_label.name = "FPSCounter"
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label.position = Vector2(20.0, 1036.0)
	_fps_label.add_theme_font_size_override("font_size", 20)
	_fps_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.65, 0.9))
	_fps_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_fps_label.add_theme_constant_override("outline_size", 4)
	_fps_label.text = "-- FPS"
	$UI.add_child(_fps_label)
	if is_instance_valid(SettingsManager):
		_fps_label.visible = bool(SettingsManager.get_value("performance", "show_fps", false))
		SettingsManager.settings_changed.connect(_on_global_setting_changed)
	else:
		_fps_label.visible = false


func _on_global_setting_changed(section: String, key: String, value: Variant) -> void:
	if section == "performance" and key == "show_fps" and is_instance_valid(_fps_label):
		_fps_label.visible = bool(value)
		_fps_update_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if is_instance_valid(player) and player.has_method("is_aiming_skill") and player.is_aiming_skill():
			return
		if is_instance_valid(settings_menu) and settings_menu.is_open():
			return
		if _is_menu_shortcut_blocked():
			return
		if is_instance_valid(player_menu) and player_menu.visible:
			return
		if is_instance_valid(settings_menu):
			settings_menu.open()
			get_viewport().set_input_as_handled()


func _is_menu_shortcut_blocked() -> bool:
	if _match_ended or (is_instance_valid(player) and player.is_dead()):
		return true
	if is_instance_valid(player) and player.has_method("is_aiming_skill") and player.is_aiming_skill():
		return true
	if is_instance_valid(PromptManager) and PromptManager.is_blocking_alert_open():
		return true
	if is_instance_valid(settings_menu) and settings_menu.is_open():
		return true
	if is_instance_valid(iris_reveal) and iris_reveal.visible:
		return true
	if is_instance_valid(transition_overlay) and transition_overlay.is_transitioning():
		return true
	if is_instance_valid(dialogue_ui) and dialogue_ui.is_open():
		return true
	if is_instance_valid(npc_intro_overlay) and npc_intro_overlay.is_open():
		return true
	if is_instance_valid(shrine_cinematic_overlay) and shrine_cinematic_overlay.is_open():
		return true
	if is_instance_valid(zone_select_ui) and zone_select_ui.is_open():
		return true
	if is_instance_valid(stash_ui) and stash_ui.is_open():
		return true
	if is_instance_valid(save_load_ui) and save_load_ui.visible:
		return true
	if is_instance_valid(fishing_ui) and fishing_ui.is_open():
		return true
	if is_instance_valid(book_ui) and book_ui.is_open():
		return true
	if is_instance_valid(DungeonManager) and DungeonManager.is_warping:
		return true
	return false


func _is_book_shortcut_blocked() -> bool:
	if _is_menu_shortcut_blocked():
		return true
	return false


func _physics_process(delta: float) -> void:
	if is_instance_valid(player) and is_instance_valid(camera):
		if _camera_override_active:
			camera.global_position = _camera_pos.round()
			return
		var weight: float = 1.0 - exp(-camera_follow_speed * delta)
		_camera_pos = _camera_pos.lerp(player.global_position, weight)
		if _camera_pos.distance_squared_to(player.global_position) < 0.04:
			_camera_pos = player.global_position
		camera.global_position = _camera_pos.round()


func pan_camera_to(target_pos: Vector2, duration: float = 0.65) -> void:
	if not is_instance_valid(camera):
		return
	_camera_override_active = true
	if _camera_pan_tween != null and _camera_pan_tween.is_valid():
		_camera_pan_tween.kill()
	var clamped_target: Vector2 = _clamp_camera_target_to_limits(target_pos)
	_camera_pan_tween = create_tween()
	_camera_pan_tween.tween_property(self, "_camera_pos", clamped_target, maxf(0.05, duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _camera_pan_tween.finished


func pan_camera_to_player(duration: float = 0.55) -> void:
	if is_instance_valid(player):
		await pan_camera_to(player.global_position, duration)
	_camera_override_active = false


func _clamp_camera_target_to_limits(target_pos: Vector2) -> Vector2:
	if not is_instance_valid(camera) or not camera.limit_enabled:
		return target_pos
	var vp_size: Vector2 = world_viewport.get_visible_rect().size if is_instance_valid(world_viewport) else Vector2(480.0, 270.0)
	var zoom_vec: Vector2 = camera.zoom if camera.zoom.x > 0.0 and camera.zoom.y > 0.0 else Vector2.ONE
	var half_w: float = (vp_size.x / zoom_vec.x) * 0.5
	var half_h: float = (vp_size.y / zoom_vec.y) * 0.5
	var min_x: float = float(camera.limit_left) + half_w
	var max_x: float = float(camera.limit_right) - half_w
	var min_y: float = float(camera.limit_top) + half_h
	var max_y: float = float(camera.limit_bottom) - half_h
	return Vector2(
		clampf(target_pos.x, minf(min_x, max_x), maxf(min_x, max_x)),
		clampf(target_pos.y, minf(min_y, max_y), maxf(min_y, max_y))
	)


func load_zone(zone_path: String, spawn_name: String = "Default", use_transition: bool = false) -> void:
	var using_overlay: bool = use_transition and is_instance_valid(transition_overlay)
	var warp_style: int = DungeonManager.pending_warp_style if (using_overlay and is_instance_valid(DungeonManager)) else 0
	var warp_uv: Vector2 = DungeonManager.pending_warp_screen_uv if is_instance_valid(DungeonManager) else Vector2(0.5, 0.5)
	if using_overlay:
		if is_instance_valid(player_menu) and player_menu.visible and player_menu.has_method("close"):
			player_menu.close()
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			await transition_overlay.warp_out(0.26, warp_uv, TeleportWarpVFX.get_style_color(warp_style), _get_zone_loading_label(zone_path))
		else:
			await transition_overlay.fade_out(0.24, _get_zone_loading_label(zone_path))

	if is_instance_valid(_current_zone):
		if _current_zone.get_parent() == zone_container:
			zone_container.remove_child(_current_zone)
		_current_zone.queue_free()
		_current_zone = null

	var packed_zone: PackedScene = null
	if using_overlay:
		packed_zone = await transition_overlay.load_scene_async(zone_path)
	else:
		packed_zone = load(zone_path) as PackedScene

	if packed_zone == null:
		push_error("Could not load zone: " + zone_path)
		if is_instance_valid(DungeonManager):
			DungeonManager.clear_warp_state()
		if using_overlay:
			await transition_overlay.fade_in(0.2)
		return

	_current_zone = packed_zone.instantiate() as Node2D
	if _current_zone == null:
		push_error("Zone root is not a Node2D: " + zone_path)
		if is_instance_valid(DungeonManager):
			DungeonManager.clear_warp_state()
		if using_overlay:
			await transition_overlay.fade_in(0.2)
		return

	if _current_zone.has_method("set_spawn_name"):
		_current_zone.set_spawn_name(spawn_name)
	if _current_zone.has_method("set_transition_overlay") and is_instance_valid(transition_overlay):
		_current_zone.set_transition_overlay(transition_overlay)

	if _current_zone.has_signal("room_ready"):
		_current_zone.connect("room_ready", _on_room_ready)
	if _current_zone.has_signal("zone_exit_requested"):
		_current_zone.connect("zone_exit_requested", _on_zone_exit_requested)

	zone_container.add_child(_current_zone)

	if using_overlay:
		if _current_zone.has_signal("room_ready"):
			await _current_zone.room_ready
		var tree: SceneTree = get_tree()
		if tree != null:
			await tree.physics_frame
			await tree.physics_frame
		if warp_style != TeleportWarpVFX.WarpStyle.NONE:
			var vfx_parent: Node = _current_zone if is_instance_valid(_current_zone) else zone_container
			await TeleportWarpVFX.run_arrival_sequence(get_tree(), player, transition_overlay, warp_style, warp_uv, vfx_parent, _get_zone_title(zone_path))
		else:
			await transition_overlay.fade_in(0.28, _get_zone_title(zone_path))


func _on_zone_exit_requested(target_zone_path: String, target_spawn_name: String = "Default") -> void:
	call_deferred("load_zone", target_zone_path, target_spawn_name, true)


func _on_transition_started() -> void:
	if is_instance_valid(player):
		player.set_input_enabled(false)


func _on_transition_finished() -> void:
	if is_instance_valid(DungeonManager) and DungeonManager.is_warping:
		return
	unlock_player_after_warp()


func unlock_player_after_warp() -> void:
	if _match_ended or not is_instance_valid(player) or player.is_dead():
		return
	if is_instance_valid(iris_reveal) and iris_reveal.visible:
		return
	if is_instance_valid(player_menu) and player_menu.visible:
		return
	if is_instance_valid(dialogue_ui) and dialogue_ui.is_open():
		return
	if is_instance_valid(zone_select_ui) and zone_select_ui.is_open():
		return
	if is_instance_valid(settings_menu) and settings_menu.is_open():
		return
	if is_instance_valid(stash_ui) and stash_ui.is_open():
		return
	if is_instance_valid(fishing_ui) and fishing_ui.is_open():
		return
	player.set_input_enabled(true)


func _get_zone_loading_label(zone_path: String) -> String:
	if zone_path.contains("procedural_dungeon") and DungeonManager.active_zone != null:
		if DungeonManager.current_floor >= 1:
			return "Entering %s (Floor %d)..." % [DungeonManager.active_zone.display_name, DungeonManager.current_floor]
		return "Entering %s..." % DungeonManager.active_zone.display_name
	if zone_path.contains("dungeon"):
		return "Entering Dungeon..."
	if zone_path.contains("village"):
		return "Returning to Village..."
	return "Loading..."


func _get_zone_title(zone_path: String) -> String:
	if zone_path.contains("procedural_dungeon"):
		if DungeonManager.active_zone != null:
			var subzone = DungeonManager.get_current_subzone()
			var area_label: String = subzone.label if subzone != null else "A"
			var zone_name: String = DungeonManager.active_zone.display_name.to_upper()
			if DungeonManager.current_floor >= 1:
				return "%s\nFloor %d – Area %s" % [zone_name, DungeonManager.current_floor, area_label]
			return "%s\nArea %s" % [zone_name, area_label]
		return DungeonManager.get_hud_title()
	if zone_path.contains("dungeon"):
		return "DUNGEON\nEntry Hall"
	if zone_path.contains("village"):
		return "Oakhaven Village"
	return ""


func _on_room_ready(floor_layer: TileMapLayer, spawn_position: Vector2) -> void:
	if is_instance_valid(player):
		player.global_position = spawn_position
		player.velocity = Vector2.ZERO
		player.force_update_transform()
		player.reset_physics_interpolation()
		if is_instance_valid(camera):
			_camera_pos = player.global_position
			camera.global_position = _camera_pos.round()
			camera.reset_physics_interpolation()

	_apply_camera_limits(floor_layer)
	_connect_room_enemies()
	if not _intro_played:
		_intro_played = true
		call_deferred("_play_intro_iris")


func _play_intro_iris() -> void:
	if not is_instance_valid(iris_reveal) or not (iris_reveal.material is ShaderMaterial):
		if is_instance_valid(player):
			player.set_input_enabled(true)
		return

	_update_iris_center()
	var mat: ShaderMaterial = iris_reveal.material as ShaderMaterial
	mat.set_shader_parameter("radius", 0.06)

	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()

	_intro_tween = create_tween()
	if intro_hold_seconds > 0.0:
		_intro_tween.tween_interval(intro_hold_seconds)
	_intro_tween.tween_method(_set_iris_radius, 0.06, 1.6, maxf(0.05, intro_expand_seconds)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_callback(_finish_intro_iris)


func _set_iris_radius(value: float) -> void:
	_update_iris_center()
	if is_instance_valid(iris_reveal) and iris_reveal.material is ShaderMaterial:
		(iris_reveal.material as ShaderMaterial).set_shader_parameter("radius", value)


func _update_iris_center() -> void:
	if not is_instance_valid(iris_reveal) or not (iris_reveal.material is ShaderMaterial):
		return
	var ui_vp_size: Vector2 = get_viewport_rect().size
	if ui_vp_size.x <= 0.0 or ui_vp_size.y <= 0.0:
		return
	var mat: ShaderMaterial = iris_reveal.material as ShaderMaterial
	mat.set_shader_parameter("aspect_ratio", ui_vp_size.x / ui_vp_size.y)
	if is_instance_valid(player) and is_instance_valid(world_viewport):
		var world_vp_size: Vector2 = world_viewport.get_visible_rect().size
		if world_vp_size.x > 0.0 and world_vp_size.y > 0.0:
			var screen_pos: Vector2 = player.get_global_transform_with_canvas().origin
			mat.set_shader_parameter("center_uv", Vector2(clampf(screen_pos.x / world_vp_size.x, 0.0, 1.0), clampf(screen_pos.y / world_vp_size.y, 0.0, 1.0)))


func get_world_viewport() -> SubViewport:
	return world_viewport


func get_hd_world_overlay() -> CanvasLayer:
	return hd_world_overlay


func world_to_hd_screen(world_pos: Vector2) -> Vector2:
	if not is_instance_valid(world_viewport):
		return world_pos
	var world_vp_size: Vector2 = world_viewport.get_visible_rect().size
	var ui_vp_size: Vector2 = get_viewport_rect().size
	if world_vp_size.x <= 0.0 or world_vp_size.y <= 0.0:
		return world_pos
	var canvas_pos: Vector2 = world_viewport.get_canvas_transform() * world_pos
	var uv: Vector2 = canvas_pos / world_vp_size
	return uv * ui_vp_size


func world_to_hd_uv(world_pos: Vector2) -> Vector2:
	if not is_instance_valid(world_viewport):
		return Vector2(0.5, 0.5)
	var world_vp_size: Vector2 = world_viewport.get_visible_rect().size
	if world_vp_size.x <= 0.0 or world_vp_size.y <= 0.0:
		return Vector2(0.5, 0.5)
	var canvas_pos: Vector2 = world_viewport.get_canvas_transform() * world_pos
	var uv: Vector2 = canvas_pos / world_vp_size
	return Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0))


func _finish_intro_iris() -> void:
	if is_instance_valid(iris_reveal):
		iris_reveal.visible = false
	if is_instance_valid(player):
		player.set_input_enabled(true)
	if is_instance_valid(transition_overlay):
		transition_overlay.show_location_banner("Oakhaven Village")
	if is_instance_valid(_current_zone) and _current_zone.has_method("on_intro_iris_finished"):
		_current_zone.call("on_intro_iris_finished")


func _connect_room_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		register_dynamic_enemy(enemy)


func register_dynamic_enemy(enemy: Node) -> void:
	if enemy is EnemyScript:
		var enemy_node: EnemyScript = enemy as EnemyScript
		if not enemy_node.get_meta(&"main_defeated_connected", false):
			enemy_node.set_meta(&"main_defeated_connected", true)
			enemy_node.defeated.connect(_on_enemy_defeated.bind(enemy_node.exp_reward))


func _apply_camera_limits(floor_layer: TileMapLayer) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(floor_layer) or floor_layer.tile_set == null:
		return

	var used_rect: Rect2i = floor_layer.get_used_rect()
	if used_rect.size == Vector2i.ZERO:
		return

	var parent_node: Node = floor_layer.get_parent()
	if parent_node != null:
		var wall_layer: TileMapLayer = parent_node.get_node_or_null("WallLayer") as TileMapLayer
		if is_instance_valid(wall_layer) and wall_layer != floor_layer:
			var wall_rect: Rect2i = wall_layer.get_used_rect()
			if wall_rect.size != Vector2i.ZERO:
				used_rect = used_rect.merge(wall_rect)

	var tile_size: Vector2 = Vector2(floor_layer.tile_set.tile_size)
	var top_left: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.position) - tile_size * 0.5)
	var bottom_right: Vector2 = floor_layer.to_global(floor_layer.map_to_local(used_rect.end - Vector2i.ONE) + tile_size * 0.5)

	var left_lim: float = minf(top_left.x, bottom_right.x)
	var right_lim: float = maxf(top_left.x, bottom_right.x)
	var top_lim: float = minf(top_left.y, bottom_right.y)
	var bottom_lim: float = maxf(top_left.y, bottom_right.y)

	var vp_size: Vector2 = world_viewport.get_visible_rect().size if is_instance_valid(world_viewport) else Vector2(480.0, 270.0)
	var zoom_vec: Vector2 = camera.zoom if camera.zoom.x > 0.0 and camera.zoom.y > 0.0 else Vector2.ONE
	var view_w: float = vp_size.x / zoom_vec.x
	var view_h: float = vp_size.y / zoom_vec.y

	if (right_lim - left_lim) < view_w:
		var cx: float = (left_lim + right_lim) * 0.5
		left_lim = cx - view_w * 0.5
		right_lim = cx + view_w * 0.5
	if (bottom_lim - top_lim) < view_h:
		var cy: float = (top_lim + bottom_lim) * 0.5
		top_lim = cy - view_h * 0.5
		bottom_lim = cy + view_h * 0.5

	camera.limit_enabled = true
	camera.limit_left = floori(left_lim)
	camera.limit_right = ceili(right_lim)
	camera.limit_top = floori(top_lim)
	camera.limit_bottom = ceili(bottom_lim)


func _on_dungeon_zone_unlocked(zone: Resource) -> void:
	if zone == null or not is_instance_valid(transition_overlay):
		return
	var z_name: String = String(zone.get("display_name"))
	var zid: String = String(zone.get("zone_id")).to_lower()
	var accent := Color(1.0, 0.85, 0.35, 1.0)
	if zid.contains("venom") or zid.contains("thicket") or zid.contains("poison"):
		accent = Color(0.38, 0.96, 0.52, 1.0)
	elif zid.contains("hell") or zid.contains("ember") or zid.contains("fire"):
		accent = Color(1.0, 0.45, 0.24, 1.0)
	elif zid.contains("ice") or zid.contains("frost"):
		accent = Color(0.45, 0.90, 1.0, 1.0)
	if transition_overlay.has_method("show_biome_unlock_banner"):
		transition_overlay.call("show_biome_unlock_banner", z_name, accent)


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = current_hp
	player_hp_label.text = "HP %d/%d" % [current_hp, max_hp]


func _on_player_mana_changed(current_mp: int, max_mp: int) -> void:
	player_mp_bar.max_value = maxi(1, max_mp)
	player_mp_bar.value = current_mp
	player_mp_label.text = "MP %d/%d" % [current_mp, max_mp]


func _on_player_exp_changed(_current_exp: int, _exp_to_next: int) -> void:
	_refresh_hud_progression()


func _on_player_level_up(_new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	_refresh_hud_progression()


func _on_player_points_changed(_points: int) -> void:
	_refresh_hud_progression()


func _refresh_hud_progression() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.progression):
		return
	var prog := player.progression
	player_level_label.text = "LV %d" % prog.level
	if prog.attribute_points > 0:
		player_points_label.text = "AP: %d  SP: %d" % [prog.attribute_points, prog.skill_points]
		player_points_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35, 1.0))
	elif prog.skill_points > 0:
		player_points_label.text = "SP: %d" % prog.skill_points
		player_points_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0, 1.0))
	else:
		player_points_label.text = "SP: %d" % prog.skill_points
		player_points_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.72, 1.0))


func _on_player_menu_visibility_toggled(is_open: bool) -> void:
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not is_open)


func _on_settings_menu_visibility_toggled(is_open: bool) -> void:
	if is_instance_valid(save_load_ui) and save_load_ui.visible:
		return
	get_tree().paused = is_open
	if is_instance_valid(AudioManager):
		AudioManager.set_music_paused(is_open)
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not is_open)


func _on_stash_ui_visibility_toggled(is_open: bool) -> void:
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not is_open)


func _on_fishing_ui_visibility_toggled(is_open: bool) -> void:
	if is_instance_valid(skill_hotbar):
		skill_hotbar.visible = not is_open
	if is_instance_valid(quest_tracker_hud):
		quest_tracker_hud.set_dialogue_hidden(is_open)
	if is_instance_valid(book_shortcut_hud):
		book_shortcut_hud.set_dialogue_hidden(is_open)
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not is_open)


func _on_book_shortcut_pressed() -> void:
	if is_instance_valid(book_ui) and not _is_book_shortcut_blocked():
		book_ui.open()


func _on_book_ui_visibility_toggled(is_open: bool) -> void:
	if is_open and is_instance_valid(player_menu) and player_menu.visible:
		player_menu.close()
	if not (is_instance_valid(settings_menu) and settings_menu.is_open()):
		get_tree().paused = is_open
	if is_instance_valid(skill_hotbar):
		skill_hotbar.visible = not is_open
	if is_instance_valid(quest_tracker_hud):
		quest_tracker_hud.set_dialogue_hidden(is_open)
	if is_instance_valid(dungeon_minimap):
		dungeon_minimap.set_dialogue_hidden(is_open)
	if is_instance_valid(book_shortcut_hud):
		book_shortcut_hud.set_dialogue_hidden(is_open)
	if is_instance_valid(player) and not player.is_dead() and not _match_ended:
		player.set_input_enabled(not is_open)


func _on_save_requested() -> void:
	if is_instance_valid(settings_menu):
		settings_menu.visible = false
	if is_instance_valid(save_load_ui):
		save_load_ui.open(SaveLoadUIScript.Mode.SAVE)


func _on_load_requested() -> void:
	if is_instance_valid(settings_menu):
		settings_menu.visible = false
	if is_instance_valid(save_load_ui):
		save_load_ui.open(SaveLoadUIScript.Mode.LOAD)


func _on_save_load_closed() -> void:
	if is_instance_valid(settings_menu):
		settings_menu.visible = true


func _on_save_load_completed(message: String, loaded_game: bool) -> void:
	if loaded_game:
		if is_instance_valid(DungeonManager):
			DungeonManager.clear_warp_state()
		if is_instance_valid(PromptManager):
			PromptManager.clear_all()
		_camera_override_active = false
		_match_ended = false
		win_label.visible = false
		retry_button.visible = false
		get_tree().paused = false
		if is_instance_valid(AudioManager):
			AudioManager.set_music_paused(false)
		if is_instance_valid(settings_menu):
			settings_menu.visible = false
		if is_instance_valid(book_ui) and book_ui.is_open():
			book_ui.close()
		if is_instance_valid(player) and player.has_method("revive"):
			player.revive()
		_refresh_hud_progression()
		load_zone(starting_zone_path, "Default", true)
		if is_instance_valid(transition_overlay):
			transition_overlay.show_location_banner(message)
	else:
		if is_instance_valid(settings_menu):
			settings_menu.visible = true
			settings_menu.show_toast(message)


func _on_player_died() -> void:
	if _match_ended:
		return
	_match_ended = true
	win_label.text = "You died!"
	win_label.modulate = Color(1.0, 0.35, 0.35, 1.0)
	win_label.visible = true
	retry_button.visible = true
	retry_button.grab_focus()


func _on_enemy_defeated(exp_reward: int = 0) -> void:
	if is_instance_valid(player) and exp_reward > 0:
		var mult: float = player.get_combo_exp_multiplier() if player.has_method("get_combo_exp_multiplier") else 1.0
		var final_exp: int = maxi(1, int(roundf(float(exp_reward) * mult)))
		player.gain_exp(final_exp)


func _on_retry_button_pressed() -> void:
	if is_instance_valid(DungeonManager):
		DungeonManager.clear_warp_state()
	if is_instance_valid(PromptManager):
		PromptManager.clear_all()
	if is_instance_valid(book_ui) and book_ui.is_open():
		book_ui.close()
	_camera_override_active = false
	get_tree().paused = false
	if is_instance_valid(AudioManager):
		AudioManager.set_music_paused(false)
	Engine.time_scale = 1.0

	var summary: Dictionary = {}
	if is_instance_valid(SaveManager) and SaveManager.has_run_snapshot() and is_instance_valid(player):
		summary = SaveManager.restore_run_snapshot(player)

	if is_instance_valid(DungeonManager) and DungeonManager.is_in_dungeon:
		DungeonManager.reset_run_state()

	_match_ended = false
	win_label.visible = false
	retry_button.visible = false

	if is_instance_valid(player) and player.has_method("revive"):
		player.revive()
	_refresh_hud_progression()

	load_zone(starting_zone_path, "Default", true)
	if bool(summary.get("restored", false)) and is_instance_valid(transition_overlay):
		var gold_lost: int = int(summary.get("gold_lost", 0))
		var lv_lost: int = int(summary.get("levels_lost", 0))
		var msg := "Run lost! Returned to Oakhaven"
		if gold_lost > 0 or lv_lost > 0:
			msg = "Run lost! (-%dG, -%d LV)  Chest items safe" % [gold_lost, lv_lost]
		transition_overlay.show_location_banner(msg)


func _on_player_status_changed(_type: StatusProcData.StatusType, _stacks: int, _dur: float) -> void:
	_refresh_player_status_hud()


func _on_player_status_removed(_type: StatusProcData.StatusType) -> void:
	_refresh_player_status_hud()


func _refresh_player_status_hud() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.status_effects):
		return
	if not is_instance_valid(_player_status_strip):
		_player_status_strip = HBoxContainer.new()
		_player_status_strip.name = "PlayerStatusStrip"
		_player_status_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_player_status_strip.add_theme_constant_override("separation", 3)
		_player_status_strip.position = Vector2(8.0, 56.0)
		$UI.add_child(_player_status_strip)

	for child in _player_status_strip.get_children():
		child.queue_free()

	for st in player.status_effects.get_active_types():
		var elem := StatusProcData.get_element_for_status(st)
		var lbl := Label.new()
		lbl.text = ElementType.get_short_tag(elem)
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", ElementType.get_color(elem))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
		lbl.add_theme_constant_override("outline_size", 2)
		_player_status_strip.add_child(lbl)

	if is_instance_valid(player.consumables):
		if player.consumables.has_active_regen():
			var r_lbl := Label.new()
			r_lbl.text = "REGEN"
			r_lbl.add_theme_font_size_override("font_size", 7)
			r_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
			r_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
			r_lbl.add_theme_constant_override("outline_size", 2)
			_player_status_strip.add_child(r_lbl)
		for buff in player.consumables.get_active_buffs():
			var b_lbl := Label.new()
			b_lbl.text = String(buff.get("label", "BUFF"))
			b_lbl.add_theme_font_size_override("font_size", 7)
			b_lbl.add_theme_color_override("font_color", buff.get("color", Color(1.0, 0.85, 0.4)) as Color)
			b_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
			b_lbl.add_theme_constant_override("outline_size", 2)
			_player_status_strip.add_child(b_lbl)


func _on_dialogue_started(_dialogue: Resource) -> void:
	if is_instance_valid(skill_hotbar):
		skill_hotbar.visible = false
	if is_instance_valid(quest_tracker_hud):
		quest_tracker_hud.set_dialogue_hidden(true)
	if is_instance_valid(dungeon_minimap):
		dungeon_minimap.set_dialogue_hidden(true)
	if is_instance_valid(book_shortcut_hud):
		book_shortcut_hud.set_dialogue_hidden(true)


func _on_dialogue_finished(_dialogue: Resource) -> void:
	if is_instance_valid(quest_tracker_hud):
		quest_tracker_hud.set_dialogue_hidden(false)
	if is_instance_valid(dungeon_minimap):
		dungeon_minimap.set_dialogue_hidden(false)
	if is_instance_valid(book_shortcut_hud):
		book_shortcut_hud.set_dialogue_hidden(false)
	if is_instance_valid(skill_hotbar):
		skill_hotbar.modulate.a = 0.0
		skill_hotbar.visible = true
		var tween := skill_hotbar.create_tween()
		tween.tween_property(skill_hotbar, "modulate:a", 1.0, 0.15)
