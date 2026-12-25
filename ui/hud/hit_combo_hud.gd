extends Control
class_name HitComboHUD
## Top-left Arcuz-2-style hit combo bar, hit counter, and EXP multiplier display.

const HitComboComponentScript = preload("res://components/hit_combo_component.gd")

@onready var hit_count_label: Label = $VBox/TopRow/HitCountLabel
@onready var tier_badge_label: Label = $VBox/TopRow/TierBadgeLabel
@onready var timer_bar: ProgressBar = $VBox/ComboTimerBar

var _combo: HitComboComponentScript = null
var _fill_style: StyleBoxFlat = null
var _punch_tween: Tween = null
var _fade_tween: Tween = null
var _last_tier_index: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modulate.a = 0.0
	if is_instance_valid(timer_bar):
		var existing := timer_bar.get_theme_stylebox("fill")
		if existing is StyleBoxFlat:
			_fill_style = existing.duplicate() as StyleBoxFlat
		else:
			_fill_style = StyleBoxFlat.new()
			_fill_style.set_corner_radius_all(2)
		timer_bar.add_theme_stylebox_override("fill", _fill_style)


func bind_player(player: Node) -> void:
	if is_instance_valid(_combo):
		if _combo.combo_changed.is_connected(_on_combo_changed):
			_combo.combo_changed.disconnect(_on_combo_changed)
		if _combo.combo_timer_updated.is_connected(_on_combo_timer_updated):
			_combo.combo_timer_updated.disconnect(_on_combo_timer_updated)
		if _combo.combo_ended.is_connected(_on_combo_ended):
			_combo.combo_ended.disconnect(_on_combo_ended)
	_combo = null

	if not is_instance_valid(player):
		return
	var comp := player.get("hit_combo") as HitComboComponentScript
	if not is_instance_valid(comp):
		comp = player.get_node_or_null("HitComboComponent") as HitComboComponentScript
	if not is_instance_valid(comp):
		return

	_combo = comp
	_combo.combo_changed.connect(_on_combo_changed)
	_combo.combo_timer_updated.connect(_on_combo_timer_updated)
	_combo.combo_ended.connect(_on_combo_ended)


func _on_combo_changed(
	hit_count: int,
	exp_multiplier: float,
	tier_index: int,
	tier_color: Color,
	time_remaining: float,
	max_duration: float
) -> void:
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
		_fade_tween = null

	visible = true
	modulate.a = 1.0

	var tier_up: bool = tier_index > _last_tier_index and hit_count > 1
	_last_tier_index = tier_index

	if is_instance_valid(hit_count_label):
		hit_count_label.text = "%d HIT!" % hit_count if hit_count == 1 else "%d HITS!" % hit_count
		hit_count_label.add_theme_color_override("font_color", tier_color)

	if is_instance_valid(tier_badge_label):
		var mult_text: String = _format_multiplier(exp_multiplier)
		tier_badge_label.text = "%s EXP" % mult_text
		tier_badge_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		if exp_multiplier > 1.0:
			tier_badge_label.add_theme_color_override("font_shadow_color", Color(1.0, 1.0, 1.0, 0.45))
			tier_badge_label.add_theme_constant_override("shadow_offset_x", 0)
			tier_badge_label.add_theme_constant_override("shadow_offset_y", 0)
			tier_badge_label.add_theme_constant_override("shadow_outline_size", 6)
		else:
			tier_badge_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
			tier_badge_label.add_theme_constant_override("shadow_outline_size", 0)

	if is_instance_valid(timer_bar):
		timer_bar.max_value = maxf(0.01, max_duration)
		timer_bar.value = time_remaining
		if _fill_style != null:
			_fill_style.bg_color = tier_color

	_play_hit_punch(tier_up)


func _on_combo_timer_updated(time_remaining: float, max_duration: float) -> void:
	if is_instance_valid(timer_bar):
		timer_bar.max_value = maxf(0.01, max_duration)
		timer_bar.value = time_remaining


func _on_combo_ended() -> void:
	_last_tier_index = 0
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_fade_tween.tween_callback(_hide_after_fade)


func _hide_after_fade() -> void:
	visible = false


func _play_hit_punch(tier_up: bool) -> void:
	if not is_instance_valid(hit_count_label):
		return
	if is_instance_valid(_punch_tween):
		_punch_tween.kill()
	hit_count_label.pivot_offset = hit_count_label.size * 0.5
	var start_scale: float = 1.32 if tier_up else 1.15
	var dur: float = 0.18 if tier_up else 0.10
	hit_count_label.scale = Vector2(start_scale, start_scale)
	_punch_tween = create_tween()
	_punch_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_punch_tween.tween_property(hit_count_label, "scale", Vector2.ONE, dur)


func _format_multiplier(mult: float) -> String:
	if is_equal_approx(mult, roundf(mult)):
		return "%.1fx" % mult
	var hundredths: int = roundi(mult * 100.0)
	if hundredths % 10 == 0:
		return "%.1fx" % mult
	return "%.2fx" % mult
