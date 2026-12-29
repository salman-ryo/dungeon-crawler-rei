extends Control
class_name AttributesTab
## Character Info, Core Attributes allocation, and Combat Stats tab for PlayerMenuUI.
## Uses aligned key/value rows, ellipsis clipping, and slim scrollable combat stats.

const PlayerScript = preload("res://entities/player/player.gd")
const ElementType = preload("res://combat/element_type.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const ScrollCueScript = preload("res://ui/common/scroll_cue.gd")

@onready var level_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/TopInfoRow/LevelLabel
@onready var next_lv_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/TopInfoRow/NextLvLabel
@onready var exp_bar: ProgressBar = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/ExpBar
@onready var vitals_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/VitalsLabel

@onready var ap_label: Label = $Body/LeftCol/AttrHeader/APLabel
@onready var attributes_box: VBoxContainer = $Body/LeftCol/AttrPanel/AttrMargin/AttributesBox

@onready var stats_header_row: HBoxContainer = $Body/RightCol/StatsHeaderRow
@onready var stats_scroll: ScrollContainer = $Body/RightCol/StatsPanel/StatsMargin/StatsScroll
@onready var stats_vbox: VBoxContainer = $Body/RightCol/StatsPanel/StatsMargin/StatsScroll/StatsVBox
@onready var gear_vbox: VBoxContainer = $Body/RightCol/GearPanel/GearMargin/GearVBox

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _equipment: PlayerEquipment = null
var _inventory: PlayerInventory = null
var _stats: StatsComponent = null
var _attr_rows: Dictionary = {}


func _ready() -> void:
	_build_attribute_rows()
	ScrollCueScript.attach_inline(stats_header_row, stats_scroll)


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_progression = _player.progression
	_equipment = _player.equipment
	_inventory = _player.inventory
	_stats = _player.stats

	if is_instance_valid(_progression):
		if not _progression.exp_changed.is_connected(_on_exp_changed):
			_progression.exp_changed.connect(_on_exp_changed)
		if not _progression.level_up.is_connected(_on_level_up):
			_progression.level_up.connect(_on_level_up)
		if not _progression.attribute_points_changed.is_connected(_on_points_changed):
			_progression.attribute_points_changed.connect(_on_points_changed)
		if not _progression.attributes_changed.is_connected(_on_data_changed):
			_progression.attributes_changed.connect(_on_data_changed)

	if is_instance_valid(_equipment) and not _equipment.equipment_changed.is_connected(_on_equipment_changed):
		_equipment.equipment_changed.connect(_on_equipment_changed)

	if is_instance_valid(_stats) and not _stats.stats_changed.is_connected(_on_data_changed):
		_stats.stats_changed.connect(_on_data_changed)
	if is_instance_valid(_inventory) and not _inventory.weight_changed.is_connected(_on_weight_changed):
		_inventory.weight_changed.connect(_on_weight_changed)

	if not _player.health_changed.is_connected(_on_vital_changed):
		_player.health_changed.connect(_on_vital_changed)
	if not _player.mana_changed.is_connected(_on_vital_changed):
		_player.mana_changed.connect(_on_vital_changed)

	refresh()


func on_tab_selected() -> void:
	call_deferred("focus_first")


func focus_first() -> void:
	var btns: Array[Control] = []
	for attr in PlayerProgression.Attribute.values():
		if _attr_rows.has(attr):
			var btn: Button = _attr_rows[attr]["button"] as Button
			if is_instance_valid(btn):
				btns.append(btn)
	UINav.focus_first(btns)


func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_info()
	_refresh_attributes()
	_refresh_combat_stats()
	_refresh_gear_summary()


func _build_attribute_rows() -> void:
	for child in attributes_box.get_children():
		child.queue_free()
	_attr_rows.clear()

	for attr in PlayerProgression.Attribute.values():
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 12)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(110, 0)
		name_lbl.add_theme_font_size_override("font_size", 24)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.99))
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_lbl)

		var hint_lbl := Label.new()
		hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint_lbl.add_theme_font_size_override("font_size", 20)
		hint_lbl.add_theme_color_override("font_color", Color(0.6, 0.66, 0.78))
		hint_lbl.text = PlayerProgression.get_attribute_hint(attr)
		hint_lbl.clip_text = true
		hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hint_lbl.tooltip_text = hint_lbl.text
		hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(hint_lbl)

		var add_btn := Button.new()
		add_btn.text = "+"
		add_btn.custom_minimum_size = Vector2(44, 36)
		add_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_btn.add_theme_font_size_override("font_size", 24)
		MenuThemeScript.apply_button_styles(
			add_btn,
			Color(0.16, 0.21, 0.29, 1.0),
			Color(0.55, 0.72, 0.45, 1.0),
			Color(0.22, 0.3, 0.36, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD,
			Color(0.12, 0.16, 0.22, 1.0),
			3,
			1,
			true
		)
		add_btn.pressed.connect(_on_add_attribute_pressed.bind(attr))
		row.add_child(add_btn)

		attributes_box.add_child(row)
		_attr_rows[attr] = {"name": name_lbl, "button": add_btn}

	var all_btns: Array[Control] = []
	for attr in PlayerProgression.Attribute.values():
		if _attr_rows.has(attr):
			all_btns.append(_attr_rows[attr]["button"] as Control)
	UINav.wire_vertical_list(all_btns, true)


func _refresh_info() -> void:
	if is_instance_valid(_progression):
		var exp_left: int = maxi(0, _progression.exp_to_next_level - _progression.current_exp)
		level_label.text = "Level %d" % _progression.level
		next_lv_label.text = "Next LV: %d EXP" % exp_left
		exp_bar.max_value = maxi(1, _progression.exp_to_next_level)
		exp_bar.value = _progression.current_exp
		exp_bar.tooltip_text = "EXP %d / %d" % [_progression.current_exp, _progression.exp_to_next_level]

	vitals_label.text = "HP: %d / %d    MP: %d / %d" % [
		_player.hp,
		_player.get_max_hp(),
		_player.mp,
		_player.get_max_mp(),
	]


func _refresh_attributes() -> void:
	if not is_instance_valid(_progression):
		return
	ap_label.text = "AP: %d" % _progression.attribute_points
	ap_label.add_theme_color_override(
		"font_color",
		MenuThemeScript.COLOR_ACCENT_GOLD if _progression.attribute_points > 0 else Color(0.62, 0.66, 0.76)
	)

	for attr in PlayerProgression.Attribute.values():
		if _attr_rows.has(attr):
			var entry: Dictionary = _attr_rows[attr]
			var lbl: Label = entry["name"] as Label
			var btn: Button = entry["button"] as Button
			lbl.text = "%s: %d" % [PlayerProgression.get_attribute_label(attr), _progression.get_attribute(attr)]
			btn.disabled = (_progression.attribute_points <= 0)


func _refresh_combat_stats() -> void:
	for child in stats_vbox.get_children():
		child.queue_free()
	if not is_instance_valid(_stats):
		return

	var crit_pct: int = int(roundf(_stats.get_crit_chance() * 100.0))
	_add_kv_row(stats_vbox, "Attack Damage", "%d" % _stats.get_attack_damage(), Color(0.95, 0.9, 0.75))
	_add_kv_row(stats_vbox, "Defense", "%d" % _stats.get_defense(), Color(0.78, 0.88, 0.98))
	_add_kv_row(stats_vbox, "Move Speed", "%d" % int(roundf(_stats.get_move_speed())), Color(0.75, 0.94, 0.82))
	_add_kv_row(stats_vbox, "Attack Speed", "%.2fx" % _stats.get_attack_speed(), Color(0.75, 0.94, 0.82))
	_add_kv_row(stats_vbox, "Crit Chance", "%d%%" % crit_pct, Color(1.0, 0.82, 0.45))
	_add_kv_row(stats_vbox, "Max HP / MP", "%d / %d" % [_player.get_max_hp(), _player.get_max_mp()], Color(0.88, 0.92, 0.96))

	if is_instance_valid(_inventory):
		var load_color := Color(1.0, 0.44, 0.44) if _inventory.is_overweight() else Color(0.78, 0.84, 0.94)
		_add_kv_row(stats_vbox, "Load", "%.1f / %.1f" % [_inventory.get_total_weight(), _inventory.get_max_weight()], load_color)

	for elem in ElementType.ELEMENTAL_ONLY:
		var dmg_val: int = _stats.get_elemental_damage(elem)
		var res_pct: int = int(roundf(_stats.get_elemental_resistance(elem) * 100.0))
		if dmg_val > 0 or res_pct != 0:
			_add_kv_row(
				stats_vbox,
				ElementType.get_short_tag(elem),
				"+%d DMG / %d%% RES" % [dmg_val, res_pct],
				Color(0.86, 0.82, 1.0)
			)


func _refresh_gear_summary() -> void:
	for child in gear_vbox.get_children():
		child.queue_free()
	if not is_instance_valid(_equipment):
		_add_kv_row(gear_vbox, "Gear", "No equipment data.", Color(0.65, 0.7, 0.8))
		return

	var wpn: ItemData = _equipment.get_equipped(ItemData.EquipSlot.WEAPON)
	var arm: ItemData = _equipment.get_equipped(ItemData.EquipSlot.ARMOR)
	var acc: ItemData = _equipment.get_equipped(ItemData.EquipSlot.ACCESSORY)

	_add_kv_row(gear_vbox, "Weapon", wpn.display_name if wpn != null else "Unarmed", _item_color(wpn))
	_add_kv_row(gear_vbox, "Armor", arm.display_name if arm != null else "None", _item_color(arm))
	_add_kv_row(gear_vbox, "Accessory", acc.display_name if acc != null else "None", _item_color(acc))


func _add_kv_row(parent: VBoxContainer, key_text: String, val_text: String, val_color: Color) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)

	var key_lbl := Label.new()
	key_lbl.text = key_text
	key_lbl.add_theme_font_size_override("font_size", 22)
	key_lbl.add_theme_color_override("font_color", Color(0.64, 0.69, 0.8))
	row.add_child(key_lbl)

	var val_lbl := Label.new()
	val_lbl.text = val_text
	val_lbl.tooltip_text = val_text
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.clip_text = true
	val_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	val_lbl.add_theme_font_size_override("font_size", 22)
	val_lbl.add_theme_color_override("font_color", val_color)
	row.add_child(val_lbl)

	parent.add_child(row)


func _item_color(item: ItemData) -> Color:
	if item == null:
		return Color(0.55, 0.6, 0.7)
	return item.get_display_color()


func _on_add_attribute_pressed(attr: PlayerProgression.Attribute) -> void:
	if is_instance_valid(_progression):
		_progression.allocate_attribute(attr)


func _on_exp_changed(_exp: int, _next_exp: int) -> void:
	if is_visible_in_tree():
		refresh()


func _on_level_up(_new_level: int, _sp_gained: int, _ap_gained: int) -> void:
	if is_visible_in_tree():
		refresh()


func _on_points_changed(_points: int) -> void:
	if is_visible_in_tree():
		refresh()


func _on_vital_changed(_current: int, _max_val: int) -> void:
	if is_visible_in_tree():
		refresh()


func _on_equipment_changed(_slot: ItemData.EquipSlot, _new_item: ItemData, _old_item: ItemData) -> void:
	if is_visible_in_tree():
		refresh()


func _on_data_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _on_weight_changed(_current_weight: float, _max_weight: float) -> void:
	if is_visible_in_tree():
		refresh()
