extends Control
class_name InventoryTab
## Clean ARPG Paperdoll + 16-slot Bag tab for PlayerMenuUI.
## Features floating hover tooltip cards, [E] / double-click / right-click quick equip,
## drag-and-drop equipping & swapping, and pulsing glow on matching equipment slots when holding/dragging.

const PlayerScript = preload("res://entities/player/player.gd")
const WeaponData = preload("res://items/weapon_data.gd")
const RarityConfig = preload("res://items/rarity_config.gd")
const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")
const InventorySlotScript = preload("res://ui/tabs/inventory_slot.gd")
const UiIconsScript = preload("res://ui/ui_icons.gd")
const ScrollCueScript = preload("res://ui/scroll_cue.gd")

@onready var weapon_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/WeaponSlot
@onready var armor_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ArmorSlot
@onready var accessory_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/AccessorySlot

@onready var helmet_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/HelmetSlot
@onready var gloves_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/GlovesSlot
@onready var shield_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/ShieldSlot
@onready var necklace_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/NecklaceSlot
@onready var boots_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BootsSlot
@onready var belt_slot_btn: Button = $Body/LeftCol/PaperdollPanel/PaperdollCanvas/BeltSlot

@onready var atk_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/AtkGroup/AtkIcon
@onready var atk_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/AtkGroup/AtkValue
@onready var def_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/DefGroup/DefIcon
@onready var def_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/DefGroup/DefValue
@onready var spd_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/SpdGroup/SpdIcon
@onready var spd_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/SpdGroup/SpdValue
@onready var crit_icon: TextureRect = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/CritGroup/CritIcon
@onready var crit_value: Label = $Body/LeftCol/StatsStrip/StatsStripMargin/StatsStripRow/CritGroup/CritValue

@onready var resource_row: HBoxContainer = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow
@onready var bag_count_label: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/BagCountLabel
@onready var bag_scroll: ScrollContainer = $Body/RightCol/BagPanel/BagMargin/BagScroll
@onready var bag_grid: GridContainer = $Body/RightCol/BagPanel/BagMargin/BagScroll/BagGrid

@onready var gold_icon: TextureRect = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/GoldGroup/GoldIcon
@onready var gold_value: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/GoldGroup/GoldValue
@onready var weight_group: HBoxContainer = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup
@onready var weight_icon: TextureRect = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup/WeightIcon
@onready var weight_value: Label = $Body/RightCol/ResourceStrip/ResourceMargin/ResourceRow/WeightGroup/WeightValue

@onready var hover_card: PanelContainer = $HoverCard
@onready var hover_title: Label = $HoverCard/HoverMargin/HoverVBox/HoverTitle
@onready var hover_slot: Label = $HoverCard/HoverMargin/HoverVBox/HoverSlot
@onready var hover_desc: Label = $HoverCard/HoverMargin/HoverVBox/HoverDesc
@onready var hover_meta: Label = $HoverCard/HoverMargin/HoverVBox/HoverMeta
@onready var hover_hint: Label = $HoverCard/HoverMargin/HoverVBox/HoverHint

var _player: PlayerScript = null
var _inventory: PlayerInventory = null
var _equipment: PlayerEquipment = null
var _stats: StatsComponent = null
var _progression: PlayerProgression = null

var _bag_slots: Array[Button] = []
var _equip_slot_map: Dictionary = {}
var _selected_bag_index: int = -1
var _selected_equip_slot: int = ItemData.EquipSlot.NONE
var _hovered_slot: Button = null
var _is_dragging: bool = false
var _active_filter: StringName = &"all"
var _filter_buttons: Dictionary = {}


