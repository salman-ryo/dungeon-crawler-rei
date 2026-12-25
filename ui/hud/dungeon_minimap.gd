extends Control
class_name DungeonMinimap
## Compact Arcuz 2-style HUD minimap showing visited subzones (white outline),
## adjacent unexplored rooms (gray outline), connecting corridors, current room
## highlight with blue indicator, entrance/exit door icons, and boss crown icon.

const SubzoneNodeDataScript = preload("res://world/dungeon/subzone_node_data.gd")
const BossCrownTexture = preload("res://assets/art/ui/mini_boss_crown.png")
const EntranceDoorTexture = preload("res://assets/art/ui/mini_entrance_door.png")
const ExitDoorTexture = preload("res://assets/art/ui/mini_exit_door.png")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")

@onready var header_label: Label = $Panel/Margin/VBox/HeaderLabel
@onready var map_canvas: Control = $Panel/Margin/VBox/MapCanvas

var _dialogue_hidden: bool = false


func _ready() -> void:
	MenuThemeScript.apply_bottom_right_safe_margin(self, Vector2(360.0, 310.0))
	DungeonManager.run_started.connect(_on_dungeon_state_changed)
	DungeonManager.run_ended.connect(_on_dungeon_state_changed)
	DungeonManager.minimap_updated.connect(_on_minimap_updated)
	if is_instance_valid(SettingsManager):
		SettingsManager.settings_changed.connect(_on_setting_changed)
	map_canvas.draw.connect(_on_map_canvas_draw)
	_refresh()


func _on_setting_changed(section: String, key: String, _value: Variant) -> void:
	if section == "gameplay" and key == "show_minimap":
		_update_visibility()


func set_dialogue_hidden(hidden: bool) -> void:
	_dialogue_hidden = hidden
	_update_visibility()


func _on_dungeon_state_changed(_a: Variant = null, _b: Variant = null) -> void:
	_refresh()


func _on_minimap_updated() -> void:
	_refresh()


func _refresh() -> void:
	_update_visibility()
	if not DungeonManager.is_in_dungeon:
		return
	header_label.text = DungeonManager.get_hud_title()
	map_canvas.queue_redraw()


func _update_visibility() -> void:
	var enabled: bool = not is_instance_valid(SettingsManager) or bool(SettingsManager.get_value("gameplay", "show_minimap", true))
	visible = DungeonManager.is_in_dungeon and not _dialogue_hidden and enabled


