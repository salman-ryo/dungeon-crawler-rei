extends Node2D
class_name WaterFishHelper
## Detects nearby WaterLayer tiles (including exact cast-distance lookups for the throw bar)
## and spawns a temporary visual rig (tiered rod, curved line, bobber arc, ripples, '!').

const RIPPLE_PATH: String = "res://assets/art/props/fishing_spot/fishing_ripple_sheet.png"
const BOBBER_PATH: String = "res://assets/art/props/fishing_spot/fishing_bobber.png"
## Minimum distance (in world px) a hook landing point must stay away from dry land / grass edges.
const SHORE_DEPTH_MARGIN_PX: float = 8.0
const MIN_CAST_DISTANCE_PX: float = 28.0
## Minimum connected WaterLayer tiles required for a dungeon pond to contain fish (and show ripples).
const MIN_FISHABLE_DUNGEON_POND_CELLS: int = 30

var _player_ref: Node2D = null
var _water_world_pos: Vector2 = Vector2.ZERO
var _fishing_state: String = "casting"
var _time: float = 0.0
var _rod_color: Color = Color(0.76, 0.50, 0.25, 1.0)
var _ripple: AnimatedSprite2D = null
var _bobber: Sprite2D = null
var _bite_badge: Label = null

var _arc_active: bool = false
var _arc_timer: float = 0.0
var _arc_duration: float = 0.34
var _arc_start_world: Vector2 = Vector2.ZERO
var _arc_end_world: Vector2 = Vector2.ZERO

var _aim_world_pos: Vector2 = Vector2.ZERO
var _aim_is_water: bool = false
var _has_aim_preview: bool = false


static func _get_water_layers(player: Node2D) -> Array[TileMapLayer]:
	var water_layers: Array[TileMapLayer] = []
	if not is_instance_valid(player):
		return water_layers
	var tree := player.get_tree()
	if tree == null or tree.current_scene == null:
		return water_layers
	var zone: Node = player.get_parent().get_node_or_null("CurrentZone") if is_instance_valid(player.get_parent()) else null
	if zone == null:
		zone = tree.current_scene.find_child("CurrentZone", true, false)
	if zone != null:
		for child in zone.get_children():
			var found := child.find_child("WaterLayer", true, false) as TileMapLayer
			if found != null:
				water_layers.append(found)
	if water_layers.is_empty():
		for gn in tree.get_nodes_in_group("water_layer"):
			if gn is TileMapLayer:
				water_layers.append(gn as TileMapLayer)
	return water_layers


static func find_nearby_water(player: Node2D, max_dist: float = 64.0) -> Dictionary:
	var water_layers := _get_water_layers(player)
	if water_layers.is_empty():
		return {"found": false}

	var facing: Vector2 = Vector2.RIGHT
	if "facing_dir" in player and player.get("facing_dir") is Vector2:
		var f: Vector2 = player.get("facing_dir")
		if f.length_squared() > 0.01:
			facing = f.normalized()

	var dirs: Array[Vector2] = [facing]
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, -1).normalized()]:
		if d.dot(facing) < 0.92:
			dirs.append(d)

	var step: float = 8.0
	var max_d: float = maxf(MIN_CAST_DISTANCE_PX + 8.0, max_dist)
	for dir in dirs:
		var dist: float = MIN_CAST_DISTANCE_PX
		while dist <= max_d:
			var pt: Vector2 = player.global_position + dir * dist
			if check_water_point(player, pt):
				return {
					"found": true,
					"water_pos": pt,
					"dir": dir,
					"pond_cells": measure_pond_at_point(player, pt),
				}
			dist += step
	return {"found": false}


static func _has_water_cell(water_layers: Array[TileMapLayer], world_pt: Vector2) -> bool:
	for wl in water_layers:
		var cell: Vector2i = wl.local_to_map(wl.to_local(world_pt))
		if wl.get_cell_source_id(cell) != -1:
			return true
	return false


