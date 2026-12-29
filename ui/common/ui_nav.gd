extends RefCounted
## Centralized UI keyboard/gamepad navigation and focus helper.
## Provides consistent confirm/cancel/secondary/tab-switch checks, neighbor wiring,
## and ScrollContainer auto-scrolling across all menus, modals, and tabs.


static func is_confirm(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact")


static func is_cancel(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_cancel")


static func is_secondary(event: InputEvent) -> bool:
	return InputMap.has_action(&"ui_secondary") and event.is_action_pressed(&"ui_secondary")


static func is_drop(event: InputEvent) -> bool:
	return InputMap.has_action(&"ui_drop") and event.is_action_pressed(&"ui_drop")


static func is_tab_prev(event: InputEvent) -> bool:
	return InputMap.has_action(&"ui_tab_prev") and event.is_action_pressed(&"ui_tab_prev")


static func is_tab_next(event: InputEvent) -> bool:
	return InputMap.has_action(&"ui_tab_next") and event.is_action_pressed(&"ui_tab_next")


static func is_nav_up(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up")


static func is_nav_down(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down")


static func is_nav_left(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left")


static func is_nav_right(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right")


static func is_focusable(ctrl: Control) -> bool:
	if not is_instance_valid(ctrl):
		return false
	if not ctrl.visible or ctrl.focus_mode == Control.FOCUS_NONE:
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	return true


static func focus_first(controls: Array) -> Control:
	for item in controls:
		var ctrl := item as Control
		if is_focusable(ctrl):
			ctrl.grab_focus()
			return ctrl
	return null


static func focus_first_in_container(container: Node) -> Control:
	if not is_instance_valid(container):
		return null
	var queue: Array[Node] = []
	for child in container.get_children():
		queue.append(child)
	while not queue.is_empty():
		var node: Node = queue.pop_front()
		if node is Control:
			var ctrl := node as Control
			if is_focusable(ctrl):
				ctrl.grab_focus()
				return ctrl
		for child in node.get_children():
			queue.append(child)
	return null


static func _defer_until_in_tree(anchor: Control, cb: Callable) -> void:
	var anchor_id := anchor.get_instance_id()
	anchor.tree_entered.connect(func() -> void:
		var inst := instance_from_id(anchor_id) as Control
		if is_instance_valid(inst) and inst.is_inside_tree():
			cb.call()
	, Object.CONNECT_ONE_SHOT)


static func _safe_path(ctrl: Control) -> NodePath:
	if is_instance_valid(ctrl) and ctrl.is_inside_tree():
		return ctrl.get_path()
	return NodePath("")


static func wire_vertical_list(controls: Array, wrap: bool = true) -> void:
	var valid: Array[Control] = []
	for item in controls:
		var ctrl := item as Control
		if is_instance_valid(ctrl) and ctrl.visible:
			ctrl.focus_mode = Control.FOCUS_ALL
			valid.append(ctrl)
	var count := valid.size()
	if count == 0:
		return
	if not valid[0].is_inside_tree():
		var ids: Array[int] = []
		for c in valid:
			ids.append(c.get_instance_id())
		_defer_until_in_tree(valid[0], func() -> void:
			var resolved: Array[Control] = []
			for id in ids:
				var inst := instance_from_id(id) as Control
				if is_instance_valid(inst):
					resolved.append(inst)
			wire_vertical_list(resolved, wrap)
		)
		return
	for i in range(count):
		var curr := valid[i]
		var prev_idx: int = (i - 1 + count) % count if wrap else maxi(0, i - 1)
		var next_idx: int = (i + 1) % count if wrap else mini(count - 1, i + 1)
		curr.focus_neighbor_top = _safe_path(valid[prev_idx]) if (wrap or i > 0) else NodePath("")
		curr.focus_neighbor_bottom = _safe_path(valid[next_idx]) if (wrap or i + 1 < count) else NodePath("")


static func wire_horizontal_list(controls: Array, wrap: bool = true) -> void:
	var valid: Array[Control] = []
	for item in controls:
		var ctrl := item as Control
		if is_instance_valid(ctrl) and ctrl.visible:
			ctrl.focus_mode = Control.FOCUS_ALL
			valid.append(ctrl)
	var count := valid.size()
	if count == 0:
		return
	if not valid[0].is_inside_tree():
		var ids: Array[int] = []
		for c in valid:
			ids.append(c.get_instance_id())
		_defer_until_in_tree(valid[0], func() -> void:
			var resolved: Array[Control] = []
			for id in ids:
				var inst := instance_from_id(id) as Control
				if is_instance_valid(inst):
					resolved.append(inst)
			wire_horizontal_list(resolved, wrap)
		)
		return
	for i in range(count):
		var curr := valid[i]
		var prev_idx: int = (i - 1 + count) % count if wrap else maxi(0, i - 1)
		var next_idx: int = (i + 1) % count if wrap else mini(count - 1, i + 1)
		curr.focus_neighbor_left = _safe_path(valid[prev_idx]) if (wrap or i > 0) else NodePath("")
		curr.focus_neighbor_right = _safe_path(valid[next_idx]) if (wrap or i + 1 < count) else NodePath("")


static func wire_grid(controls: Array, columns: int, wrap_horizontal: bool = false, wrap_vertical: bool = false) -> void:
	if columns <= 0:
		return
	var valid: Array[Control] = []
	for item in controls:
		var ctrl := item as Control
		if is_instance_valid(ctrl) and ctrl.visible:
			ctrl.focus_mode = Control.FOCUS_ALL
			valid.append(ctrl)
	var count := valid.size()
	if count == 0:
		return
	if not valid[0].is_inside_tree():
		var ids: Array[int] = []
		for c in valid:
			ids.append(c.get_instance_id())
		_defer_until_in_tree(valid[0], func() -> void:
			var resolved: Array[Control] = []
			for id in ids:
				var inst := instance_from_id(id) as Control
				if is_instance_valid(inst):
					resolved.append(inst)
			wire_grid(resolved, columns, wrap_horizontal, wrap_vertical)
		)
		return
	var rows := ceili(float(count) / float(columns))
	for i in range(count):
		var curr := valid[i]
		var col := i % columns
		var row := i / columns

		if col > 0:
			curr.focus_neighbor_left = _safe_path(valid[i - 1])
		elif wrap_horizontal:
			var row_end := mini((row + 1) * columns - 1, count - 1)
			curr.focus_neighbor_left = _safe_path(valid[row_end])
		else:
			curr.focus_neighbor_left = NodePath("")

		if col + 1 < columns and i + 1 < count:
			curr.focus_neighbor_right = _safe_path(valid[i + 1])
		elif wrap_horizontal:
			curr.focus_neighbor_right = _safe_path(valid[row * columns])
		else:
			curr.focus_neighbor_right = NodePath("")

		if row > 0:
			curr.focus_neighbor_top = _safe_path(valid[i - columns])
		elif wrap_vertical:
			var last_row_idx := (rows - 1) * columns + col
			if last_row_idx >= count:
				last_row_idx -= columns
			if last_row_idx >= 0 and last_row_idx < count:
				curr.focus_neighbor_top = _safe_path(valid[last_row_idx])
		else:
			curr.focus_neighbor_top = NodePath("")

		if i + columns < count:
			curr.focus_neighbor_bottom = _safe_path(valid[i + columns])
		elif wrap_vertical:
			curr.focus_neighbor_bottom = _safe_path(valid[col])
		else:
			curr.focus_neighbor_bottom = NodePath("")


static func connect_scroll_on_focus(scroll: ScrollContainer, controls: Array) -> void:
	if not is_instance_valid(scroll):
		return
	var scroll_id := scroll.get_instance_id()
	for item in controls:
		var ctrl := item as Control
		if not is_instance_valid(ctrl):
			continue
		var ctrl_id := ctrl.get_instance_id()
		var cb := func() -> void:
			var s := instance_from_id(scroll_id) as ScrollContainer
			var c := instance_from_id(ctrl_id) as Control
			if is_instance_valid(s) and is_instance_valid(c):
				ensure_visible_in_scroll(s, c)
		if not ctrl.focus_entered.is_connected(cb):
			ctrl.focus_entered.connect(cb)


static func ensure_visible_in_scroll(scroll: ScrollContainer, target: Control) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(target):
		return
	if not scroll.is_visible_in_tree() or not target.is_visible_in_tree():
		return
	var scroll_rect := scroll.get_global_rect()
	var target_rect := target.get_global_rect()
	var pad := 12.0
	if target_rect.position.y < scroll_rect.position.y + pad:
		var delta := (scroll_rect.position.y + pad) - target_rect.position.y
		scroll.scroll_vertical = maxi(0, scroll.scroll_vertical - int(ceilf(delta)))
	elif target_rect.end.y > scroll_rect.end.y - pad:
		var delta := target_rect.end.y - (scroll_rect.end.y - pad)
		scroll.scroll_vertical = scroll.scroll_vertical + int(ceilf(delta))