func _ready() -> void:
	hover_card.visible = false

	atk_icon.texture = UiIconsScript.get_icon(&"atk")
	def_icon.texture = UiIconsScript.get_icon(&"def")
	spd_icon.texture = UiIconsScript.get_icon(&"spd")
	crit_icon.texture = UiIconsScript.get_icon(&"crit")
	gold_icon.texture = UiIconsScript.get_icon(&"gold")
	weight_icon.texture = UiIconsScript.get_icon(&"weight")
	ScrollCueScript.attach_inline(resource_row, bag_scroll)

	_setup_equip_slot(weapon_slot_btn, ItemData.EquipSlot.WEAPON, "WPN", false)
	_setup_equip_slot(armor_slot_btn, ItemData.EquipSlot.ARMOR, "ARM", false)
	_setup_equip_slot(accessory_slot_btn, ItemData.EquipSlot.ACCESSORY, "ACC", false)

	_setup_placeholder_slot(helmet_slot_btn, "HLM", "Helmet", "Headgear slot (coming soon) for helmets and hoods.")
	_setup_placeholder_slot(gloves_slot_btn, "GLV", "Gloves", "Handgear slot (coming soon) for gauntlets and gloves.")
	_setup_placeholder_slot(shield_slot_btn, "SHD", "Shield / Off-Hand", "Off-hand slot (coming soon) for shields or dual-wielding.")
	_setup_placeholder_slot(necklace_slot_btn, "NCK", "Necklace", "Neck accessory slot (coming soon) for amulets and charms.")
	_setup_placeholder_slot(boots_slot_btn, "BTS", "Boots", "Footwear slot (coming soon) for boots and greaves.")
	_setup_placeholder_slot(belt_slot_btn, "BLT", "Belt", "Waist slot (coming soon) for belts and sashes.")

	_build_filter_bar()
	_build_bag_grid()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_E:
			if _trigger_selected_equip_action():
				get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_hide_hover_card()
		_clear_all_glows()


func _setup_equip_slot(btn: Button, slot_enum: int, tag: String, is_placeholder: bool) -> void:
	btn.call("setup_slot", self, true, slot_enum, tag, is_placeholder)
	btn.pressed.connect(_on_equip_slot_pressed.bind(slot_enum))
	_equip_slot_map[slot_enum] = btn


func _setup_placeholder_slot(btn: Button, tag: String, title: String, desc: String) -> void:
	btn.call("setup_slot", self, true, ItemData.EquipSlot.NONE, tag, true)
	btn.set("placeholder_name", title)
	btn.set("placeholder_desc", desc)


func bind_player(player: PlayerScript) -> void:
	_player = player
	if not is_instance_valid(_player):
		return

	_inventory = _player.inventory
	_equipment = _player.equipment
	_stats = _player.stats
	_progression = _player.progression

	if is_instance_valid(_inventory) and not _inventory.inventory_changed.is_connected(_on_data_changed):
		_inventory.inventory_changed.connect(_on_data_changed)
	if is_instance_valid(_equipment) and not _equipment.equipment_changed.is_connected(_on_equipment_changed):
		_equipment.equipment_changed.connect(_on_equipment_changed)
	if is_instance_valid(_stats) and not _stats.stats_changed.is_connected(_on_data_changed):
		_stats.stats_changed.connect(_on_data_changed)
	if is_instance_valid(_progression) and not _progression.gold_changed.is_connected(_on_gold_changed):
		_progression.gold_changed.connect(_on_gold_changed)

	refresh()


func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_equipment_slots()
	_refresh_equip_summary()
	_refresh_bag_grid()
	if is_instance_valid(_hovered_slot) and not _is_dragging:
		_show_hover_card_for_slot(_hovered_slot)


