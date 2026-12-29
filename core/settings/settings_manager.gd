extends Node
## Global autoload managing persistent user settings, audio buses, display/performance options,
## and live InputMap key rebinding. Saved to user://settings.cfg.

signal settings_changed(section: String, key: String, value: Variant)
signal controls_changed()

const SETTINGS_PATH: String = "user://settings.cfg"

const BASE_VIEWPORT_SIZE := Vector2i(480, 270)

const DEFAULTS: Dictionary = {
	"audio": {
		"master_volume": 1.0,
		"music_volume": 1.0,
		"sfx_volume": 1.0,
		"muted": false,
	},
	"display": {
		"display_mode": "windowed",
		"window_scale": 3,
		"vsync": true,
	},
	"gameplay": {
		"damage_numbers": true,
		"screen_shake": 1.0,
		"hitstop": true,
		"show_quest_tracker": true,
		"show_minimap": true,
		"dialogue_speed": "normal",
	},
	"performance": {
		"fps_cap": 0,
		"vfx_density": "high",
		"show_fps": false,
	},
}

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": &"move_up", "label": "Move Up", "category": "Movement", "description": "Walk upward"},
	{"action": &"move_down", "label": "Move Down", "category": "Movement", "description": "Walk downward"},
	{"action": &"move_left", "label": "Move Left", "category": "Movement", "description": "Walk left"},
	{"action": &"move_right", "label": "Move Right", "category": "Movement", "description": "Walk right"},
	{"action": &"jump", "label": "Jump", "category": "Movement", "description": "Jump to reach airborne enemies"},
	{"action": &"attack", "label": "Attack", "category": "Combat", "description": "Perform primary weapon attack"},
	{"action": &"skill_slot_1", "label": "Skill Slot 1", "category": "Combat", "description": "Cast equipped skill in slot 1"},
	{"action": &"skill_slot_2", "label": "Skill Slot 2", "category": "Combat", "description": "Cast equipped skill in slot 2"},
	{"action": &"skill_slot_3", "label": "Skill Slot 3", "category": "Combat", "description": "Cast equipped skill in slot 3"},
	{"action": &"skill_slot_4", "label": "Skill Slot 4", "category": "Combat", "description": "Cast equipped skill in slot 4"},
	{"action": &"quick_potion_1", "label": "Potion Slot 1", "category": "Combat", "description": "Drink consumable assigned to Quick-Slot 1"},
	{"action": &"quick_potion_2", "label": "Potion Slot 2", "category": "Combat", "description": "Drink consumable assigned to Quick-Slot 2"},
	{"action": &"interact", "label": "Interact", "category": "Interaction", "description": "Talk to NPCs, use portals & shrines, confirm choices"},
	{"action": &"toggle_inventory", "label": "Bag / Inventory", "category": "Menus", "description": "Open or close inventory & equipment"},
	{"action": &"toggle_attributes", "label": "Attributes", "category": "Menus", "description": "Open or close character stats & upgrades"},
	{"action": &"toggle_skill_tree", "label": "Skills", "category": "Menus", "description": "Open or close the skill tree"},
	{"action": &"toggle_quests", "label": "Quests", "category": "Menus", "description": "Open or close the quest journal"},
	{"action": &"toggle_book", "label": "Compendium Book", "category": "Menus", "description": "Open or close the Adventurer's Compendium"},
]

var _data: Dictionary = {}
var _default_bindings: Dictionary = {}
var _base_ui_bindings: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_strip_space_from_ui_accept()
	_ensure_ui_actions()
	_snapshot_base_ui_bindings()
	_snapshot_default_bindings()
	_reset_data_to_defaults()
	load_settings()
	sync_ui_navigation_bindings()
	apply_all_settings()


func _strip_space_from_ui_accept() -> void:
	for action_name in [&"ui_accept", &"ui_select"]:
		if not InputMap.has_action(action_name):
			continue
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var kev := ev as InputEventKey
				if kev.keycode == KEY_SPACE or kev.physical_keycode == KEY_SPACE:
					InputMap.action_erase_event(action_name, ev)


func _reset_data_to_defaults() -> void:
	_data.clear()
	for section in DEFAULTS.keys():
		_data[section] = (DEFAULTS[section] as Dictionary).duplicate(true)


func _snapshot_default_bindings() -> void:
	_default_bindings.clear()
	for entry in REBINDABLE_ACTIONS:
		var action: StringName = entry["action"]
		if not InputMap.has_action(action):
			continue
		var copied_events: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey or ev is InputEventMouseButton:
				copied_events.append(ev.duplicate())
		_default_bindings[action] = copied_events