static func check_water_point(player: Node2D, world_pt: Vector2, margin_px: float = SHORE_DEPTH_MARGIN_PX) -> bool:
	var water_layers := _get_water_layers(player)
	if water_layers.is_empty():
		return false
	if not _has_water_cell(water_layers, world_pt):
		return false
	# Require surrounding cardinal points to also be water so shallow shoreline edges are rejected.
	if margin_px > 0.0:
		for offset in [
			Vector2(margin_px, 0.0),
			Vector2(-margin_px, 0.0),
			Vector2(0.0, margin_px),
			Vector2(0.0, -margin_px),
		]:
			if not _has_water_cell(water_layers, world_pt + offset):
				return false
	return true


static func measure_pond_at_point(player: Node2D, world_pt: Vector2, max_scan: int = 256) -> int:
	var water_layers := _get_water_layers(player)
	for wl in water_layers:
		var start_cell: Vector2i = wl.local_to_map(wl.to_local(world_pt))
		if wl.get_cell_source_id(start_cell) == -1:
			continue
		var visited: Dictionary = {start_cell: true}
		var queue: Array[Vector2i] = [start_cell]
		var head: int = 0
		while head < queue.size() and visited.size() < max_scan:
			var cur: Vector2i = queue[head]
			head += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = cur + d
				if not visited.has(nb) and wl.get_cell_source_id(nb) != -1:
					visited[nb] = true
					queue.append(nb)
					if visited.size() >= max_scan:
						break
		return visited.size()
	return 0


static func inspect_cast_point(player: Node2D, world_pt: Vector2, margin_px: float = SHORE_DEPTH_MARGIN_PX) -> String:
	var water_layers := _get_water_layers(player)
	if water_layers.is_empty() or not _has_water_cell(water_layers, world_pt):
		return "ground"
	if not check_water_point(player, world_pt, margin_px):
		return "too_shallow"
	return "water"


static func has_fish_in_pond(player: Node2D, world_pt: Vector2) -> Dictionary:
	var cells: int = measure_pond_at_point(player, world_pt)
	var in_dungeon: bool = false
	if is_instance_valid(player):
		var dm := player.get_node_or_null("/root/DungeonManager")
		in_dungeon = is_instance_valid(dm) and bool(dm.get("is_in_dungeon"))
	var has_fish: bool = (cells >= MIN_FISHABLE_DUNGEON_POND_CELLS) if in_dungeon else (cells > 0)
	return {"has_fish": has_fish, "pond_cells": cells}


static func is_pond_fishable(player: Node2D, world_pt: Vector2) -> Dictionary:
	if not check_water_point(player, world_pt):
		return {"ok": false, "pond_cells": 0, "reason": "too_shallow"}
	var cells: int = measure_pond_at_point(player, world_pt)
	return {"ok": true, "pond_cells": cells, "reason": ""}


static func get_pond_size_tier(pond_cells: int, in_dungeon: bool) -> Dictionary:
	if not in_dungeon:
		return {"label": "", "rarity_bonus": 0.0}
	if pond_cells >= 100:
		return {"label": "Deep Basin", "rarity_bonus": 0.35}
	if pond_cells >= 60:
		return {"label": "Large Pond", "rarity_bonus": 0.18}
	return {"label": "Medium Pond", "rarity_bonus": 0.0}


