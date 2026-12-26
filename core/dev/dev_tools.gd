extends Node
## Development-only testing utilities (Invincibility, Heal, Level Up, Gold, Speed Boost).
## Automatically disabled in release builds (OS.is_debug_build() == false),
## and can also be disabled globally by setting DEV_MODE_ENABLED = false.

const DEV_MODE_ENABLED: bool = true

signal quest_gate_bypass_changed(enabled: bool)
signal attack_debug_lines_changed(enabled: bool)

var invincible: bool = false
var speed_boost: bool = false
var skip_quest_gates: bool = false
var show_attack_debug_lines: bool = false
var _hud_visible: bool = false

var _canvas: CanvasLayer = null
var _label: Label = null


func is_dev_active() -> bool:
	return DEV_MODE_ENABLED and OS.is_debug_build()


func is_invincible() -> bool:
	return is_dev_active() and invincible


func get_speed_multiplier() -> float:
	return 2.0 if (is_dev_active() and speed_boost) else 1.0


func should_bypass_quest_gates() -> bool:
	return is_dev_active() and skip_quest_gates


func should_skip_opening_tutorial() -> bool:
	return should_bypass_quest_gates()


func should_show_attack_debug_lines() -> bool:
	return is_dev_active() and show_attack_debug_lines


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_dev_active():
		return
	_build_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not is_dev_active():
		return
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	match key_ev.keycode:
		KEY_F1:
			invincible = not invincible
			_refresh_hud()
			print("[DEV] Invincible Mode: ", "ON" if invincible else "OFF")
		KEY_F2:
			skip_quest_gates = not skip_quest_gates
			_refresh_hud()
			quest_gate_bypass_changed.emit(skip_quest_gates)
			print("[DEV] Quest & Tutorial Gate Bypass: ", "ON" if skip_quest_gates else "OFF")
		KEY_F3:
			_heal_player()
		KEY_F4:
			if key_ev.shift_pressed:
				_level_up_player(5)
			else:
				_level_up_player(1)
		KEY_F5:
			_add_gold(500)
		KEY_F6:
			speed_boost = not speed_boost
			_refresh_hud()
			print("[DEV] Speed Boost (2x): ", "ON" if speed_boost else "OFF")
		KEY_F7:
			_level_up_player(5)
		KEY_F8:
			_add_skill_points(10)
		KEY_F9:
			show_attack_debug_lines = not show_attack_debug_lines
			_refresh_hud()
			attack_debug_lines_changed.emit(show_attack_debug_lines)
			print("[DEV] Enemy Attack Debug Lines: ", "ON" if show_attack_debug_lines else "OFF")
		KEY_F12:
			_hud_visible = not _hud_visible
			if is_instance_valid(_canvas):
				_canvas.visible = _hud_visible
			_refresh_hud()


func _get_player() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"player")


func _heal_player() -> void:
	var p := _get_player()
	if not is_instance_valid(p):
		return
	if p.has_method("restore_hp") and p.has_method("get_max_hp"):
		p.restore_hp(p.get_max_hp())
	if p.has_method("restore_mp") and p.has_method("get_max_mp"):
		p.restore_mp(p.get_max_mp())
	print("[DEV] Player healed to full HP/MP")


func _level_up_player(levels: int = 1) -> void:
	var p := _get_player()
	if not is_instance_valid(p) or not ("progression" in p) or not is_instance_valid(p.progression):
		return
	var prog = p.progression
	if not prog.has_method("gain_exp"):
		return
	var count: int = maxi(1, levels)
	for _i in range(count):
		var needed: int = maxi(1, int(prog.exp_to_next_level) - int(prog.current_exp))
		prog.gain_exp(needed)
	_refresh_hud()
	print("[DEV] Leveled up +%d -> LV %d (SP: %d, AP: %d)" % [count, int(prog.level), int(prog.skill_points), int(prog.attribute_points)])


func _add_skill_points(amount: int) -> void:
	var p := _get_player()
	if not is_instance_valid(p) or not ("progression" in p) or not is_instance_valid(p.progression):
		return
	var prog = p.progression
	if "skill_points" in prog:
		prog.skill_points += amount
		if prog.has_signal("skill_points_changed"):
			prog.skill_points_changed.emit(prog.skill_points)
		_refresh_hud()
		print("[DEV] Added +%d SP -> Total SP: %d" % [amount, int(prog.skill_points)])


func _add_gold(amount: int) -> void:
	var p := _get_player()
	if not is_instance_valid(p) or not ("progression" in p) or not is_instance_valid(p.progression):
		return
	var prog = p.progression
	if prog.has_method("add_gold"):
		prog.add_gold(amount)
		print("[DEV] Added +%d gold" % amount)


func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 100
	_canvas.visible = _hud_visible
	add_child(_canvas)

	_label = Label.new()
	_label.position = Vector2(6, 4)
	_label.add_theme_font_size_override("font_size", 7)
	_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35, 0.95))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label.add_theme_constant_override("outline_size", 2)
	_canvas.add_child(_label)
	_refresh_hud()


func _refresh_hud() -> void:
	if not is_instance_valid(_label):
		return
	var lv_info: String = ""
	var p := _get_player()
	if is_instance_valid(p) and "progression" in p and is_instance_valid(p.progression):
		lv_info = " | LV:%d SP:%d" % [int(p.progression.level), int(p.progression.skill_points)]
	_label.text = "[DEV] F1:God(%s) | F2:SkipTut/Qst(%s) | F3:Heal | F4:+1LV | F7:+5LV | F8:+10SP | F9:AtkLines(%s) | F5:+500g | F6:2xSpd(%s) | F12:Hide%s" % [
		"ON" if invincible else "OFF",
		"ON" if skip_quest_gates else "OFF",
		"ON" if show_attack_debug_lines else "OFF",
		"ON" if speed_boost else "OFF",
		lv_info,
	]
