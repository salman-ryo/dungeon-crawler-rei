extends Control
class_name FishingTimingBar
## Custom pixel-crisp horizontal bar Control used for both:
## - Cast power throw bar (cast_mode = true): blue -> teal -> gold distance gauge
## - Word-timing reel minigame (cast_mode = false): letter tiles (in order or jumbled)
##   with a sweeping gold underbar/needle. Player strikes when the bar reaches the target letter!

var cast_mode: bool = false
var needle_pos: float = 0.0
var flash_color: Color = Color(0, 0, 0, 0)
var flash_alpha: float = 0.0

## Word-timing mode state (set by FishingUI)
var bar_letters: Array[String] = []       # Letters laid out left-to-right on the bar (may be jumbled)
var matched_slots: Array[bool] = []       # True once that bar slot has been successfully hit
var target_bar_index: int = -1            # Which bar slot index corresponds to the next required letter
var anim_time: float = 0.0


func get_slot_bounds(index: int) -> Vector2:
	var count: int = bar_letters.size()
	if count <= 0 or index < 0 or index >= count:
		return Vector2(0.0, 0.0)
	var gap: float = 0.015
	var usable: float = 1.0 - gap * float(count + 1)
	var slot_w: float = usable / float(count)
	var lo: float = gap + float(index) * (slot_w + gap)
	return Vector2(lo, lo + slot_w)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 2.0 or h <= 2.0:
		return

	# Recessed dark track
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.08, 0.98))
	draw_rect(Rect2(1, 1, w - 2, h - 2), Color(0.10, 0.12, 0.20, 1.0))

	if cast_mode:
		_draw_cast_bar(w, h)
	else:
		_draw_word_bar(w, h)

	# Feedback flash overlay
	if flash_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, size), Color(flash_color.r, flash_color.g, flash_color.b, flash_alpha))

	# Crisp outer frame
	draw_rect(Rect2(0, 0, w, 1), Color(0.55, 0.60, 0.76, 1.0))
	draw_rect(Rect2(0, h - 1, w, 1), Color(0.32, 0.36, 0.48, 1.0))
	draw_rect(Rect2(0, 0, 1, h), Color(0.48, 0.52, 0.68, 1.0))
	draw_rect(Rect2(w - 1, 0, 1, h), Color(0.48, 0.52, 0.68, 1.0))


func _draw_cast_bar(w: float, h: float) -> void:
	var inner_w: float = maxf(0.0, w - 4.0)
	var fill_w: float = roundf(clampf(needle_pos, 0.0, 1.0) * inner_w)
	var segs: int = maxi(1, int(ceil(fill_w / 4.0)))
	for s in range(segs):
		var sx: float = 2.0 + float(s) * 4.0
		var sw: float = minf(4.0, (2.0 + fill_w) - sx)
		if sw <= 0.0:
			break
		var t: float = clampf((sx - 2.0) / maxf(1.0, inner_w), 0.0, 1.0)
		var col: Color
		if t < 0.5:
			col = Color(0.24, 0.56, 0.88).lerp(Color(0.26, 0.86, 0.62), t * 2.0)
		else:
			col = Color(0.26, 0.86, 0.62).lerp(Color(1.0, 0.84, 0.28), (t - 0.5) * 2.0)
		draw_rect(Rect2(sx, 2, sw, h - 4), col)
	for mark in [0.5, 0.75, 0.9]:
		var mx: float = roundf(2.0 + mark * inner_w)
		draw_rect(Rect2(mx, 2, 1, h - 4), Color(1.0, 1.0, 1.0, 0.35))

	# Moving gold needle
	var nx: float = roundf(clampf(needle_pos, 0.0, 1.0) * (w - 6.0)) + 1.0
	draw_rect(Rect2(nx - 1, 0, 6, h), Color(0.05, 0.04, 0.02, 0.8))
	draw_rect(Rect2(nx, 0, 4, h), Color(1.0, 0.84, 0.28, 1.0))
	draw_rect(Rect2(nx + 1, 1, 2, h - 2), Color(1.0, 0.98, 0.84, 1.0))


func _draw_word_bar(w: float, h: float) -> void:
	var count: int = bar_letters.size()
	if count <= 0:
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 28 if count <= 5 else 24
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 8.0)

	# Draw each letter slot box
	for i in range(count):
		var bounds: Vector2 = get_slot_bounds(i)
		var x0: float = roundf(bounds.x * w)
		var x1: float = roundf(bounds.y * w)
		var bw: float = maxf(8.0, x1 - x0)
		var y0: float = 2.0
		var bh: float = h - 7.0 # Leave 4px at bottom for the bright sweeping underbar!

		var is_matched: bool = (i < matched_slots.size() and matched_slots[i])
		var is_target: bool = (i == target_bar_index and not is_matched)
		var needle_over: bool = (needle_pos >= bounds.x and needle_pos <= bounds.y)

		var bg_col := Color(0.12, 0.15, 0.24, 1.0)
		var border_col := Color(0.28, 0.34, 0.48, 1.0)
		var text_col := Color(0.72, 0.78, 0.90, 0.9)

		if is_matched:
			bg_col = Color(0.10, 0.34, 0.22, 0.98)
			border_col = Color(0.38, 0.92, 0.58, 1.0)
			text_col = Color(0.62, 1.0, 0.76, 1.0)
		elif is_target:
			if needle_over:
				bg_col = Color(0.42, 0.35, 0.12, 1.0)
				border_col = Color(1.0, 0.98, 0.78, 1.0)
				text_col = Color(1.0, 1.0, 0.92, 1.0)
			else:
				bg_col = Color(0.24, 0.20, 0.10, 1.0).lerp(Color(0.32, 0.26, 0.12, 1.0), pulse)
				border_col = Color(0.95, 0.76, 0.24, 1.0).lerp(Color(1.0, 0.92, 0.55, 1.0), pulse)
				text_col = Color(1.0, 0.90, 0.42, 1.0)

		draw_rect(Rect2(x0, y0, bw, bh), bg_col)
		draw_rect(Rect2(x0, y0, bw, 1), border_col)
		draw_rect(Rect2(x0, y0 + bh - 1, bw, 1), border_col)
		draw_rect(Rect2(x0, y0, 1, bh), border_col)
		draw_rect(Rect2(x0 + bw - 1, y0, 1, bh), border_col)

		if font != null:
			var ch: String = bar_letters[i]
			var text_pos := Vector2(x0, y0 + bh * 0.5 + float(font_size) * 0.36)
			draw_string(font, text_pos, ch, HORIZONTAL_ALIGNMENT_CENTER, bw, font_size, text_col)

	# Bottom sweeping underbar track
	draw_rect(Rect2(1, h - 4, w - 2, 3), Color(0.06, 0.08, 0.12, 1.0))

	# Sweeping gold underbar + subtle vertical guide line through letters
	var marker_w: float = maxf(8.0, roundf((w / float(count)) * 0.38))
	var nx: float = clampf(needle_pos * w - marker_w * 0.5, 1.0, w - marker_w - 1.0)
	draw_rect(Rect2(nx + marker_w * 0.5 - 0.5, 1, 1, h - 5), Color(1.0, 0.92, 0.45, 0.45))
	draw_rect(Rect2(nx, h - 4, marker_w, 3), Color(1.0, 0.84, 0.28, 1.0))
	draw_rect(Rect2(nx + 1, h - 4, maxf(2.0, marker_w - 2), 1), Color(1.0, 0.98, 0.86, 1.0))