func get_value(section: String, key: String, fallback: Variant = null) -> Variant:
	if _data.has(section) and (_data[section] as Dictionary).has(key):
		return (_data[section] as Dictionary)[key]
	if DEFAULTS.has(section) and (DEFAULTS[section] as Dictionary).has(key):
		return (DEFAULTS[section] as Dictionary)[key]
	return fallback


func set_value(section: String, key: String, value: Variant, auto_save: bool = true) -> void:
	if not _data.has(section):
		_data[section] = {}
	var section_dict: Dictionary = _data[section]
	if section_dict.has(key) and section_dict[key] == value:
		return
	section_dict[key] = value
	_apply_setting(section, key, value)
	settings_changed.emit(section, key, value)
	if auto_save:
		save_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(SETTINGS_PATH)
	if err != OK:
		return

	for section in DEFAULTS.keys():
		var defaults_dict: Dictionary = DEFAULTS[section]
		for key in defaults_dict.keys():
			if cfg.has_section_key(section, key):
				(_data[section] as Dictionary)[key] = cfg.get_value(section, key, defaults_dict[key])

	if cfg.has_section("controls"):
		var migrated_interact: bool = false
		var has_custom_jump: bool = cfg.has_section_key("controls", "jump")
		for entry in REBINDABLE_ACTIONS:
			var action: StringName = entry["action"]
			var cfg_key: String = String(action)
			if not cfg.has_section_key("controls", cfg_key):
				continue
			var raw_list: Variant = cfg.get_value("controls", cfg_key, null)
			if raw_list is Array:
				var restored: Array[InputEvent] = []
				for raw_item in raw_list:
					if raw_item is Dictionary:
						var ev := _deserialize_event(raw_item as Dictionary)
						if ev != null:
							if action == &"interact" and not has_custom_jump and ev is InputEventKey:
								var kev := ev as InputEventKey
								if kev.keycode == KEY_SPACE or kev.physical_keycode == KEY_SPACE:
									migrated_interact = true
									continue
							restored.append(ev)
				if not restored.is_empty():
					_replace_action_events(action, restored)
		if migrated_interact:
			call_deferred("save_settings")
	sync_ui_navigation_bindings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in _data.keys():
		var section_dict: Dictionary = _data[section]
		for key in section_dict.keys():
			cfg.set_value(section, key, section_dict[key])

	for entry in REBINDABLE_ACTIONS:
		var action: StringName = entry["action"]
		if not InputMap.has_action(action):
			continue
		var serialized: Array[Dictionary] = []
		for ev in InputMap.action_get_events(action):
			var d := _serialize_event(ev)
			if not d.is_empty():
				serialized.append(d)
		cfg.set_value("controls", String(action), serialized)

	var err: int = cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("SettingsManager: failed to save settings to '%s' (err=%d)" % [SETTINGS_PATH, err])


func apply_all_settings() -> void:
	_apply_audio()
	_apply_display_mode()
	_apply_vsync()
	_apply_fps_cap()


func reset_section(section: String, auto_save: bool = true) -> void:
	if section == "controls":
		reset_controls(auto_save)
		return
	if not DEFAULTS.has(section):
		return
	var defaults_dict: Dictionary = DEFAULTS[section]
	_data[section] = defaults_dict.duplicate(true)
	for key in defaults_dict.keys():
		_apply_setting(section, key, defaults_dict[key])
		settings_changed.emit(section, key, defaults_dict[key])
	if auto_save:
		save_settings()


func reset_all(auto_save: bool = true) -> void:
	for section in DEFAULTS.keys():
		reset_section(section, false)
	reset_controls(false)
	if auto_save:
		save_settings()


func _apply_setting(section: String, key: String, _value: Variant) -> void:
	match section:
		"audio":
			_apply_audio()
		"display":
			if key == "vsync":
				_apply_vsync()
			else:
				_apply_display_mode()
		"performance":
			if key == "fps_cap":
				_apply_fps_cap()


func _apply_audio() -> void:
	var muted: bool = bool(get_value("audio", "muted", false))
	var master_vol: float = clampf(float(get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	var music_vol: float = clampf(float(get_value("audio", "music_volume", 1.0)), 0.0, 1.0)
	var sfx_vol: float = clampf(float(get_value("audio", "sfx_volume", 1.0)), 0.0, 1.0)

	_set_bus_volume(&"Master", master_vol, muted)
	_set_bus_volume(&"Music", music_vol, false)
	_set_bus_volume(&"SFX", sfx_vol, false)


func _set_bus_volume(bus_name: StringName, linear_volume: float, force_mute: bool) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var should_mute: bool = force_mute or linear_volume <= 0.0001
	AudioServer.set_bus_mute(idx, should_mute)
	if should_mute:
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear_volume))


