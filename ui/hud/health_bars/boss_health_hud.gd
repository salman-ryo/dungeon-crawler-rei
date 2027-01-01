extends Control
class_name BossHealthHUD
## Screen-anchored bottom-center Boss & Calamity Command Bar (positioned right above SkillHotbar).
## Displays Boss Name, Epithet, multi-phase HP bar with trailing damage chip, Arcuz-2-style
## thinner yellow Armor bar underneath, and active elemental status indicators.

const EnemyBarStyle = preload("res://ui/hud/health_bars/enemy_bar_style.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const PlayerMenuTheme = preload("res://ui/common/player_menu_theme.gd")

const TRAIL_HOLD_SEC: float = 0.24
const TRAIL_DRAIN_SPEED: float = 1.25

var _boss_ref: WeakRef = null
var _collective_ctrl: RefCounted = null
var _collective_room_ref: WeakRef = null
var _base_epithet: String = ""
var _base_epithet_color: Color = Color.WHITE
var _collective_max_gen: int = 0
var _collective_alive_count: int = 1
var _hp_ratio: float = 1.0
var _trail_ratio: float = 1.0
var _trail_hold_timer: float = 0.0
var _armor_ratio: float = 1.0
var _bar_width: float = 680.0
var _hp_height: float = 24.0
var _armor_height: float = 10.0
var _inner_pad: float = 6.0
var _flash_timer: float = 0.0
var _shake_timer: float = 0.0

var _panel_root: Control = null
var _title_label: Label = null
var _epithet_label: Label = null
var _hp_value_label: Label = null
var _status_strip: HBoxContainer = null
var _hp_frame: NinePatchRect = null
var _hp_trail: ColorRect = null
var _hp_fill: ColorRect = null
var _hp_hi: ColorRect = null
var _hp_flash: ColorRect = null
var _ticks_holder: Control = null
var _armor_frame: NinePatchRect = null
var _armor_fill: ColorRect = null
var _armor_hi: ColorRect = null
var _armor_icon: TextureRect = null


func _ready() -> void:
	add_to_group("boss_health_hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -360.0
	offset_right = 360.0
	offset_top = -222.0
	offset_bottom = -134.0
	visible = false
	modulate.a = 0.0
	set_process(false)
	_build_nodes()


static func get_hud(node: Node) -> BossHealthHUD:
	if not is_instance_valid(node) or node.get_tree() == null:
		return null
	return node.get_tree().get_first_node_in_group("boss_health_hud") as BossHealthHUD


func _build_nodes() -> void:
	_panel_root = Control.new()
	_panel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_root)

	var f := PlayerMenuTheme.get_font()

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f != null:
		_title_label.add_theme_font_override("font", f)
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.98))
	_title_label.add_theme_constant_override("outline_size", 5)
	_title_label.position = Vector2(20.0, 2.0)
	_title_label.size = Vector2(260.0, 28.0)
	_panel_root.add_child(_title_label)

	_epithet_label = Label.new()
	_epithet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f != null:
		_epithet_label.add_theme_font_override("font", f)
	_epithet_label.add_theme_font_size_override("font_size", 16)
	_epithet_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.96))
	_epithet_label.add_theme_constant_override("outline_size", 4)
	_epithet_label.position = Vector2(20.0, 26.0)
	_epithet_label.size = Vector2(360.0, 22.0)
	_panel_root.add_child(_epithet_label)

	_status_strip = HBoxContainer.new()
	_status_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_strip.alignment = BoxContainer.ALIGNMENT_END
	_status_strip.add_theme_constant_override("separation", 6)
	_status_strip.position = Vector2(380.0, 6.0)
	_status_strip.size = Vector2(180.0, 18.0)
	_panel_root.add_child(_status_strip)

	_hp_value_label = Label.new()
	_hp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if f != null:
		_hp_value_label.add_theme_font_override("font", f)
	_hp_value_label.add_theme_font_size_override("font_size", 18)
	_hp_value_label.add_theme_color_override("font_color", PlayerMenuTheme.COLOR_TEXT_PRIMARY)
	_hp_value_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.98))
	_hp_value_label.add_theme_constant_override("outline_size", 4)
	_hp_value_label.position = Vector2(540.0, 22.0)
	_hp_value_label.size = Vector2(160.0, 24.0)
	_panel_root.add_child(_hp_value_label)

	_hp_frame = NinePatchRect.new()
	_hp_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hp_frame.position = Vector2(20.0, 48.0)
	_panel_root.add_child(_hp_frame)

	_hp_trail = ColorRect.new()
	_hp_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_frame.add_child(_hp_trail)

	_hp_fill = ColorRect.new()
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_frame.add_child(_hp_fill)

	_hp_hi = ColorRect.new()
	_hp_hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_fill.add_child(_hp_hi)

	_hp_flash = ColorRect.new()
	_hp_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_hp_frame.add_child(_hp_flash)

	_ticks_holder = Control.new()
	_ticks_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_frame.add_child(_ticks_holder)

	_armor_frame = NinePatchRect.new()
	_armor_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_armor_frame.texture = EnemyBarStyle.get_texture(EnemyBarStyle.ART_DIR + "armor_frame.png")
	_armor_frame.patch_margin_left = 2
	_armor_frame.patch_margin_top = 2
	_armor_frame.patch_margin_right = 2
	_armor_frame.patch_margin_bottom = 2
	_armor_frame.position = Vector2(20.0, 76.0)
	_panel_root.add_child(_armor_frame)

	_armor_fill = ColorRect.new()
	_armor_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_frame.add_child(_armor_fill)

	_armor_hi = ColorRect.new()
	_armor_hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_fill.add_child(_armor_hi)

	_armor_icon = TextureRect.new()
	_armor_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_armor_icon.texture = EnemyBarStyle.get_texture(EnemyBarStyle.ART_DIR + "armor_shield_icon.png")
	_armor_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_armor_icon.size = Vector2(14.0, 14.0)
	_armor_icon.position = Vector2(2.0, 74.0)
	_panel_root.add_child(_armor_icon)