static func show_head_bubble(player: Node2D, message: String = "Too shallow!") -> void:
	if not is_instance_valid(player):
		return
	var tree := player.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var parent_node: Node = player.get_parent() if is_instance_valid(player.get_parent()) else tree.current_scene

	var bubble := PanelContainer.new()
	bubble.z_index = 20
	var style := StyleBoxFlat.new()
	# Match DialogueUI's Final Fantasy royal-blue speech box + gold-ivory rim.
	style.bg_color = Color(0.0509804, 0.0941176, 0.247059, 0.98)
	style.border_color = Color(0.901961, 0.831373, 0.603922, 1.0)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 3
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	bubble.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = message
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.0235294, 0.0470588, 0.14902, 0.95))
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.add_child(lbl)

	parent_node.add_child(bubble)
	bubble.reset_size()
	bubble.global_position = player.global_position + Vector2(-bubble.size.x * 0.5, -36.0)

	var tween := bubble.create_tween()
	tween.set_parallel(true)
	tween.tween_property(bubble, "global_position:y", bubble.global_position.y - 10.0, 1.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(bubble, "modulate:a", 0.0, 0.45).set_delay(0.85)
	tween.chain().tween_callback(bubble.queue_free)


static func find_water_at_distance(player: Node2D, cast_dir: Vector2, desired_dist: float, max_dist: float) -> Dictionary:
	var water_layers := _get_water_layers(player)
	if water_layers.is_empty():
		return {"found": false}
	var dir: Vector2 = cast_dir.normalized() if cast_dir.length_squared() > 0.01 else Vector2.RIGHT
	var target_d: float = clampf(desired_dist, 20.0, maxf(24.0, max_dist))

	# Probe from desired distance backward so narrow rivers still catch generously,
	# and if slightly short, probe slightly forward up to max_dist.
	var d: float = target_d
	while d >= 18.0:
		var pt: Vector2 = player.global_position + dir * d
		for wl in water_layers:
			var cell: Vector2i = wl.local_to_map(wl.to_local(pt))
			if wl.get_cell_source_id(cell) != -1:
				return {
					"found": true,
					"water_pos": wl.to_global(wl.map_to_local(cell)),
					"actual_dist": d,
				}
		d -= 6.0

	d = target_d + 6.0
	while d <= max_dist:
		var pt: Vector2 = player.global_position + dir * d
		for wl in water_layers:
			var cell: Vector2i = wl.local_to_map(wl.to_local(pt))
			if wl.get_cell_source_id(cell) != -1:
				return {
					"found": true,
					"water_pos": wl.to_global(wl.map_to_local(cell)),
					"actual_dist": d,
				}
		d += 6.0
	return {"found": false}


static func spawn_rig(player: Node2D, water_world_pos: Vector2, rod_color: Color = Color(0.76, 0.50, 0.25, 1.0)) -> Node2D:
	var rig := new()
	rig.name = "DynamicFishingRig"
	rig.z_index = 2
	rig.call("setup", player, water_world_pos, rod_color)
	var tree := player.get_tree()
	var zone: Node = player.get_parent().get_node_or_null("CurrentZone") if is_instance_valid(player.get_parent()) else null
	if zone == null and tree != null and tree.current_scene != null:
		zone = tree.current_scene.find_child("CurrentZone", true, false)
	if zone != null and zone.get_child_count() > 0:
		zone.get_child(0).add_child(rig)
		return rig
	if is_instance_valid(player.get_parent()):
		player.get_parent().add_child(rig)
		return rig
	if tree != null and tree.current_scene != null:
		tree.current_scene.add_child(rig)
	return rig


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded := load(path) as Texture2D
		if loaded != null:
			return loaded
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


func setup(player: Node2D, water_world_pos: Vector2, rod_color: Color = Color(0.76, 0.50, 0.25, 1.0)) -> void:
	_player_ref = player
	_water_world_pos = water_world_pos
	_rod_color = rod_color
	global_position = water_world_pos

	_ripple = AnimatedSprite2D.new()
	_ripple.z_index = -5
	_ripple.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var r_tex := _load_tex(RIPPLE_PATH)
	if r_tex != null:
		var frames := SpriteFrames.new()
		frames.add_animation(&"ripple")
		frames.set_animation_loop(&"ripple", true)
		frames.set_animation_speed(&"ripple", 2.8)
		for i in range(3):
			var atlas := AtlasTexture.new()
			atlas.atlas = r_tex
			atlas.region = Rect2(i * 16, 0, 16, 16)
			frames.add_frame(&"ripple", atlas)
		_ripple.sprite_frames = frames
		_ripple.play(&"ripple")
	_ripple.visible = false
	add_child(_ripple)

	_bobber = Sprite2D.new()
	_bobber.z_index = 1
	_bobber.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bobber.texture = _load_tex(BOBBER_PATH)
	_bobber.position = Vector2(0.0, -3.0)
	_bobber.visible = false
	add_child(_bobber)

	_bite_badge = Label.new()
	_bite_badge.z_index = 5
	_bite_badge.text = "!"
	_bite_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bite_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bite_badge.add_theme_font_size_override("font_size", 13)
	_bite_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.3, 1.0))
	_bite_badge.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02, 1.0))
	_bite_badge.add_theme_constant_override("outline_size", 3)
	_bite_badge.size = Vector2(12, 16)
	_bite_badge.position = Vector2(-6.0, -24.0)
	_bite_badge.visible = false
	add_child(_bite_badge)