func _apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: String = String(get_value("display", "display_mode", "windowed"))
	match mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var scale: int = clampi(int(get_value("display", "window_scale", 2)), 1, 4)
			var target_size := BASE_VIEWPORT_SIZE * scale
			DisplayServer.window_set_size(target_size)
			var screen_rect := DisplayServer.screen_get_usable_rect()
			if screen_rect.size.x > target_size.x and screen_rect.size.y > target_size.y:
				var centered := Vector2i(
					screen_rect.position.x + floori((screen_rect.size.x - target_size.x) * 0.5),
					screen_rect.position.y + floori((screen_rect.size.y - target_size.y) * 0.5)
				)
				DisplayServer.window_set_position(centered)


func _apply_vsync() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var enabled: bool = bool(get_value("display", "vsync", true))
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)


func _apply_fps_cap() -> void:
	var cap: int = maxi(0, int(get_value("performance", "fps_cap", 0)))
	Engine.max_fps = cap


func get_rebindable_actions() -> Array[Dictionary]:
	return REBINDABLE_ACTIONS


func get_action_events(action: StringName) -> Array[InputEvent]:
	var result: Array[InputEvent] = []
	if not InputMap.has_action(action):
		return result
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			result.append(ev)
	return result


func find_conflicting_action(new_event: InputEvent, exclude_action: StringName) -> StringName:
	if new_event == null:
		return &""
	for entry in REBINDABLE_ACTIONS:
		var action: StringName = entry["action"]
		if action == exclude_action or not InputMap.has_action(action):
			continue
		for existing in InputMap.action_get_events(action):
			if _events_match(existing, new_event):
				return action
	return &""


func set_action_binding(action: StringName, new_event: InputEvent, slot_index: int = 0, auto_save: bool = true) -> void:
	if not InputMap.has_action(action) or new_event == null:
		return
	var events := get_action_events(action)
	var clean_event := new_event.duplicate()
	if clean_event is InputEventKey:
		var k := clean_event as InputEventKey
		k.pressed = false
		k.echo = false
	elif clean_event is InputEventMouseButton:
		var m := clean_event as InputEventMouseButton
		m.pressed = false
		m.double_click = false

	if slot_index >= 0 and slot_index < events.size():
		events[slot_index] = clean_event
	else:
		events.append(clean_event)

	_replace_action_events(action, events)
	sync_ui_navigation_bindings()
	controls_changed.emit()
	if auto_save:
		save_settings()


func clear_and_set_action_binding(action: StringName, new_event: InputEvent, auto_save: bool = true) -> void:
	if not InputMap.has_action(action) or new_event == null:
		return
	var clean_event := new_event.duplicate()
	if clean_event is InputEventKey:
		var k := clean_event as InputEventKey
		k.pressed = false
		k.echo = false
	elif clean_event is InputEventMouseButton:
		var m := clean_event as InputEventMouseButton
		m.pressed = false
		m.double_click = false
	_replace_action_events(action, [clean_event])
	sync_ui_navigation_bindings()
	controls_changed.emit()
	if auto_save:
		save_settings()


func swap_or_steal_binding(target_action: StringName, new_event: InputEvent, slot_index: int = 0, auto_save: bool = true) -> void:
	var conflict_action := find_conflicting_action(new_event, target_action)
	if conflict_action != &"":
		var conflict_events := get_action_events(conflict_action)
		var remaining: Array[InputEvent] = []
		for ev in conflict_events:
			if not _events_match(ev, new_event):
				remaining.append(ev)
		var old_target_events := get_action_events(target_action)
		if remaining.is_empty() and slot_index >= 0 and slot_index < old_target_events.size():
			remaining.append(old_target_events[slot_index].duplicate())
		_replace_action_events(conflict_action, remaining)
	set_action_binding(target_action, new_event, slot_index, auto_save)


func reset_controls(auto_save: bool = true) -> void:
	for action in _default_bindings.keys():
		var defaults_list: Array = _default_bindings[action]
		var restored: Array[InputEvent] = []
		for ev in defaults_list:
			if ev is InputEvent:
				restored.append((ev as InputEvent).duplicate())
		_replace_action_events(action as StringName, restored)
	sync_ui_navigation_bindings()
	controls_changed.emit()
	if auto_save:
		save_settings()