func register_boss(boss: Node) -> void:
	if not is_instance_valid(boss):
		return
	_disconnect_collective()
	_boss_ref = weakref(boss)
	var ctrl: RefCounted = boss.call("get_encounter_controller") as RefCounted if boss.has_method("get_encounter_controller") else null
	_collective_ctrl = ctrl
	_collective_max_gen = 0
	_collective_alive_count = 1
	var tier: EnemyBarStyle.Tier = EnemyBarStyle.resolve_tier(boss)
	if tier != EnemyBarStyle.Tier.BOSS_CALAMITY and tier != EnemyBarStyle.Tier.BOSS_WARDEN:
		tier = EnemyBarStyle.Tier.BOSS_CALAMITY if bool(boss.get("is_calamity")) else EnemyBarStyle.Tier.BOSS_WARDEN
	var elem: ElementType.Element = EnemyBarStyle.resolve_element(boss)
	var preset: Dictionary = EnemyBarStyle.get_preset(tier, elem)

	_bar_width = float(preset["width"])
	_hp_height = float(preset["hp_height"])
	_armor_height = float(preset["armor_height"])

	var frame_x: float = (size.x - _bar_width) * 0.5
	_hp_frame.texture = EnemyBarStyle.get_texture(String(preset["frame_path"]))
	var pm: int = int(preset["patch_margin"])
	_hp_frame.patch_margin_left = pm
	_hp_frame.patch_margin_top = pm
	_hp_frame.patch_margin_right = pm
	_hp_frame.patch_margin_bottom = pm
	_hp_frame.position = Vector2(frame_x, 48.0)
	_hp_frame.size = Vector2(_bar_width, _hp_height)

	var inner_w: float = maxf(8.0, _bar_width - _inner_pad * 2.0)
	var inner_h: float = maxf(6.0, _hp_height - _inner_pad * 2.0)
	for rect in [_hp_trail, _hp_fill, _hp_flash]:
		rect.position = Vector2(_inner_pad, _inner_pad)
		rect.size = Vector2(inner_w, inner_h)
	_hp_hi.position = Vector2.ZERO
	_hp_hi.size = Vector2(inner_w, maxf(3.0, floorf(inner_h * 0.35)))

	_hp_fill.color = preset["hp_fill"] as Color
	_hp_hi.color = preset["hp_hi"] as Color
	_hp_trail.color = preset["trail_color"] as Color
	_armor_fill.color = preset["armor_fill"] as Color
	_armor_hi.color = preset["armor_hi"] as Color

	_title_label.text = EnemyBarStyle.resolve_display_name(boss).to_upper()
	_title_label.add_theme_color_override("font_color", preset["title_color"] as Color)
	_title_label.position.x = frame_x

	var epi: String = str(boss.get("boss_epithet")).strip_edges()
	_base_epithet = epi
	_base_epithet_color = preset["epithet_color"] as Color
	_epithet_label.text = epi
	_epithet_label.visible = not epi.is_empty()
	_epithet_label.add_theme_color_override("font_color", _base_epithet_color)
	_epithet_label.position.x = frame_x

	_hp_value_label.position.x = frame_x + _bar_width - _hp_value_label.size.x
	_status_strip.position.x = frame_x + _bar_width - _status_strip.size.x - 170.0

	_armor_frame.position = Vector2(frame_x, 48.0 + _hp_height + 4.0)
	_armor_frame.size = Vector2(_bar_width, _armor_height)
	_armor_fill.position = Vector2(2.0, 2.0)
	_armor_fill.size = Vector2(maxf(4.0, _bar_width - 4.0), maxf(2.0, _armor_height - 4.0))
	_armor_hi.position = Vector2.ZERO
	_armor_hi.size = Vector2(_armor_fill.size.x, 2.0)
	_armor_icon.position = Vector2(frame_x - 18.0, _armor_frame.position.y - 2.0)

	var thresholds: Variant = boss.get("phase_thresholds")
	_rebuild_phase_ticks(thresholds, inner_w, inner_h)

	var cur_hp: int = int(ctrl.call("get_collective_current_hp")) if ctrl != null else int(boss.get("hp"))
	var m_hp: int = int(ctrl.get("COLLECTIVE_MAX_HP")) if ctrl != null else int(boss.get("max_hp"))
	var cur_arm: int = int(boss.get("armor"))
	var m_arm: int = int(boss.get("max_armor"))
	_hp_ratio = clampf(float(cur_hp) / float(maxi(1, m_hp)), 0.0, 1.0)
	_trail_ratio = _hp_ratio
	_armor_ratio = clampf(float(cur_arm) / float(maxi(1, m_arm)), 0.0, 1.0) if m_arm > 0 else 0.0
	_armor_frame.visible = m_arm > 0
	_armor_icon.visible = m_arm > 0 and cur_arm > 0
	_hp_value_label.text = "%d / %d" % [cur_hp, m_hp]
	_sync_widths()

	if ctrl != null:
		if ctrl.has_signal("collective_health_changed") and not ctrl.is_connected("collective_health_changed", _on_boss_health_changed):
			ctrl.connect("collective_health_changed", _on_boss_health_changed)
		if ctrl.has_signal("collective_armor_changed") and not ctrl.is_connected("collective_armor_changed", _on_collective_armor_changed):
			ctrl.connect("collective_armor_changed", _on_collective_armor_changed)
		if ctrl.has_signal("collective_armor_broken") and not ctrl.is_connected("collective_armor_broken", _on_boss_armor_broken):
			ctrl.connect("collective_armor_broken", _on_boss_armor_broken)
		if ctrl.has_signal("wave_changed") and not ctrl.is_connected("wave_changed", _on_collective_wave_changed):
			ctrl.connect("wave_changed", _on_collective_wave_changed)
		if ctrl.has_signal("encounter_cleared") and not ctrl.is_connected("encounter_cleared", _on_collective_encounter_cleared):
			ctrl.connect("encounter_cleared", _on_collective_encounter_cleared, CONNECT_ONE_SHOT)
		var room_node: Node = boss.get_parent()
		if is_instance_valid(room_node):
			_collective_room_ref = weakref(room_node)
			if not room_node.is_connected("tree_exited", _on_collective_room_exited):
				room_node.connect("tree_exited", _on_collective_room_exited, CONNECT_ONE_SHOT)
		_refresh_collective_epithet(cur_arm, m_arm)
	else:
		if boss.has_signal("health_changed") and not boss.is_connected("health_changed", _on_boss_health_changed):
			boss.connect("health_changed", _on_boss_health_changed)
		if boss.has_signal("armor_changed") and not boss.is_connected("armor_changed", _on_boss_armor_changed):
			boss.connect("armor_changed", _on_boss_armor_changed)
		if boss.has_signal("armor_broken") and not boss.is_connected("armor_broken", _on_boss_armor_broken):
			boss.connect("armor_broken", _on_boss_armor_broken)
		if boss.has_signal("defeated") and not boss.is_connected("defeated", _on_boss_defeated):
			boss.connect("defeated", _on_boss_defeated, CONNECT_ONE_SHOT)
		if not boss.is_connected("tree_exited", _on_boss_tree_exited):
			boss.connect("tree_exited", _on_boss_tree_exited, CONNECT_ONE_SHOT)

	var se: Variant = boss.get("status_effects")
	if is_instance_valid(se):
		if se.has_signal("status_applied") and not se.is_connected("status_applied", _on_boss_status_event):
			se.connect("status_applied", _on_boss_status_event)
		if se.has_signal("status_removed") and not se.is_connected("status_removed", _on_boss_status_remove_event):
			se.connect("status_removed", _on_boss_status_remove_event)
		_refresh_statuses()

	visible = true
	modulate.a = 0.0
	_panel_root.position = Vector2(0.0, 16.0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.32)
	tw.parallel().tween_property(_panel_root, "position:y", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _rebuild_phase_ticks(thresholds: Variant, inner_w: float, inner_h: float) -> void:
	for c in _ticks_holder.get_children():
		c.queue_free()
	if not (thresholds is PackedFloat32Array or thresholds is Array):
		return
	for t_var in thresholds:
		var t: float = clampf(float(t_var), 0.05, 0.95)
		var tick := ColorRect.new()
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.color = Color(0.05, 0.04, 0.07, 0.85)
		tick.position = Vector2(_inner_pad + roundf(inner_w * t) - 1.0, _inner_pad)
		tick.size = Vector2(3.0, inner_h)
		_ticks_holder.add_child(tick)


func _on_boss_health_changed(current_hp: int, max_hp: int) -> void:
	var next_ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	if next_ratio < _hp_ratio:
		_trail_hold_timer = TRAIL_HOLD_SEC
		_flash_timer = 0.08
		_hp_flash.color = Color(1.0, 1.0, 1.0, 0.55)
		set_process(true)
	elif next_ratio > _hp_ratio:
		_trail_ratio = maxf(_trail_ratio, next_ratio)
	_hp_ratio = next_ratio
	_hp_value_label.text = "%d / %d" % [current_hp, max_hp]
	_sync_widths()


func _on_boss_armor_changed(current_armor: int, max_armor: int) -> void:
	_armor_frame.visible = max_armor > 0
	_armor_icon.visible = max_armor > 0 and current_armor > 0
	_armor_ratio = clampf(float(current_armor) / float(maxi(1, max_armor)), 0.0, 1.0) if max_armor > 0 else 0.0
	_armor_frame.modulate = Color.WHITE if current_armor > 0 else Color(0.45, 0.42, 0.35, 0.55)
	_sync_widths()


func _on_boss_armor_broken() -> void:
	_flash_timer = 0.14
	_shake_timer = 0.20
	_hp_flash.color = Color(1.0, 0.90, 0.45, 0.85)
	set_process(true)


func _on_boss_status_event(_type: StatusProcData.StatusType, _stacks: int, _dur: float) -> void:
	_refresh_statuses()


func _on_boss_status_remove_event(_type: StatusProcData.StatusType) -> void:
	_refresh_statuses()


func _refresh_statuses() -> void:
	for c in _status_strip.get_children():
		c.queue_free()
	var boss := _boss_ref.get_ref() as Node if _boss_ref != null else null
	if not is_instance_valid(boss):
		return
	var se: Variant = boss.get("status_effects")
	if not is_instance_valid(se) or not se.has_method("get_active_types"):
		return
	var active: Array = se.call("get_active_types")
	for st in active:
		var pill := ColorRect.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.custom_minimum_size = Vector2(14.0, 14.0)
		pill.color = ElementType.get_color(StatusProcData.get_element_for_status(st as StatusProcData.StatusType))
		_status_strip.add_child(pill)


func _on_collective_armor_changed(current_armor: int, max_armor: int) -> void:
	if _collective_max_gen >= 1:
		_armor_frame.visible = false
		_armor_icon.visible = false
		return
	_on_boss_armor_changed(current_armor, max_armor)
	_refresh_collective_epithet(current_armor, max_armor)


func _on_collective_wave_changed(alive_count: int, max_gen: int) -> void:
	_collective_alive_count = alive_count
	_collective_max_gen = max_gen
	if max_gen >= 1:
		_armor_frame.visible = false
		_armor_icon.visible = false
		_status_strip.visible = false
	_refresh_collective_epithet(0 if max_gen >= 1 else int(roundf(_armor_ratio * 120.0)), 120)


func _refresh_collective_epithet(current_armor: int, _max_armor: int) -> void:
	if _collective_ctrl == null or _epithet_label == null:
		return
	if _collective_max_gen >= 1:
		_epithet_label.text = "%s  •  Splits Alive: %d" % [_base_epithet, _collective_alive_count]
		_epithet_label.add_theme_color_override("font_color", Color(0.62, 0.90, 1.0, 1.0))
	elif current_armor <= 0:
		_epithet_label.text = "%s  •  CORE EXPOSED!" % _base_epithet
		_epithet_label.add_theme_color_override("font_color", Color(1.0, 0.58, 1.0, 1.0))
	else:
		_epithet_label.text = "%s  •  Crystal Shell (Use Magic)" % _base_epithet
		_epithet_label.add_theme_color_override("font_color", _base_epithet_color)


func _on_collective_encounter_cleared(_final_slime: Node) -> void:
	_disconnect_collective()
	_on_boss_defeated()


func _on_collective_room_exited() -> void:
	_disconnect_collective()
	visible = false
	_boss_ref = null
	set_process(false)


func _disconnect_collective() -> void:
	if _collective_ctrl != null:
		if _collective_ctrl.is_connected("collective_health_changed", _on_boss_health_changed):
			_collective_ctrl.disconnect("collective_health_changed", _on_boss_health_changed)
		if _collective_ctrl.is_connected("collective_armor_changed", _on_collective_armor_changed):
			_collective_ctrl.disconnect("collective_armor_changed", _on_collective_armor_changed)
		if _collective_ctrl.is_connected("collective_armor_broken", _on_boss_armor_broken):
			_collective_ctrl.disconnect("collective_armor_broken", _on_boss_armor_broken)
		if _collective_ctrl.is_connected("wave_changed", _on_collective_wave_changed):
			_collective_ctrl.disconnect("wave_changed", _on_collective_wave_changed)
		if _collective_ctrl.is_connected("encounter_cleared", _on_collective_encounter_cleared):
			_collective_ctrl.disconnect("encounter_cleared", _on_collective_encounter_cleared)
	_collective_ctrl = null
	var room_node := _collective_room_ref.get_ref() as Node if _collective_room_ref != null else null
	if is_instance_valid(room_node) and room_node.is_connected("tree_exited", _on_collective_room_exited):
		room_node.disconnect("tree_exited", _on_collective_room_exited)
	_collective_room_ref = null
	if is_instance_valid(_status_strip):
		_status_strip.visible = true


func _on_boss_defeated() -> void:
	_hp_ratio = 0.0
	_sync_widths()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tw.tween_callback(func() -> void:
		visible = false
		_boss_ref = null
		set_process(false)
	)


func _on_boss_tree_exited() -> void:
	if visible and _hp_ratio > 0.0:
		visible = false
		_boss_ref = null
		set_process(false)


func _sync_widths() -> void:
	var inner_w: float = maxf(8.0, _bar_width - _inner_pad * 2.0)
	var hp_w: float = roundf(inner_w * _hp_ratio)
	var tr_w: float = maxf(hp_w, roundf(inner_w * _trail_ratio))
	_hp_fill.size.x = hp_w
	_hp_hi.size.x = hp_w
	_hp_trail.size.x = tr_w

	var arm_inner_w: float = maxf(4.0, _bar_width - 4.0)
	var arm_w: float = roundf(arm_inner_w * _armor_ratio)
	_armor_fill.size.x = arm_w
	_armor_hi.size.x = arm_w


func _process(delta: float) -> void:
	var busy: bool = false
	if _trail_ratio > _hp_ratio:
		busy = true
		if _trail_hold_timer > 0.0:
			_trail_hold_timer = maxf(0.0, _trail_hold_timer - delta)
		else:
			_trail_ratio = move_toward(_trail_ratio, _hp_ratio, TRAIL_DRAIN_SPEED * delta)
			_sync_widths()

	if _flash_timer > 0.0:
		busy = true
		_flash_timer = maxf(0.0, _flash_timer - delta)
		_hp_flash.color.a = clampf(_flash_timer / 0.14, 0.0, 1.0) * 0.75
		if _flash_timer <= 0.0:
			_hp_flash.color.a = 0.0

	if _shake_timer > 0.0:
		busy = true
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _shake_timer <= 0.0:
			_panel_root.position = Vector2.ZERO
		else:
			_panel_root.position = Vector2(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0))

	if not busy:
		set_process(false)
