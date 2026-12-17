extends Control
class_name AttributesTab
## Character Info, Core Attributes allocation, and Combat Stats tab for PlayerMenuUI.

const PlayerScript = preload("res://scripts/player/player.gd")
const ElementType = preload("res://scripts/combat/element_type.gd")

@onready var level_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/TopInfoRow/LevelLabel
@onready var next_lv_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/TopInfoRow/NextLvLabel
@onready var exp_bar: ProgressBar = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/ExpBar
@onready var vitals_label: Label = $Body/LeftCol/InfoPanel/InfoMargin/InfoVBox/VitalsLabel

@onready var ap_label: Label = $Body/LeftCol/AttrHeader/APLabel
@onready var attributes_box: VBoxContainer = $Body/LeftCol/AttributesBox

@onready var combat_stats_label: Label = $Body/RightCol/StatsPanel/StatsMargin/StatsScroll/StatsVBox/CombatStatsLabel
@onready var gear_summary_label: Label = $Body/RightCol/GearPanel/GearMargin/GearVBox/GearSummaryLabel

var _player: PlayerScript = null
var _progression: PlayerProgression = null
var _equipment: PlayerEquipment = null
var _inventory: PlayerInventory = null
var _stats: StatsComponent = null
var _attr_rows: Dictionary = {}


func _ready() -> void:
	_build_attribute_rows()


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
		row.add_theme_constant_override("separation", 4)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(54, 0)
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
		row.add_child(name_lbl)

		var hint_lbl := Label.new()
		hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint_lbl.add_theme_font_size_override("font_size", 7)
		hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		hint_lbl.text = PlayerProgression.get_attribute_hint(attr)
		row.add_child(hint_lbl)

		var add_btn := Button.new()
		add_btn.text = "+"
		add_btn.focus_mode = Control.FOCUS_NONE
		add_btn.custom_minimum_size = Vector2(22, 16)
		add_btn.add_theme_font_size_override("font_size", 9)
		add_btn.pressed.connect(_on_add_attribute_pressed.bind(attr))
		row.add_child(add_btn)

		attributes_box.add_child(row)
		_attr_rows[attr] = {"name": name_lbl, "button": add_btn}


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
		Color(1.0, 0.88, 0.35) if _progression.attribute_points > 0 else Color(0.75, 0.75, 0.78)
	)

	for attr in PlayerProgression.Attribute.values():
		if _attr_rows.has(attr):
			var entry: Dictionary = _attr_rows[attr]
			var lbl: Label = entry["name"] as Label
			var btn: Button = entry["button"] as Button
			lbl.text = "%s: %d" % [PlayerProgression.get_attribute_label(attr), _progression.get_attribute(attr)]
			btn.disabled = (_progression.attribute_points <= 0)


func _refresh_combat_stats() -> void:
	if not is_instance_valid(_stats):
		combat_stats_label.text = ""
		return
	var crit_pct: int = int(roundf(_stats.get_crit_chance() * 100.0))
	var elem_parts: Array[String] = []
	for elem in ElementType.ELEMENTAL_ONLY:
		var dmg_val: int = _stats.get_elemental_damage(elem)
		var res_pct: int = int(roundf(_stats.get_elemental_resistance(elem) * 100.0))
		if dmg_val > 0 or res_pct != 0:
			elem_parts.append("%s: +%d DMG / %d%% RES" % [ElementType.get_short_tag(elem), dmg_val, res_pct])
	var elem_line: String = ("\n" + "\n".join(elem_parts)) if not elem_parts.is_empty() else ""
	var load_line: String = ""
	if is_instance_valid(_inventory):
		load_line = "\nLoad:           %.1f / %.1f" % [_inventory.get_total_weight(), _inventory.get_max_weight()]
	combat_stats_label.text = (
		"Attack Damage:  %d\n" +
		"Defense:        %d\n" +
		"Move Speed:     %d\n" +
		"Attack Speed:   %.2fx\n" +
		"Crit Chance:    %d%%\n" +
		"Max HP / MP:    %d / %d" +
		"%s%s"
	) % [
		_stats.get_attack_damage(),
		_stats.get_defense(),
		int(roundf(_stats.get_move_speed())),
		_stats.get_attack_speed(),
		crit_pct,
		_player.get_max_hp(),
		_player.get_max_mp(),
		load_line,
		elem_line,
	]


func _refresh_gear_summary() -> void:
	if not is_instance_valid(_equipment):
		gear_summary_label.text = "No equipment data."
		return
	var wpn: ItemData = _equipment.get_equipped(ItemData.EquipSlot.WEAPON)
	var arm: ItemData = _equipment.get_equipped(ItemData.EquipSlot.ARMOR)
	var acc: ItemData = _equipment.get_equipped(ItemData.EquipSlot.ACCESSORY)
	gear_summary_label.text = "Weapon:     %s\nArmor:      %s\nAccessory:  %s" % [
		wpn.display_name if wpn != null else "Unarmed",
		arm.display_name if arm != null else "None",
		acc.display_name if acc != null else "None",
	]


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
