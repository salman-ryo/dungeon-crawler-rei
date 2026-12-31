extends CanvasLayer

const WarpTransitionShader = preload("res://assets/shaders/warp_transition.gdshader")

signal transition_started
signal transition_finished

@onready var curtain: ColorRect = $Curtain
@onready var loading_panel: Control = $LoadingPanel
@onready var spinner_container: Control = $LoadingPanel/HBox/SpinnerBox
@onready var loading_label: Label = $LoadingPanel/HBox/TextCol/LoadingLabel
@onready var progress_bar: ProgressBar = $LoadingPanel/HBox/TextCol/ProgressBar
@onready var banner_panel: PanelContainer = $LocationBanner
@onready var banner_label: Label = $LocationBanner/Margin/VBox/BannerLabel
@onready var subtitle_label: Label = $LocationBanner/Margin/VBox/SubtitleLabel

@export var loader_show_delay: float = 0.15
@export var banner_hold_seconds: float = 1.6

var _is_transitioning: bool = false
var _fade_tween: Tween = null
var _banner_tween: Tween = null
var _spinner_angle: float = 0.0
var _display_progress: float = 0.0
var _target_progress: float = 0.0
var _warp_mat: ShaderMaterial = null


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(curtain):
		curtain.material = null
		curtain.color = Color(0.03, 0.03, 0.05, 0.0)
		curtain.visible = false
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(loading_panel):
		loading_panel.visible = false
		loading_panel.modulate.a = 0.0
	if is_instance_valid(banner_panel):
		banner_panel.visible = false
		banner_panel.modulate.a = 0.0


func _process(delta: float) -> void:
	if is_instance_valid(loading_panel) and loading_panel.visible:
		_spinner_angle += delta * 6.5
		if is_instance_valid(spinner_container):
			spinner_container.rotation = _spinner_angle
		if is_instance_valid(progress_bar):
			_display_progress = lerpf(_display_progress, _target_progress, clampf(delta * 14.0, 0.0, 1.0))
			progress_bar.value = _display_progress


func is_transitioning() -> bool:
	return _is_transitioning


func _prepare_out_ui(loading_text: String) -> void:
	_is_transitioning = true
	transition_started.emit()

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if is_instance_valid(banner_panel):
		banner_panel.visible = false

	_display_progress = 0.0
	_target_progress = 0.0
	if is_instance_valid(progress_bar):
		progress_bar.value = 0.0
	if is_instance_valid(loading_label):
		loading_label.text = loading_text if not loading_text.is_empty() else "Loading..."
	if is_instance_valid(loading_panel):
		loading_panel.visible = false
		loading_panel.modulate.a = 0.0


func _finish_in_ui(location_title: String, location_subtitle: String) -> void:
	_is_transitioning = false
	transition_finished.emit()
	if not location_title.is_empty():
		show_location_banner(location_title, location_subtitle)


func _ensure_warp_material(center_uv: Vector2, rim_color: Color) -> ShaderMaterial:
	if _warp_mat == null:
		_warp_mat = ShaderMaterial.new()
		_warp_mat.shader = WarpTransitionShader
	var vp_size: Vector2 = curtain.size if is_instance_valid(curtain) else Vector2(1920.0, 1080.0)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1920.0, 1080.0)
	var aspect: float = vp_size.x / vp_size.y
	_warp_mat.set_shader_parameter("center_uv", center_uv)
	_warp_mat.set_shader_parameter("aspect_ratio", aspect)
	_warp_mat.set_shader_parameter("rim_color", rim_color)
	_warp_mat.set_shader_parameter("curtain_color", Color(0.025, 0.022, 0.055, 1.0))
	return _warp_mat


func _set_warp_progress(value: float) -> void:
	if _warp_mat != null:
		_warp_mat.set_shader_parameter("progress", clampf(value, 0.0, 1.0))