func update_aim_preview(target_world_pos: Vector2, is_valid_water: bool) -> void:
	_aim_world_pos = target_world_pos
	_aim_is_water = is_valid_water
	_has_aim_preview = true
	queue_redraw()


func start_cast_arc(target_world_pos: Vector2, duration: float = 0.34) -> void:
	_has_aim_preview = false
	_water_world_pos = target_world_pos
	global_position = target_world_pos
	_arc_end_world = target_world_pos + Vector2(0.0, -3.0)
	_arc_start_world = target_world_pos + Vector2(-24.0, -18.0)
	if is_instance_valid(_player_ref):
		var hand_w: Vector2 = _player_ref.global_position + Vector2(0.0, -6.0)
		var dir_sign: float = -1.0 if hand_w.x > target_world_pos.x else 1.0
		_arc_start_world = hand_w + Vector2(dir_sign * 20.0, -14.0)
	_arc_duration = maxf(0.1, duration)
	_arc_timer = 0.0
	_arc_active = true
	if is_instance_valid(_bobber):
		_bobber.visible = true
		_bobber.position = to_local(_arc_start_world)
	if is_instance_valid(_ripple):
		_ripple.visible = false


func set_fishing_state(state_name: String) -> void:
	_fishing_state = state_name
	if state_name == "idle":
		queue_free()
		return
	if state_name == "casting":
		if is_instance_valid(_bobber):
			_bobber.visible = false
		if is_instance_valid(_ripple):
			_ripple.visible = false
		if is_instance_valid(_bite_badge):
			_bite_badge.visible = false
	elif state_name == "waiting" or state_name == "bite" or state_name == "reeling":
		if is_instance_valid(_bobber):
			_bobber.visible = true
		if is_instance_valid(_ripple) and not _arc_active:
			_ripple.visible = true
		if is_instance_valid(_bite_badge):
			_bite_badge.visible = (state_name == "bite")
	elif state_name == "result":
		if is_instance_valid(_bobber):
			_bobber.visible = false
		if is_instance_valid(_bite_badge):
			_bite_badge.visible = false
		if is_instance_valid(_ripple):
			_ripple.visible = false
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _arc_active:
		_arc_timer += delta
		var t: float = clampf(_arc_timer / _arc_duration, 0.0, 1.0)
		var pos_w: Vector2 = _arc_start_world.lerp(_arc_end_world, t)
		pos_w.y -= sin(t * PI) * 26.0
		if is_instance_valid(_bobber):
			_bobber.position = to_local(pos_w)
		if t >= 1.0:
			_arc_active = false
			if is_instance_valid(_ripple):
				_ripple.visible = true
				_ripple.speed_scale = 2.6
		queue_redraw()
		return

	if _fishing_state == "waiting" or _fishing_state == "bite" or _fishing_state == "reeling":
		var bob_y: float = sin(_time * 3.0) * 1.5
		if _fishing_state == "bite":
			bob_y = 3.5 + sin(_time * 24.0) * 2.0
		elif _fishing_state == "reeling":
			bob_y = 1.5 + sin(_time * 18.0) * 2.5
		if is_instance_valid(_bobber):
			var bob_x: float = sin(_time * 10.0) * 3.0 if _fishing_state == "reeling" else 0.0
			_bobber.position = Vector2(bob_x, -3.0 + bob_y)
		if is_instance_valid(_bite_badge) and _bite_badge.visible:
			_bite_badge.position = Vector2(-6.0, -24.0 + absf(sin(_time * 14.0)) * -5.0)
		if is_instance_valid(_ripple):
			_ripple.speed_scale = 2.8 if (_fishing_state == "bite" or _fishing_state == "reeling") else 1.25
	queue_redraw()


