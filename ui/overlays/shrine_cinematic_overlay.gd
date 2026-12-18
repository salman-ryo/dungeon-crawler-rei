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


func _ready() -> void:
	add_to_group(&"shrine_cinematic_overlay")
	chars_per_second = 42.0
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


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

	if is_instance_valid(glow_aura):
		tween.tween_property(glow_aura, "modulate", Color(1.0, 0.9, 0.5, 0.65), 0.55).set_delay(0.15)
		tween.tween_property(glow_aura, "scale", Vector2.ONE, 0.65).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var self_id: int = get_instance_id()
	tween.tween_callback(func() -> void:
		var inst: Object = instance_from_id(self_id)
		if is_instance_valid(inst):
			(inst as ShrineCinematicOverlay)._trigger_blessing_effects()).set_delay(0.22)


func _trigger_blessing_effects() -> void:
	if not _is_open or _is_closing:
		return
	AudioManager.play_sfx(&"cat_god_meow")
	if is_instance_valid(_player):
		if _player.has_method("restore_hp") and _player.has_method("get_max_hp"):
			_player.restore_hp(_player.get_max_hp())
		if _player.has_method("restore_mp") and _player.has_method("get_max_mp"):
			_player.restore_mp(_player.get_max_mp())


func _process(delta: float) -> void:
	if not _is_open:
		return
	_tick_spotlight_ui(delta, recovery_text, continue_hint)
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
	if _is_open and not _just_opened_frame and not _is_closing and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_fade_out_and_close(true, true)
		return

	if _handle_advance_input(event, recovery_text, continue_hint):
		_fade_out_and_close(true, true)
