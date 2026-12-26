extends Control
class_name BookShortcutHUD
## Compact HUD button ([B]) in top-right showing the closed grimoire icon and unread discovery pip.

const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const BookUIScript = preload("res://ui/modals/book_ui.gd")

signal pressed()

@onready var button: Button = $Button
@onready var icon_rect: TextureRect = $Button/IconRect
@onready var key_label: Label = $Button/KeyLabel
@onready var unread_pip: TextureRect = $Button/UnreadPip

var _dialogue_hidden: bool = false


func _ready() -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: pressed.emit())
	MenuThemeScript.apply_button_styles(
		button,
		Color(0.08, 0.09, 0.14, 0.92),
		Color(0.45, 0.38, 0.24, 0.95),
		MenuThemeScript.COLOR_BTN_BG_HOVER,
		MenuThemeScript.COLOR_GOLD_GLOW_BORDER,
		MenuThemeScript.COLOR_BTN_BG_PRESSED,
		6,
		2,
		false
	)
	var ornaments_tex := BookUIScript.load_book_texture(BookUIScript.PATH_ORNAMENTS)
	icon_rect.texture = _slice(ornaments_tex, Rect2(96, 0, 32, 32))
	unread_pip.texture = _slice(ornaments_tex, Rect2(128, 0, 16, 16))
	_refresh_key_label()
	_refresh_unread_pip()

	var sm := get_node_or_null("/root/SettingsManager")
	if is_instance_valid(sm) and sm.has_signal(&"controls_changed"):
		sm.controls_changed.connect(_refresh_key_label)
	var rm := get_node_or_null("/root/RecordsManager")
	if is_instance_valid(rm):
		if rm.has_signal(&"record_discovered"):
			rm.record_discovered.connect(_on_records_changed)
		if rm.has_signal(&"record_updated"):
			rm.record_updated.connect(_on_records_changed)


func set_dialogue_hidden(is_hidden: bool) -> void:
	_dialogue_hidden = is_hidden
	visible = not _dialogue_hidden


func _on_records_changed(_cat: StringName, _id: StringName, _data: Dictionary) -> void:
	_refresh_unread_pip()


func _refresh_key_label() -> void:
	var key_text := "B"
	var sm := get_node_or_null("/root/SettingsManager")
	if is_instance_valid(sm) and sm.has_method("get_action_key_label"):
		key_text = String(sm.get_action_key_label(&"toggle_book"))
	key_label.text = "[%s]" % key_text


func _refresh_unread_pip() -> void:
	var rm := get_node_or_null("/root/RecordsManager")
	if not is_instance_valid(rm) or not rm.has_method("has_unread"):
		unread_pip.visible = false
		return
	var any_unread: bool = (
		bool(rm.has_unread(&"fish"))
		or bool(rm.has_unread(&"monsters"))
		or bool(rm.has_unread(&"mutations"))
		or bool(rm.has_unread(&"calamities"))
	)
	unread_pip.visible = any_unread


static func _slice(tex: Texture2D, region: Rect2) -> AtlasTexture:
	if tex == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = region
	return atlas