func _build_filter_bar() -> void:
	var right_col := get_node_or_null("Body/RightCol") as VBoxContainer
	var bag_panel := get_node_or_null("Body/RightCol/BagPanel")
	if right_col == null or bag_panel == null:
		return
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 3)
	var defs := [
		{"id": &"all", "label": "All"},
		{"id": &"gear", "label": "Gear"},
		{"id": &"consumable", "label": "Use"},
		{"id": &"mats", "label": "Mats"},
		{"id": &"key", "label": "Key"},
	]
	for d in defs:
		var fid: StringName = d["id"]
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = String(d["label"])
		btn.add_theme_font_size_override("font_size", 6)
		btn.custom_minimum_size = Vector2(28, 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_set_filter.bind(fid))
		bar.add_child(btn)
		_filter_buttons[fid] = btn
	right_col.add_child(bar)
	right_col.move_child(bar, bag_panel.get_index())
	_refresh_filter_styles()


func _set_filter(fid: StringName) -> void:
	_active_filter = fid
	_refresh_filter_styles()
	_refresh_bag_grid()


func _refresh_filter_styles() -> void:
	var menu_theme := preload("res://ui/player_menu_theme.gd")
	for fid in _filter_buttons.keys():
		var btn: Button = _filter_buttons[fid] as Button
		if not is_instance_valid(btn):
			continue
		var active: bool = (fid == _active_filter)
		btn.add_theme_color_override("font_color", menu_theme.COLOR_ACCENT_GOLD if active else menu_theme.COLOR_TEXT_SECONDARY)
		btn.add_theme_stylebox_override("normal", menu_theme.make_button_style(
			Color(0.18, 0.21, 0.31, 1.0) if active else Color(0.10, 0.11, 0.16, 1.0),
			menu_theme.COLOR_ACCENT_GOLD if active else Color(0.28, 0.31, 0.42, 1.0),
			3, 1, 1
		))


func _build_bag_grid() -> void:
	for child in bag_grid.get_children():
		child.queue_free()
	_bag_slots.clear()

	var slot_count: int = _inventory.max_slots if is_instance_valid(_inventory) else 16
	for i in range(slot_count):
		var btn: Button = InventorySlotScript.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.call("setup_slot", self, false, i, "", false)
		btn.pressed.connect(_on_bag_slot_pressed.bind(i))
		bag_grid.add_child(btn)
		_bag_slots.append(btn)


func _refresh_equipment_slots() -> void:
	if not is_instance_valid(_equipment):
		return
	for slot_enum in _equip_slot_map.keys():
		var btn: Button = _equip_slot_map[slot_enum] as Button
		var item: ItemData = _equipment.get_equipped(slot_enum)
		var is_sel: bool = (_selected_equip_slot == slot_enum)
		var rc: Color = item.get_display_color() if item != null else Color.WHITE
		btn.call("set_slot_content", item, 1 if item != null else 0, is_sel, rc)


func _refresh_equip_summary() -> void:
	if is_instance_valid(_stats):
		atk_value.text = "%d" % _stats.get_attack_damage()
		def_value.text = "%d" % _stats.get_defense()
		spd_value.text = "%d" % int(roundf(_stats.get_move_speed()))
		crit_value.text = "%d%%" % int(roundf(_stats.get_crit_chance() * 100.0))

	if is_instance_valid(_progression):
		gold_value.text = "%d" % _progression.gold
	else:
		gold_value.text = "0"

	if is_instance_valid(_inventory):
		var cur_wt: float = _inventory.get_total_weight()
		var max_wt: float = _inventory.get_max_weight()
		var pct: int = int(roundf(_inventory.get_weight_ratio() * 100.0))
		var cur_str: String = ("%d" % int(roundf(cur_wt))) if is_equal_approx(cur_wt, roundf(cur_wt)) else ("%.1f" % cur_wt)
		var max_str: String = ("%d" % int(roundf(max_wt))) if is_equal_approx(max_wt, roundf(max_wt)) else ("%.1f" % max_wt)
		weight_value.text = "%s / %s kg" % [cur_str, max_str]
		if _inventory.is_overweight():
			var spd_pct: int = int(roundf(_inventory.get_weight_move_speed_multiplier() * 100.0))
			weight_value.add_theme_color_override("font_color", Color(1.0, 0.44, 0.44))
			weight_group.tooltip_text = "Overweight! (%d%% move speed)" % spd_pct
		elif pct >= 86:
			weight_value.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
			weight_group.tooltip_text = "Carry Weight (%d%%)" % pct
		else:
			weight_value.add_theme_color_override("font_color", Color(0.8, 0.86, 0.94))
			weight_group.tooltip_text = "Carry Weight (%d%%)" % pct
	else:
		weight_value.text = "0 / 0 kg"