func _draw() -> void:
	var hand_local := Vector2(-40.0, -6.0)
	if is_instance_valid(_player_ref):
		hand_local = to_local(_player_ref.global_position) + Vector2(0.0, -6.0)
	var dir_sign: float = -1.0 if hand_local.x > 0.0 else 1.0
	var rod_tip: Vector2 = hand_local + Vector2(dir_sign * 20.0, -14.0)
	if _fishing_state == "casting":
		rod_tip += Vector2(-dir_sign * 6.0, -6.0)
	elif _fishing_state == "reeling":
		rod_tip += Vector2(dir_sign * 2.0, sin(_time * 20.0) * 2.5 + 3.0)
	elif _fishing_state == "bite":
		rod_tip += Vector2(dir_sign * 3.0, 4.0)

	# Rod shaft colored by tier (Wood/Copper/Silver/Golden)
	draw_line(hand_local, rod_tip, Color(0.10, 0.07, 0.05, 1.0), 3.0)
	draw_line(hand_local, rod_tip, _rod_color, 1.5)

	if _fishing_state == "casting":
		if _has_aim_preview:
			var aim_local: Vector2 = to_local(_aim_world_pos)
			var col: Color = Color(0.35, 0.95, 0.78, 0.92) if _aim_is_water else Color(1.0, 0.38, 0.36, 0.88)
			var mid_aim: Vector2 = (rod_tip + aim_local) * 0.5 + Vector2(0.0, -24.0)
			# Subtle dotted parabolic aim preview arc
			for i in range(1, 10):
				var t_a: float = float(i) / 10.0
				var p_a: Vector2 = (1.0 - t_a) * (1.0 - t_a) * rod_tip + 2.0 * (1.0 - t_a) * t_a * mid_aim + t_a * t_a * aim_local
				draw_rect(Rect2(p_a - Vector2(1, 1), Vector2(2, 2)), Color(col.r, col.g, col.b, 0.55))
			# Landing reticle ring / X
			var pulse_r: float = 6.0 + sin(_time * 10.0) * 1.2
			draw_arc(aim_local, pulse_r, 0.0, TAU, 16, Color(0.05, 0.05, 0.08, 0.75), 3.0)
			draw_arc(aim_local, pulse_r, 0.0, TAU, 16, col, 1.5)
			if _aim_is_water:
				draw_rect(Rect2(aim_local - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 1.0, 1.0, 0.9))
			else:
				draw_line(aim_local + Vector2(-4, -4), aim_local + Vector2(4, 4), col, 1.5)
				draw_line(aim_local + Vector2(-4, 4), aim_local + Vector2(4, -4), col, 1.5)
		return
	if _fishing_state == "result":
		return

	var end_pt: Vector2 = _bobber.position if is_instance_valid(_bobber) else Vector2.ZERO
	var slack: float = 10.0
	if _arc_active:
		slack = 4.0
	elif _fishing_state == "bite":
		slack = 2.0
	elif _fishing_state == "reeling":
		slack = 1.0
	var mid: Vector2 = (rod_tip + end_pt) * 0.5 + Vector2(0.0, slack)
	var prev: Vector2 = rod_tip
	var steps: int = 8
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector2 = (1.0 - t) * (1.0 - t) * rod_tip + 2.0 * (1.0 - t) * t * mid + t * t * end_pt
		draw_line(prev, p, Color(0.88, 0.96, 1.0, 0.85), 1.0)
		prev = p
