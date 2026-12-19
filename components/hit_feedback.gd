## Shared impact feedback helpers (flash, hit-stop, and single-tween camera shake).


static func flash_node(
	tree: SceneTree,
	node: CanvasItem,
	flash_color: Color,
	base_color: Color,
	duration: float,
	should_restore: Callable = Callable()
) -> void:
	if tree == null or not is_instance_valid(node):
		return

	node.modulate = flash_color
	var node_id: int = node.get_instance_id()
	tree.create_timer(duration, true, false, true).timeout.connect(
		func() -> void:
			if should_restore.is_valid() and not should_restore.call():
				return
			var target := instance_from_id(node_id) as CanvasItem
			if is_instance_valid(target):
				target.modulate = base_color
	)


static func trigger_hit_stop(tree: SceneTree, time_scale: float, duration: float) -> void:
	if tree == null:
		return
	var sm := tree.root.get_node_or_null("SettingsManager") if tree.root != null else null
	if sm != null and not bool(sm.call("get_value", "gameplay", "hitstop", true)):
		return

	Engine.time_scale = time_scale
	tree.create_timer(duration, true, false, true).timeout.connect(
		func() -> void:
			Engine.time_scale = 1.0
	)


static func _get_shake_scale(tree: SceneTree) -> float:
	if tree == null or tree.root == null:
		return 1.0
	var sm := tree.root.get_node_or_null("SettingsManager")
	if sm == null:
		return 1.0
	return clampf(float(sm.call("get_value", "gameplay", "screen_shake", 1.0)), 0.0, 1.0)


static func shake_camera(tree: SceneTree, camera: Camera2D, intensity: float, duration: float) -> void:
	var scaled_intensity: float = intensity * _get_shake_scale(tree)
	if tree == null or camera == null or scaled_intensity <= 0.0 or duration <= 0.0:
		return

	if camera.has_meta("_shake_tween"):
		var prev_tween := camera.get_meta("_shake_tween") as Tween
		if is_instance_valid(prev_tween):
			prev_tween.kill()

	var offset := Vector2(
		randf_range(-scaled_intensity, scaled_intensity),
		randf_range(-scaled_intensity, scaled_intensity)
	)
	var tween := tree.create_tween()
	camera.set_meta("_shake_tween", tween)
	tween.set_ignore_time_scale(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(camera, "offset", offset, duration * 0.4)
	tween.tween_property(camera, "offset", Vector2.ZERO, duration * 0.6)


static func shake_camera_rumble(
	tree: SceneTree,
	camera: Camera2D,
	intensity: float,
	duration: float,
	steps: int = 7
) -> void:
	var scaled_intensity: float = intensity * _get_shake_scale(tree)
	if tree == null or camera == null or scaled_intensity <= 0.0 or duration <= 0.0 or steps <= 0:
		return

	if camera.has_meta("_shake_tween"):
		var prev_tween := camera.get_meta("_shake_tween") as Tween
		if is_instance_valid(prev_tween):
			prev_tween.kill()

	var tween := tree.create_tween()
	camera.set_meta("_shake_tween", tween)
	tween.set_ignore_time_scale(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	var step_time: float = duration / float(steps + 1)
	for i in range(steps):
		var decay: float = 1.0 - (float(i) / float(steps))
		var step_intensity: float = scaled_intensity * decay
		var offset := Vector2(
			randf_range(-step_intensity, step_intensity),
			randf_range(-step_intensity, step_intensity)
		)
		tween.tween_property(camera, "offset", offset, step_time)
	tween.tween_property(camera, "offset", Vector2.ZERO, step_time)