func fade_out(duration: float = 0.2, loading_text: String = "Loading...") -> void:
	_prepare_out_ui(loading_text)
	if not is_instance_valid(curtain):
		return

	curtain.material = null
	curtain.color = Color(0.03, 0.03, 0.05, 0.0)
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()

	if duration <= 0.0:
		curtain.color.a = 1.0
		return

	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(curtain, "color:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _fade_tween.finished


func warp_out(
	duration: float = 0.26,
	center_uv: Vector2 = Vector2(0.5, 0.5),
	warp_color: Color = Color(0.38, 0.88, 1.0, 1.0),
	loading_text: String = "Warping..."
) -> void:
	_prepare_out_ui(loading_text)
	if not is_instance_valid(curtain):
		return

	var mat := _ensure_warp_material(center_uv, warp_color)
	mat.set_shader_parameter("progress", 0.0)
	curtain.color = Color(0.025, 0.022, 0.055, 1.0)
	curtain.material = mat
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()

	if duration <= 0.0:
		mat.set_shader_parameter("progress", 1.0)
		return

	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_method(_set_warp_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _fade_tween.finished


func load_scene_async(scene_path: String) -> PackedScene:
	if scene_path.is_empty():
		return null

	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
		if err != OK:
			push_warning("Threaded load request failed (%s), falling back to sync load: %s" % [err, scene_path])
			return load(scene_path) as PackedScene

	var elapsed: float = 0.0
	var progress: Array = []
	var tree: SceneTree = get_tree()

	while true:
		if not is_inside_tree() or tree == null:
			return null

		status = ResourceLoader.load_threaded_get_status(scene_path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_target_progress = 100.0
			if is_instance_valid(loading_panel) and loading_panel.visible and is_instance_valid(progress_bar):
				progress_bar.value = 100.0
				await tree.process_frame
			return ResourceLoader.load_threaded_get(scene_path) as PackedScene
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Threaded load failed for: " + scene_path)
			return load(scene_path) as PackedScene

		if not progress.is_empty():
			_target_progress = maxf(_target_progress, float(progress[0]) * 100.0)

		if elapsed >= loader_show_delay and is_instance_valid(loading_panel) and not loading_panel.visible:
			_show_loading_panel()

		await tree.process_frame
		elapsed += get_process_delta_time()

	return null


func _show_loading_panel() -> void:
	if not is_instance_valid(loading_panel):
		return
	loading_panel.visible = true
	loading_panel.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(loading_panel, "modulate:a", 1.0, 0.12)


func fade_in(duration: float = 0.25, location_title: String = "", location_subtitle: String = "") -> void:
	if is_instance_valid(loading_panel):
		loading_panel.visible = false
		loading_panel.modulate.a = 0.0

	if is_instance_valid(curtain):
		curtain.material = null
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()

		if duration <= 0.0:
			curtain.color.a = 0.0
			curtain.visible = false
			curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			_fade_tween = create_tween()
			_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_fade_tween.tween_property(curtain, "color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await _fade_tween.finished
			if is_instance_valid(curtain):
				curtain.visible = false
				curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_finish_in_ui(location_title, location_subtitle)


func warp_in(
	duration: float = 0.28,
	center_uv: Vector2 = Vector2(0.5, 0.5),
	warp_color: Color = Color(0.38, 0.88, 1.0, 1.0),
	location_title: String = "",
	location_subtitle: String = ""
) -> void:
	if is_instance_valid(loading_panel):
		loading_panel.visible = false
		loading_panel.modulate.a = 0.0

	if is_instance_valid(curtain):
		var mat := _ensure_warp_material(center_uv, warp_color)
		mat.set_shader_parameter("progress", 1.0)
		curtain.color = Color(0.025, 0.022, 0.055, 1.0)
		curtain.material = mat
		curtain.visible = true

		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()

		if duration > 0.0:
			_fade_tween = create_tween()
			_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_fade_tween.tween_method(_set_warp_progress, 1.0, 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			await _fade_tween.finished

		if is_instance_valid(curtain):
			curtain.material = null
			curtain.color = Color(0.03, 0.03, 0.05, 0.0)
			curtain.visible = false
			curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_finish_in_ui(location_title, location_subtitle)


func show_biome_unlock_banner(zone_name: String, accent_color: Color = Color(1.0, 0.85, 0.35, 1.0)) -> void:
	if not is_instance_valid(banner_panel) or not is_instance_valid(banner_label) or zone_name.is_empty():
		return

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()

	banner_label.text = "%s UNSEALED" % zone_name.to_upper()
	banner_label.add_theme_color_override("font_color", accent_color)
	if is_instance_valid(subtitle_label):
		subtitle_label.text = "The way forward is open — and reachable from Town"
		subtitle_label.visible = true
	banner_panel.reset_size()
	banner_panel.visible = true
	banner_panel.modulate.a = 0.0

	_banner_tween = create_tween()
	_banner_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_banner_tween.tween_property(banner_panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(2.5)
	_banner_tween.tween_property(banner_panel, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_banner_tween.tween_callback(_hide_banner)


func show_location_banner(title: String, subtitle: String = "") -> void:
	if not is_instance_valid(banner_panel) or not is_instance_valid(banner_label) or title.is_empty():
		return
	banner_label.remove_theme_color_override("font_color")

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()

	var main_text: String = title
	var sub_text: String = subtitle
	if sub_text.is_empty() and main_text.contains("\n"):
		var parts: PackedStringArray = main_text.split("\n", false, 1)
		main_text = parts[0]
		if parts.size() > 1:
			sub_text = parts[1]

	banner_label.text = main_text
	if is_instance_valid(subtitle_label):
		subtitle_label.text = sub_text
		subtitle_label.visible = not sub_text.is_empty()
	banner_panel.reset_size()
	banner_panel.visible = true
	banner_panel.modulate.a = 0.0

	_banner_tween = create_tween()
	_banner_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_banner_tween.tween_property(banner_panel, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(banner_hold_seconds)
	_banner_tween.tween_property(banner_panel, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_banner_tween.tween_callback(_hide_banner)


func _hide_banner() -> void:
	if is_instance_valid(banner_panel):
		banner_panel.visible = false
