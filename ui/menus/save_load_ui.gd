extends Control
class_name SaveLoadUI
## Final Fantasy-style Save / Load slot picker overlay (4 slots).
## Supports saving to empty slots, overwrite confirmation, loading, and deleting slots.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const UINav = preload("res://ui/common/ui_nav.gd")
const SaveManagerScript = preload("res://core/save/save_manager.gd")

enum Mode {
	SAVE,
	LOAD,
}

signal closed
signal action_completed(message: String, loaded_game: bool)

@onready var main_panel: PanelContainer = $MainPanel
@onready var title_label: Label = $MainPanel/Margin/RootVBox/Header/TitleLabel
@onready var back_button: Button = $MainPanel/Margin/RootVBox/Header/BackButton
@onready var slots_vbox: VBoxContainer = $MainPanel/Margin/RootVBox/SlotsVBox
@onready var confirm_bar: Control = $ConfirmOverlay
@onready var confirm_panel: PanelContainer = $ConfirmOverlay/ConfirmPanel
@onready var confirm_label: Label = $ConfirmOverlay/ConfirmPanel/Margin/VBox/ConfirmLabel
@onready var confirm_yes_button: Button = $ConfirmOverlay/ConfirmPanel/Margin/VBox/Buttons/YesButton
@onready var confirm_no_button: Button = $ConfirmOverlay/ConfirmPanel/Margin/VBox/Buttons/NoButton
@onready var status_label: Label = $MainPanel/Margin/RootVBox/StatusLabel

var _mode: Mode = Mode.SAVE
var _pending_slot: int = -1
var _pending_action: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	theme = MenuThemeScript.get_theme()
	main_panel.add_theme_stylebox_override("panel", MenuThemeScript.make_modal_panel_style())
	confirm_panel.add_theme_stylebox_override("panel", MenuThemeScript.make_modal_panel_style(MenuThemeScript.COLOR_ACCENT_GOLD))
	back_button.focus_mode = Control.FOCUS_ALL
	confirm_yes_button.focus_mode = Control.FOCUS_ALL
	confirm_no_button.focus_mode = Control.FOCUS_ALL
	UINav.wire_horizontal_list([confirm_no_button, confirm_yes_button], true)
	back_button.pressed.connect(close)
	confirm_yes_button.pressed.connect(_on_confirm_yes)
	confirm_no_button.pressed.connect(_on_confirm_no)
	confirm_bar.visible = false
	status_label.text = ""


func open(mode: Mode) -> void:
	_mode = mode
	_pending_slot = -1
	_pending_action = &""
	confirm_bar.visible = false
	status_label.text = ""
	title_label.text = "SAVE GAME" if _mode == Mode.SAVE else "LOAD GAME"
	visible = true
	_rebuild_slots()


func close() -> void:
	if not visible:
		return
	visible = false
	confirm_bar.visible = false
	_pending_slot = -1
	_pending_action = &""
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if UINav.is_cancel(event):
		if confirm_bar.visible:
			_on_confirm_no()
		else:
			close()
		get_viewport().set_input_as_handled()


func _rebuild_slots() -> void:
	for child in slots_vbox.get_children():
		slots_vbox.remove_child(child)
		child.queue_free()

	if not is_instance_valid(SaveManager):
		return

	var nav_controls: Array[Control] = []
	for i in range(SaveManager.MAX_SLOTS):
		var info: Dictionary = SaveManager.get_slot_summary(i)
		var card := _build_slot_card(i, info)
		slots_vbox.add_child(card)
		if card is BaseButton and not (card as BaseButton).disabled:
			nav_controls.append(card)

	nav_controls.append(back_button)
	UINav.wire_vertical_list(nav_controls, true)
	if visible and not confirm_bar.visible:
		UINav.focus_first(nav_controls)