func _refresh_bag_grid() -> void:
	if not is_instance_valid(_inventory):
		return
	var slots: Array[Dictionary] = _inventory.get_slots()
	if slots.size() != _bag_slots.size():
		_build_filter_bar()
	_build_bag_grid()

	var used_count: int = 0
	for i in range(_bag_slots.size()):
		var btn: Button = _bag_slots[i]
		var slot_data: Dictionary = slots[i] if i < slots.size() else {"item": null, "quantity": 0}
		var item: ItemData = slot_data.get("item", null) as ItemData
		var qty: int = int(slot_data.get("quantity", 0))
		if item != null:
			used_count += 1
		var is_sel: bool = (i == _selected_bag_index)
		var rc: Color = item.get_display_color() if item != null else Color.WHITE
		btn.call("set_slot_content", item, qty, is_sel, rc)
		var dimmed: bool = (item != null and is_instance_valid(StashManager) and not StashManager.matches_filter(item, _active_filter))
		btn.modulate = Color(1, 1, 1, 0.30 if dimmed else 1.0)

	bag_count_label.text = "%d / %d" % [used_count, _bag_slots.size()]


func _trigger_selected_equip_action() -> bool:
	if not is_instance_valid(_inventory):
		return false
	if _selected_bag_index >= 0:
		var slot_data: Dictionary = _inventory.get_slot(_selected_bag_index)
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null and item.slot != ItemData.EquipSlot.NONE:
			if _inventory.equip_from_slot(_selected_bag_index):
				_selected_bag_index = -1
				_selected_equip_slot = ItemData.EquipSlot.NONE
				_hide_hover_card()
				refresh()
				return true
	elif _selected_equip_slot != ItemData.EquipSlot.NONE:
		if _inventory.unequip_to_bag(_selected_equip_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			_hide_hover_card()
			refresh()
			return true
	return false


func _on_bag_slot_pressed(index: int) -> void:
	_selected_bag_index = index
	_selected_equip_slot = ItemData.EquipSlot.NONE
	refresh()


func _on_equip_slot_pressed(slot_enum: int) -> void:
	_selected_equip_slot = slot_enum
	_selected_bag_index = -1
	refresh()


func _on_slot_quick_action(slot_btn: Button) -> void:
	if not is_instance_valid(_inventory):
		return
	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	if is_equip:
		var eq_slot: int = int(slot_btn.get("equip_slot"))
		if eq_slot != ItemData.EquipSlot.NONE and _inventory.unequip_to_bag(eq_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			_hide_hover_card()
			refresh()
	else:
		var idx: int = int(slot_btn.get("bag_index"))
		var slot_data: Dictionary = _inventory.get_slot(idx)
		var item: ItemData = slot_data.get("item", null) as ItemData
		if item != null and item.slot != ItemData.EquipSlot.NONE:
			if _inventory.equip_from_slot(idx):
				_selected_bag_index = -1
				_selected_equip_slot = ItemData.EquipSlot.NONE
				_hide_hover_card()
				refresh()


func _on_slot_hold_started(slot_btn: Button) -> void:
	_clear_all_glows()
	var item: ItemData = slot_btn.get("current_item") as ItemData
	if item == null:
		return
	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	if is_equip:
		# Highlight empty bag slots so the user knows where to drop to unequip.
		for b in _bag_slots:
			if b.get("current_item") == null:
				b.call("set_glow_active", true)
	elif item.slot != ItemData.EquipSlot.NONE:
		_glow_matching_equip_slot(item.slot)


func _on_slot_hold_ended(_slot_btn: Button) -> void:
	if not _is_dragging:
		_clear_all_glows()


func _on_slot_drag_started(slot_btn: Button) -> void:
	_is_dragging = true
	_hide_hover_card()
	_on_slot_hold_started(slot_btn)


func _on_slot_drag_ended() -> void:
	_is_dragging = false
	_clear_all_glows()


func _handle_slot_drop(data: Dictionary, target_btn: Button) -> void:
	_is_dragging = false
	_clear_all_glows()
	if not is_instance_valid(_inventory):
		return

	var from_equip: bool = bool(data.get("from_equip", false))
	var target_is_equip: bool = bool(target_btn.get("is_equip_slot"))

	if target_is_equip and not from_equip:
		var from_bag: int = int(data.get("bag_index", -1))
		if from_bag >= 0 and _inventory.equip_from_slot(from_bag):
			_selected_bag_index = -1
			_selected_equip_slot = ItemData.EquipSlot.NONE
			refresh()
	elif not target_is_equip and from_equip:
		var eq_slot: int = int(data.get("equip_slot", ItemData.EquipSlot.NONE))
		if _inventory.unequip_to_bag(eq_slot):
			_selected_equip_slot = ItemData.EquipSlot.NONE
			_selected_bag_index = -1
			refresh()
	elif not target_is_equip and not from_equip:
		var from_bag: int = int(data.get("bag_index", -1))
		var to_bag: int = int(target_btn.get("bag_index"))
		if from_bag >= 0 and to_bag >= 0 and from_bag != to_bag:
			_inventory.swap_slots(from_bag, to_bag)
			_selected_bag_index = to_bag
			refresh()


func _glow_matching_equip_slot(slot_enum: int) -> void:
	var target: Button = _equip_slot_map.get(slot_enum, null) as Button
	if is_instance_valid(target):
		target.call("set_glow_active", true)


func _clear_all_glows() -> void:
	for btn in _equip_slot_map.values():
		if is_instance_valid(btn):
			btn.call("set_glow_active", false)
	for btn in _bag_slots:
		if is_instance_valid(btn):
			btn.call("set_glow_active", false)


func _on_slot_hover_entered(slot_btn: Button) -> void:
	_hovered_slot = slot_btn
	if _is_dragging:
		return
	_show_hover_card_for_slot(slot_btn)


func _on_slot_hover_exited(slot_btn: Button) -> void:
	if _hovered_slot == slot_btn:
		_hovered_slot = null
		_hide_hover_card()


func _show_hover_card_for_slot(slot_btn: Button) -> void:
	var is_placeholder: bool = bool(slot_btn.get("is_placeholder"))
	var item: ItemData = slot_btn.get("current_item") as ItemData

	if item == null:
		if is_placeholder:
			hover_title.text = String(slot_btn.get("placeholder_name"))
			hover_title.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9))
			hover_slot.text = "Equipment Slot • Coming Soon"
			hover_desc.text = String(slot_btn.get("placeholder_desc"))
			hover_meta.visible = false
			hover_hint.visible = false
			hover_card.visible = true
			_position_hover_card(slot_btn)
		else:
			_hide_hover_card()
		return

	var is_equip: bool = bool(slot_btn.get("is_equip_slot"))
	var rc: Color = item.get_display_color()
	hover_title.text = item.display_name
	hover_title.add_theme_color_override("font_color", rc)
	var cat_label: String = _slot_label(item.slot) if item.slot != ItemData.EquipSlot.NONE else item.get_category_name()
	hover_slot.text = "%s • %s" % [cat_label, item.get_display_tag()]

	var desc_lines: Array[String] = []
	if not item.description.is_empty():
		desc_lines.append(item.description)
	if item is WeaponData:
		var wpn := item as WeaponData
		if wpn.attack_element != ElementType.Element.PHYSICAL or wpn.elemental_bonus_damage > 0:
			desc_lines.append("Element: %s (+%d DMG)" % [ElementType.get_label(wpn.attack_element), wpn.elemental_bonus_damage])
		for proc in wpn.on_hit_procs:
			if proc != null and proc.status_type != StatusProcData.StatusType.NONE:
				desc_lines.append("On Hit: %d%% %s (%.1fs)" % [int(roundf(proc.chance * 100.0)), StatusProcData.get_label(proc.status_type), proc.duration])
	for mod in item.stat_modifiers:
		var mod_txt: String = RarityConfig.format_modifier(mod)
		if not mod_txt.is_empty():
			desc_lines.append(mod_txt)
	if not item.get_granted_skill_ids().is_empty():
		for sid in item.get_granted_skill_ids():
			desc_lines.append("Skill: %s" % String(sid).replace("_", " ").capitalize())
	if item.get_effective_category() == ItemData.ItemCategory.EQUIPMENT:
		if item.is_set_item():
			desc_lines.append("Set Item: %s (Fixed)" % String(item.set_id).replace("_", " ").capitalize())
		else:
			desc_lines.append("Compose Slots: %d / %d" % [item.compose_slots_used, item.get_max_compose_slots()])
	if not item.bonus_affixes.is_empty():
		desc_lines.append("Bonus Affixes:")
		for affix in item.bonus_affixes:
			if affix != null:
				desc_lines.append(" • " + affix.get_display_text())
	hover_desc.text = "\n".join(desc_lines) if not desc_lines.is_empty() else "No description."

	var wt_str: String = "WT: %.1f" % item.get_unit_weight()
	var price_str: String = "Sell: %d G" % item.get_sell_price() if item.can_sell() else "Unsellable"
	hover_meta.text = "%s  |  %s" % [wt_str, price_str]
	hover_meta.visible = true

	if is_equip:
		hover_hint.text = "R-Click / Drag to bag"
		hover_hint.visible = true
	elif item.slot != ItemData.EquipSlot.NONE:
		hover_hint.text = "R-Click / Drag to equip"
		hover_hint.visible = true
	else:
		hover_hint.visible = false

	hover_card.visible = true
	call_deferred("_position_hover_card", slot_btn)


