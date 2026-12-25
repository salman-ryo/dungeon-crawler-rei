extends "res://ui/overlays/spotlight_cinematic_overlay.gd"
class_name ShrineCinematicOverlay
## Full-screen spotlight blessing cinematic for the Cat God Statue.
## Darkens the screen, illuminates the glowing statue in the center, plays the
## mystic meow SFX, restores full HP/MP, and displays recovery text.

@onready var backdrop: ColorRect = $Backdrop
@onready var title_label: Label = $VBox/TitleLabel
@onready var subtitle_label: Label = $VBox/SubtitleLabel
@onready var glow_aura: TextureRect = $VBox/SpriteBox/GlowAura
@onready var center_sprite: TextureRect = $VBox/SpriteBox/CenterSprite
@onready var recovery_text: RichTextLabel = $VBox/MessagePanel/Margin/VBox/RecoveryText
@onready var continue_hint: Label = $VBox/MessagePanel/Margin/VBox/ContinueHint


var _pray_locked: bool = false
var _blessing_triggered: bool = false
var _blessing_audio_player: AudioStreamPlayer = null
var _default_hint_text: String = ""


func _ready() -> void:
	add_to_group(&"shrine_cinematic_overlay")
	chars_per_second = 22.0
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(continue_hint):
		_default_hint_text = continue_hint.text


func play_blessing(
	statue_texture: Texture2D,
	title: String,
	subtitle: String,
	message: String
) -> void:
	if _is_open:
		return

	_previous_music_id = AudioManager.get_current_music_id()
	if _previous_music_id != &"":
		AudioManager.stop_music()

	_pray_locked = true
	_blessing_triggered = false
	_blessing_audio_player = null

	if is_instance_valid(glow_aura):
		glow_aura.modulate = Color(1.0, 0.9, 0.5, 0.0)
		glow_aura.scale = Vector2(0.6, 0.6)
		glow_aura.pivot_offset = glow_aura.size * 0.5

	var tween: Tween = _begin_presentation(
		backdrop,
		center_sprite,
		statue_texture,
		title_label,
		title,
		subtitle_label,
		subtitle,
		0.28,
		1.05,
		Color(1.28, 1.22, 1.04, 1.0)
	)
	_start_typewriter(recovery_text, continue_hint, message)
	if is_instance_valid(continue_hint):
		continue_hint.text = "Praying..."
		continue_hint.modulate.a = 0.55

	if is_instance_valid(glow_aura):
		tween.tween_property(glow_aura, "modulate", Color(1.0, 0.9, 0.5, 0.65), 0.85).set_delay(0.2)
		tween.tween_property(glow_aura, "scale", Vector2.ONE, 0.95).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var self_id: int = get_instance_id()
	tween.tween_callback(func() -> void:
		var inst: Object = instance_from_id(self_id)
		if is_instance_valid(inst):
			(inst as ShrineCinematicOverlay)._trigger_blessing_effects()).set_delay(0.45)


func _trigger_blessing_effects() -> void:
	if not _is_open or _is_closing:
		return
	_blessing_triggered = true
	_blessing_audio_player = AudioManager.play_sfx(&"cat_god_meow")
	if is_instance_valid(_player):
		if _player.has_method("restore_hp") and _player.has_method("get_max_hp"):
			_player.restore_hp(_player.get_max_hp())
		if _player.has_method("restore_mp") and _player.has_method("get_max_mp"):
			_player.restore_mp(_player.get_max_mp())


func _process(delta: float) -> void:
	if not _is_open:
		return
	_tick_spotlight_ui(delta, recovery_text, continue_hint)
	if _pray_locked:
		var audio_playing: bool = is_instance_valid(_blessing_audio_player) and _blessing_audio_player.playing
		if _blessing_triggered and not audio_playing and not _is_typing:
			_pray_locked = false
			if is_instance_valid(continue_hint):
				continue_hint.text = _default_hint_text if not _default_hint_text.is_empty() else "Press to continue"
				continue_hint.modulate.a = 1.0
		elif is_instance_valid(continue_hint):
			continue_hint.modulate.a = 0.4 + 0.25 * sin(_pulse_time * 3.0)
	if not _is_closing:
		var glow_wave: float = 0.5 + 0.5 * sin(_pulse_time * 3.2)
		if is_instance_valid(glow_aura) and glow_aura.modulate.a > 0.05:
			glow_aura.modulate.a = 0.45 + 0.3 * glow_wave
			var aura_scale: float = 0.96 + 0.08 * glow_wave
			glow_aura.scale = Vector2(aura_scale, aura_scale)
		if is_instance_valid(center_sprite) and center_sprite.modulate.a > 0.9:
			var boost: float = 1.18 + 0.18 * glow_wave
			center_sprite.modulate = Color(boost * 1.05, boost, boost * 0.88, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return

	if _pray_locked:
		if (
			event.is_action_pressed(&"ui_cancel")
			or event.is_action_pressed(&"ui_accept")
			or event.is_action_pressed(&"interact")
			or event.is_action_pressed(&"attack")
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		):
			get_viewport().set_input_as_handled()
		return

	if not _just_opened_frame and not _is_closing and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_blessing_audio_player) and _blessing_audio_player.playing:
			_blessing_audio_player.stop()
		_fade_out_and_close(true, true)
		return

	if _handle_advance_input(event, recovery_text, continue_hint):
		if is_instance_valid(_blessing_audio_player) and _blessing_audio_player.playing:
			_blessing_audio_player.stop()
		_fade_out_and_close(true, true)