func _build_slot_card(slot_index: int, info: Dictionary) -> Control:
	var occupied: bool = bool(info.get("occupied", false))
	var card_btn := Button.new()
	card_btn.custom_minimum_size = Vector2(0, 96)
	card_btn.disabled = (_mode == Mode.LOAD and not occupied)
	card_btn.focus_mode = Control.FOCUS_NONE if card_btn.disabled else Control.FOCUS_ALL

	var normal_bg := Color(0.095, 0.115, 0.185, 0.96) if occupied else Color(0.07, 0.08, 0.12, 0.88)
	var normal_border := MenuThemeScript.COLOR_ACCENT_GOLD_DIM if occupied else Color(0.24, 0.27, 0.38, 0.9)
	var hover_style := MenuThemeScript.make_button_style(MenuThemeScript.COLOR_BTN_BG_HOVER, MenuThemeScript.COLOR_GOLD_GLOW_BORDER, 10, 6, 6, MenuThemeScript.COLOR_GOLD_GLOW_SHADOW, 6)
	card_btn.add_theme_stylebox_override("normal", MenuThemeScript.make_button_style(normal_bg, normal_border, 10, 6, 6))
	card_btn.add_theme_stylebox_override("hover", hover_style)
	card_btn.add_theme_stylebox_override("pressed", MenuThemeScript.make_button_style(MenuThemeScript.COLOR_BTN_BG_PRESSED, MenuThemeScript.COLOR_ACCENT_GOLD, 10, 6, 6))
	card_btn.add_theme_stylebox_override("disabled", MenuThemeScript.make_button_style(Color(0.06, 0.065, 0.1, 0.6), Color(0.18, 0.2, 0.28, 0.65), 10, 6, 6))
	card_btn.add_theme_stylebox_override("focus", hover_style)

	if _mode == Mode.SAVE:
		card_btn.pressed.connect(_on_save_slot_clicked.bind(slot_index, occupied))
	else:
		card_btn.pressed.connect(_on_load_slot_clicked.bind(slot_index))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -20
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	card_btn.add_child(row)

	var slot_badge := Label.new()
	slot_badge.text = "SLOT %d" % (slot_index + 1)
	slot_badge.custom_minimum_size = Vector2(100, 0)
	slot_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_badge.add_theme_font_size_override("font_size", 24)
	slot_badge.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD if occupied else MenuThemeScript.COLOR_TEXT_MUTED)
	row.add_child(slot_badge)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_theme_constant_override("separation", 4)
	row.add_child(info_vbox)

	if occupied:
		var top_lbl := Label.new()
		top_lbl.text = "%s   •   LV %d   •   %dG" % [
			String(info.get("location", "Oakhaven Village")),
			int(info.get("level", 1)),
			int(info.get("gold", 0)),
		]
		top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_lbl.add_theme_font_size_override("font_size", 24)
		top_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
		info_vbox.add_child(top_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "Time %s   |   Saved %s" % [
			SaveManagerScript.format_playtime(float(info.get("playtime", 0.0))),
			String(info.get("timestamp", "")),
		]
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", 20)
		sub_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)
		info_vbox.add_child(sub_lbl)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "— Empty Slot —"
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_lbl.add_theme_font_size_override("font_size", 24)
		empty_lbl.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_MUTED)
		info_vbox.add_child(empty_lbl)

	return card_btn


func _on_save_slot_clicked(slot_index: int, occupied: bool) -> void:
	if occupied:
		_pending_slot = slot_index
		_pending_action = &"overwrite"
		confirm_label.text = "Overwrite Slot %d?" % (slot_index + 1)
		confirm_bar.visible = true
		confirm_no_button.grab_focus()
		return
	_execute_save(slot_index)


func _on_load_slot_clicked(slot_index: int) -> void:
	_pending_slot = slot_index
	_pending_action = &"load"
	confirm_label.text = "Load Slot %d?" % (slot_index + 1)
	confirm_bar.visible = true
	confirm_no_button.grab_focus()


func _on_confirm_yes() -> void:
	var idx: int = _pending_slot
	var act: StringName = _pending_action
	confirm_bar.visible = false
	_pending_slot = -1
	_pending_action = &""
	if idx < 0:
		return
	if act == &"overwrite":
		_execute_save(idx)
	elif act == &"load":
		var result: Dictionary = SaveManager.load_from_slot(idx)
		if bool(result.get("ok", false)):
			visible = false
			action_completed.emit(String(result.get("reason", "Loaded")), true)
		else:
			status_label.text = String(result.get("reason", "Load failed"))


func _on_confirm_no() -> void:
	confirm_bar.visible = false
	_pending_slot = -1
	_pending_action = &""
	_focus_first_slot()


func _focus_first_slot() -> void:
	var nav_controls: Array[Control] = []
	for child in slots_vbox.get_children():
		if child is BaseButton and not (child as BaseButton).disabled:
			nav_controls.append(child as Control)
	nav_controls.append(back_button)
	UINav.focus_first(nav_controls)


func _execute_save(slot_index: int) -> void:
	var result: Dictionary = SaveManager.save_to_slot(slot_index)
	if bool(result.get("ok", false)):
		status_label.text = String(result.get("reason", "Saved"))
		_rebuild_slots()
		action_completed.emit(status_label.text, false)
	else:
		status_label.text = String(result.get("reason", "Save failed"))
