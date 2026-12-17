extends Node
## Development-only testing utilities (Invincibility, Heal, Level Up, Gold, Speed Boost).
## Automatically disabled in release builds (OS.is_debug_build() == false),
## and can also be disabled globally by setting DEV_MODE_ENABLED = false.

const DEV_MODE_ENABLED: bool = true

var invincible: bool = false
var speed_boost: bool = false
var _hud_visible: bool = false

var _canvas: CanvasLayer = null
var _label: Label = null


func is_dev_active() -> bool:
	return DEV_MODE_ENABLED and OS.is_debug_build()


func is_invincible() -> bool:
	return is_dev_active() and invincible


func get_speed_multiplier() -> float:
	return 2.0 if (is_dev_active() and speed_boost) else 1.0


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
		KEY_F3:
			_heal_player()
		KEY_F4:
			_level_up_player()
		KEY_F5:
			_add_gold(500)
		KEY_F6:
			speed_boost = not speed_boost
			_refresh_hud()
			print("[DEV] Speed Boost (2x): ", "ON" if speed_boost else "OFF")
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
	if "max_hp" in p and "hp" in p:
		p.hp = p.max_hp
		if p.has_signal("hp_changed"):
			p.hp_changed.emit(p.hp, p.max_hp)
	if "max_mp" in p and "mp" in p:
		p.mp = p.max_mp
		if p.has_signal("mp_changed"):
			p.mp_changed.emit(p.mp, p.max_mp)
	print("[DEV] Player healed to full HP/MP")


func _level_up_player() -> void:
	var p := _get_player()
	if not is_instance_valid(p) or not ("progression" in p) or not is_instance_valid(p.progression):
		return
	var prog = p.progression
	if prog.has_method("add_xp") and "xp_to_next" in prog:
		prog.add_xp(prog.xp_to_next)
		print("[DEV] Player leveled up!")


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
	_label.text = "[DEV] F1:God(%s) | F3:Heal | F4:Lvl+ | F5:+500g | F6:2xSpd(%s) | F12:Hide" % [
		"ON" if invincible else "OFF",
		"ON" if speed_boost else "OFF",
	]
