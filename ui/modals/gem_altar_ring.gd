extends Control
class_name GemAltarRing
## Draws the Arcuz 2-inspired circular rune ring, conduits, and radial success burst.

var accent_color: Color = Color(0.55, 0.85, 1.0, 1.0)
var active_ratio: float = 0.0
var is_imbue_mode: bool = false
var _time: float = 0.0
var _flash: float = 0.0


func _process(delta: float) -> void:
	_time += delta * (1.0 + active_ratio * 1.4)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
	queue_redraw()


func trigger_flash(color: Color) -> void:
	accent_color = color
	_flash = 1.0
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var outer_r: float = minf(size.x, size.y) * 0.44
	var inner_r: float = outer_r * 0.56
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.8)

	# Dark mystic disc backing
	draw_circle(c, outer_r + 5.0, Color(0.04, 0.05, 0.10, 0.82))
	draw_circle(c, inner_r + 4.0, Color(0.07, 0.09, 0.16, 0.90))

	var base_ring_col := Color(0.35, 0.42, 0.58, 0.55).lerp(accent_color, 0.25 + active_ratio * 0.65)
	base_ring_col.a = clampf(0.45 + active_ratio * 0.45 + pulse * 0.12 + _flash * 0.4, 0.0, 1.0)

	# Outer and inner engraved rings
	draw_arc(c, outer_r, 0.0, TAU, 48, base_ring_col, 1.6)
	draw_arc(c, outer_r - 4.0, 0.0, TAU, 48, Color(base_ring_col.r, base_ring_col.g, base_ring_col.b, base_ring_col.a * 0.45), 1.0)
	draw_arc(c, inner_r, 0.0, TAU, 36, base_ring_col, 1.2)

	# Rotating rune ticks along the outer ring
	var rune_count: int = 12
	for i in range(rune_count):
		var a: float = _time * 0.35 + float(i) * (TAU / float(rune_count))
		var p1 := c + Vector2(cos(a), sin(a)) * (outer_r - 5.0)
		var p2 := c + Vector2(cos(a), sin(a)) * (outer_r - 1.5)
		draw_line(p1, p2, Color(base_ring_col.r, base_ring_col.g, base_ring_col.b, base_ring_col.a * 0.85), 1.4)

	# Conduit lines from outer slots to center
	var slot_angles: Array[float] = []
	if is_imbue_mode:
		slot_angles = [PI, 0.0]
	else:
		slot_angles = [-PI * 0.5, PI / 6.0, 5.0 * PI / 6.0]

	for a in slot_angles:
		var slot_pos := c + Vector2(cos(a), sin(a)) * outer_r
		var conduit_col := Color(base_ring_col.r, base_ring_col.g, base_ring_col.b, 0.25 + active_ratio * 0.65)
		draw_line(slot_pos, c, conduit_col, 1.5 if active_ratio < 0.99 else 2.2)

	# Success flash burst
	if _flash > 0.0:
		var burst_r: float = lerpf(outer_r * 1.15, inner_r * 0.3, _flash)
		draw_arc(c, burst_r, 0.0, TAU, 40, Color(accent_color.r, accent_color.g, accent_color.b, _flash * 0.9), 3.0 * _flash)
		draw_circle(c, inner_r * (0.8 + (1.0 - _flash) * 0.6), Color(accent_color.r, accent_color.g, accent_color.b, _flash * 0.35))