func _on_map_canvas_draw() -> void:
	var graph: Dictionary = DungeonManager.subzone_graph
	if graph.is_empty():
		return

	# Collect visible nodes: all visited + unvisited directly connected to a visited node.
	var visible_nodes: Dictionary = {} # Vector2i -> SubzoneNodeData
	for pos in graph.keys():
		var node: SubzoneNodeDataScript = graph[pos] as SubzoneNodeDataScript
		if node == null or not node.visited:
			continue
		visible_nodes[pos] = node
		for neighbor_pos in node.connections.values():
			var np: Vector2i = neighbor_pos as Vector2i
			if graph.has(np) and not visible_nodes.has(np):
				visible_nodes[np] = graph[np]

	if visible_nodes.is_empty():
		return

	var min_p := Vector2i(999, 999)
	var max_p := Vector2i(-999, -999)
	for pos in visible_nodes.keys():
		var p: Vector2i = pos as Vector2i
		min_p.x = mini(min_p.x, p.x)
		min_p.y = mini(min_p.y, p.y)
		max_p.x = maxi(max_p.x, p.x)
		max_p.y = maxi(max_p.y, p.y)

	var span := Vector2(max_p.x - min_p.x + 1, max_p.y - min_p.y + 1)
	var canvas_size: Vector2 = map_canvas.size
	var step: float = minf(48.0, minf((canvas_size.x - 24.0) / maxf(1.0, span.x), (canvas_size.y - 24.0) / maxf(1.0, span.y)))
	var node_size := Vector2(maxf(22.0, step * 0.64), maxf(22.0, step * 0.64))
	var grid_px := Vector2((max_p.x - min_p.x) * step, (max_p.y - min_p.y) * step)
	var origin: Vector2 = (canvas_size - grid_px) * 0.5

	var node_center := func(grid_pos: Vector2i) -> Vector2:
		return (origin + Vector2((grid_pos.x - min_p.x) * step, (grid_pos.y - min_p.y) * step)).round()

	# 1. Draw corridor lines between connected visible nodes (edge-to-edge, never inside rooms).
	var drawn_edges: Dictionary = {}
	var rounded_size: Vector2 = node_size.round()
	for pos in visible_nodes.keys():
		var node: SubzoneNodeDataScript = visible_nodes[pos]
		if not node.visited:
			continue
		var c1: Vector2 = node_center.call(node.grid_pos)
		var r1 := Rect2((c1 - node_size * 0.5).round(), rounded_size)
		for neighbor_pos in node.connections.values():
			var np: Vector2i = neighbor_pos as Vector2i
			if not visible_nodes.has(np):
				continue
			var edge_key: String = "%s_%s" % [str(mini(pos.x * 100 + pos.y, np.x * 100 + np.y)), str(maxi(pos.x * 100 + pos.y, np.x * 100 + np.y))]
			if drawn_edges.has(edge_key):
				continue
			drawn_edges[edge_key] = true
			var c2: Vector2 = node_center.call(np)
			var r2 := Rect2((c2 - node_size * 0.5).round(), rounded_size)
			var p1: Vector2 = c1
			var p2: Vector2 = c2
			if absf(c2.x - c1.x) >= absf(c2.y - c1.y):
				if c2.x > c1.x:
					p1 = Vector2(r1.end.x, c1.y)
					p2 = Vector2(r2.position.x, c2.y)
				else:
					p1 = Vector2(r1.position.x, c1.y)
					p2 = Vector2(r2.end.x, c2.y)
			else:
				if c2.y > c1.y:
					p1 = Vector2(c1.x, r1.end.y)
					p2 = Vector2(c2.x, r2.position.y)
				else:
					p1 = Vector2(c1.x, r1.position.y)
					p2 = Vector2(c2.x, r2.end.y)
			if p1.distance_to(p2) <= 0.5:
				continue
			var other: SubzoneNodeDataScript = visible_nodes[np]
			var line_col := Color(0.92, 0.92, 0.96, 0.85) if other.visited else Color(0.56, 0.56, 0.60, 0.85)
			map_canvas.draw_line(p1, p2, line_col, 4.0)

	# 2. Draw room nodes.
	for pos in visible_nodes.keys():
		var node: SubzoneNodeDataScript = visible_nodes[pos]
		var center: Vector2 = node_center.call(node.grid_pos)
		var rect := Rect2((center - node_size * 0.5).round(), node_size.round())
		var is_current: bool = (node.grid_pos == DungeonManager.current_grid_pos)

		if node.visited:
			var fill_col := Color(0.95, 0.80, 0.32, 1.0) if is_current else Color(0.24, 0.36, 0.62, 0.95)
			var border_col := Color(1.0, 0.95, 0.75, 1.0) if is_current else Color(1.0, 1.0, 1.0, 0.95)
			map_canvas.draw_rect(rect, fill_col, true)
			map_canvas.draw_rect(rect, border_col, false, 2.0)
		else:
			var dim_border := Color(0.56, 0.56, 0.60, 0.85)
			map_canvas.draw_rect(rect, Color(0.08, 0.11, 0.20, 0.65), true)
			map_canvas.draw_rect(rect, dim_border, false, 2.0)

		var has_room_icon: bool = false
		if node.visited:
			var icon_px: float = roundf(clampf(node_size.x * 0.68, 14.0, 24.0))
			var icon_rect := Rect2((center - Vector2(icon_px * 0.5, icon_px * 0.5)).round(), Vector2(icon_px, icon_px))
			if node.room_type == SubzoneNodeDataScript.RoomType.ENTRANCE and EntranceDoorTexture != null:
				map_canvas.draw_texture_rect(EntranceDoorTexture, icon_rect, false)
				has_room_icon = true
			elif node.room_type == SubzoneNodeDataScript.RoomType.FLOOR_EXIT and ExitDoorTexture != null:
				map_canvas.draw_texture_rect(ExitDoorTexture, icon_rect, false)
				has_room_icon = true
			elif node.room_type == SubzoneNodeDataScript.RoomType.BOSS and BossCrownTexture != null:
				map_canvas.draw_texture_rect(BossCrownTexture, icon_rect, false)
				has_room_icon = true

		# Blue current-room indicator (only on rooms without door/boss icons).
		if is_current and not has_room_icon:
			var dot_px: float = roundf(clampf(node_size.x * 0.28, 6.0, 10.0))
			var dot_size := Vector2(dot_px, dot_px)
			var dot_pos := (center - dot_size * 0.5).round()
			map_canvas.draw_rect(Rect2(dot_pos, dot_size), Color(0.35, 0.90, 1.0, 1.0), true)