func _ensure_ui_actions() -> void:
	var custom_ui_actions: Dictionary = {
		&"ui_tab_prev": [KEY_BRACKETLEFT, KEY_PAGEUP],
		&"ui_tab_next": [KEY_BRACKETRIGHT, KEY_PAGEDOWN],
		&"ui_secondary": [KEY_E],
		&"ui_drop": [KEY_DELETE, KEY_BACKSPACE],
	}
	for action_name in custom_ui_actions.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, 0.2)
		if InputMap.action_get_events(action_name).is_empty():
			var keys: Array = custom_ui_actions[action_name]
			for key_code in keys:
				var kev := InputEventKey.new()
				kev.physical_keycode = key_code as Key
				InputMap.action_add_event(action_name, kev)


func _snapshot_base_ui_bindings() -> void:
	_base_ui_bindings.clear()
	for ui_action in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]:
		if not InputMap.has_action(ui_action):
			continue
		var copied: Array[InputEvent] = []
		for ev in InputMap.action_get_events(ui_action):
			if ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				copied.append(ev.duplicate())
		_base_ui_bindings[ui_action] = copied


func sync_ui_navigation_bindings() -> void:
	var pairs: Array[Array] = [
		[&"ui_up", &"move_up"],
		[&"ui_down", &"move_down"],
		[&"ui_left", &"move_left"],
		[&"ui_right", &"move_right"],
		[&"ui_accept", &"interact"],
	]
	for pair in pairs:
		var ui_action: StringName = pair[0]
		var game_action: StringName = pair[1]
		if not InputMap.has_action(ui_action):
			continue
		var merged: Array[InputEvent] = []
		var base_list: Array = _base_ui_bindings.get(ui_action, [])
		for ev in base_list:
			if ev is InputEvent:
				merged.append((ev as InputEvent).duplicate())
		if InputMap.has_action(game_action):
			for ev in InputMap.action_get_events(game_action):
				if not (ev is InputEventKey):
					continue
				var dup := ev.duplicate()
				var already_present := false
				for existing in merged:
					if _events_match(existing, dup):
						already_present = true
						break
				if not already_present:
					merged.append(dup)
		_replace_action_events(ui_action, merged)


func get_action_key_label(action: StringName, fallback: String = "?") -> String:
	var events := get_action_events(action)
	if events.is_empty():
		return fallback
	return format_event(events[0])


func get_action_label(action: StringName) -> String:
	for entry in REBINDABLE_ACTIONS:
		if entry["action"] == action:
			return String(entry["label"])
	return String(action)


func format_event(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key_ev := ev as InputEventKey
		var text: String = key_ev.as_text_physical_keycode()
		if text.is_empty() and key_ev.keycode != KEY_NONE:
			text = OS.get_keycode_string(key_ev.keycode)
		return text if not text.is_empty() else "Key"
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				return "Left Click"
			MOUSE_BUTTON_RIGHT:
				return "Right Click"
			MOUSE_BUTTON_MIDDLE:
				return "Middle Click"
			MOUSE_BUTTON_WHEEL_UP:
				return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "Wheel Down"
			_:
				return "Mouse %d" % mb.button_index
	return ev.as_text()


func format_action_bindings(action: StringName) -> String:
	var events := get_action_events(action)
	if events.is_empty():
		return "Unbound"
	var parts: PackedStringArray = []
	for ev in events:
		parts.append(format_event(ev))
	return " / ".join(parts)


func _replace_action_events(action: StringName, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	for ev in events:
		if ev != null:
			InputMap.action_add_event(action, ev)


func _events_match(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := a as InputEventKey
		var kb := b as InputEventKey
		var code_a: int = ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var code_b: int = kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return code_a != KEY_NONE and code_a == code_b
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


func _serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		return {
			"type": "key",
			"physical_keycode": int(k.physical_keycode),
			"keycode": int(k.keycode),
		}
	if ev is InputEventMouseButton:
		var m := ev as InputEventMouseButton
		return {
			"type": "mouse",
			"button_index": int(m.button_index),
		}
	return {}


func _deserialize_event(data: Dictionary) -> InputEvent:
	var ev_type: String = String(data.get("type", ""))
	if ev_type == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(data.get("physical_keycode", 0)) as Key
		k.keycode = int(data.get("keycode", 0)) as Key
		if k.physical_keycode == KEY_NONE and k.keycode == KEY_NONE:
			return null
		return k
	if ev_type == "mouse":
		var btn_idx: int = int(data.get("button_index", 0))
		if btn_idx <= 0:
			return null
		var m := InputEventMouseButton.new()
		m.button_index = btn_idx as MouseButton
		return m
	return null