func _position_hover_card(slot_btn: Button) -> void:
	if not is_instance_valid(hover_card) or not hover_card.visible or not is_instance_valid(slot_btn):
		return
	hover_card.reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	var slot_rect: Rect2 = slot_btn.get_global_rect()
	var card_size: Vector2 = hover_card.size

	# Prefer right of the slot; flip left if it would clip off the right edge.
	var pos := Vector2(slot_rect.position.x + slot_rect.size.x + 6.0, slot_rect.position.y)
	if pos.x + card_size.x > vp_size.x - 6.0:
		pos.x = slot_rect.position.x - card_size.x - 6.0
	pos.x = clampf(pos.x, 6.0, maxf(6.0, vp_size.x - card_size.x - 6.0))
	pos.y = clampf(pos.y, 6.0, maxf(6.0, vp_size.y - card_size.y - 6.0))
	hover_card.global_position = pos.round()


func _hide_hover_card() -> void:
	if is_instance_valid(hover_card):
		hover_card.visible = false


func _on_data_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _on_equipment_changed(_slot: ItemData.EquipSlot, _new_item: ItemData, _old_item: ItemData) -> void:
	if is_visible_in_tree():
		refresh()


func _on_gold_changed(_amount: int) -> void:
	if is_visible_in_tree():
		_refresh_equip_summary()


static func _slot_label(slot: ItemData.EquipSlot) -> String:
	match slot:
		ItemData.EquipSlot.WEAPON:
			return "Weapon"
		ItemData.EquipSlot.ARMOR:
			return "Armor"
		ItemData.EquipSlot.ACCESSORY:
			return "Accessory"
	return "Item"
