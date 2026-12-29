extends Node
## Global autoload that reads res://core/audio/ and manages SFX & BGM playback.

const SfxConfig = preload("res://core/audio/sfx_config.gd")
const MusicConfig = preload("res://core/audio/music_config.gd")

const SFX_POOL_SIZE: int = 12

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_index: int = 0
var _music_player: AudioStreamPlayer
var _music_tween: Tween = null
var _current_music_id: StringName = &""
var _base_music_id: StringName = &""
var _music_overrides: Array[Dictionary] = []
var _music_loop_active: bool = false
var _stream_cache: Dictionary = {}
var _throttle_last_msec: Dictionary = {} # StringName -> int


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i in SFX_POOL_SIZE:
		var sfx_player := AudioStreamPlayer.new()
		sfx_player.name = "SfxPlayer_%d" % i
		sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sfx_player)
		_sfx_pool.append(sfx_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

	for entry in MusicConfig.ENTRIES.values():
		if entry is Dictionary and entry.has("path"):
			_get_stream(String(entry["path"]))


func play_sfx(id: StringName, overrides: Dictionary = {}) -> AudioStreamPlayer:
	var cfg: Dictionary = SfxConfig.get_resolved(id)
	if cfg.is_empty():
		push_warning("AudioManager: unknown SFX id '%s'" % id)
		return null

	for key in overrides.keys():
		cfg[key] = overrides[key]

	var cooldown_sec: float = float(cfg.get("cooldown_sec", 0.0))
	var max_concurrent: int = int(cfg.get("max_concurrent", 0))
	var throttle_group: StringName = StringName(cfg.get("throttle_group", id))
	var now_msec: int = Time.get_ticks_msec()
	if cooldown_sec > 0.0:
		var last_msec: int = int(_throttle_last_msec.get(throttle_group, -1000000))
		if float(now_msec - last_msec) < cooldown_sec * 1000.0:
			return null
	if max_concurrent > 0 and _count_active_in_group(throttle_group) >= max_concurrent:
		return null

	var stream: AudioStream = _get_stream(String(cfg.get("path", "")))
	if stream == null:
		return null

	var player: AudioStreamPlayer = _acquire_sfx_player()
	player.stream = stream
	player.volume_db = float(cfg.get("volume_db", 0.0))
	player.bus = StringName(cfg.get("bus", &"Master"))
	player.set_meta(&"throttle_group", throttle_group)
	if cooldown_sec > 0.0:
		_throttle_last_msec[throttle_group] = now_msec

	var pitch_min: float = float(cfg.get("pitch_min", 1.0))
	var pitch_max: float = float(cfg.get("pitch_max", 1.0))
	player.pitch_scale = randf_range(minf(pitch_min, pitch_max), maxf(pitch_min, pitch_max))
	player.play()
	return player


func play_music(id: StringName, overrides: Dictionary = {}) -> void:
	if not _music_overrides.is_empty():
		return
	_base_music_id = id
	_play_music_internal(id, overrides)


func push_music_override(key: StringName, music_id: StringName, overrides: Dictionary = {}) -> void:
	if key == &"" or music_id == &"":
		return
	if MusicConfig.get_resolved(music_id).is_empty():
		return
	for i in range(_music_overrides.size() - 1, -1, -1):
		if _music_overrides[i].get("key") == key:
			_music_overrides.remove_at(i)
	_music_overrides.append({
		"key": key,
		"music_id": music_id,
		"overrides": overrides.duplicate(true),
	})
	_play_music_internal(music_id, overrides)


func pop_music_override(key: StringName) -> void:
	if key == &"":
		return
	var removed: bool = false
	for i in range(_music_overrides.size() - 1, -1, -1):
		if _music_overrides[i].get("key") == key:
			_music_overrides.remove_at(i)
			removed = true
	if not removed:
		return
	if not _music_overrides.is_empty():
		var top: Dictionary = _music_overrides[_music_overrides.size() - 1]
		_play_music_internal(top.get("music_id", &""), top.get("overrides", {}))
	elif _base_music_id != &"":
		_play_music_internal(_base_music_id, {})
	else:
		stop_music()


func clear_music_overrides() -> void:
	_music_overrides.clear()


func _play_music_internal(id: StringName, overrides: Dictionary = {}) -> void:
	var cfg: Dictionary = MusicConfig.get_resolved(id)
	if cfg.is_empty():
		push_warning("AudioManager: unknown Music id '%s'" % id)
		return

	for key in overrides.keys():
		cfg[key] = overrides[key]

	if _current_music_id == id and _music_player.playing:
		return

	var stream: AudioStream = _get_stream(String(cfg.get("path", "")))
	if stream == null:
		return

	var should_loop: bool = bool(cfg.get("loop", true))
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED

	_kill_music_tween()
	_current_music_id = id
	_music_loop_active = should_loop
	_music_player.stream = stream
	_music_player.bus = StringName(cfg.get("bus", &"Master"))

	var target_db: float = float(cfg.get("volume_db", -8.0))
	var fade_in: float = float(cfg.get("fade_in", 0.0))
	if fade_in > 0.0:
		_music_player.volume_db = -30.0
		_music_player.play()
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", target_db, fade_in)
	else:
		_music_player.volume_db = target_db
		_music_player.play()


func get_current_music_id() -> StringName:
	return _current_music_id


func set_music_paused(paused: bool) -> void:
	if is_instance_valid(_music_player):
		_music_player.stream_paused = paused


func is_music_paused() -> bool:
	return is_instance_valid(_music_player) and _music_player.stream_paused


func stop_music(fade_out_seconds: float = -1.0) -> void:
	_base_music_id = &""
	_music_overrides.clear()
	if _current_music_id == &"" and not _music_player.playing:
		return

	var fade_out: float = fade_out_seconds
	if fade_out < 0.0 and _current_music_id != &"":
		var cfg: Dictionary = MusicConfig.get_resolved(_current_music_id)
		fade_out = float(cfg.get("fade_out", 0.0))

	_current_music_id = &""
	_music_loop_active = false
	_kill_music_tween()

	if fade_out > 0.0 and _music_player.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_out)
		_music_tween.tween_callback(_stop_music_immediate)
	else:
		_stop_music_immediate()


func _stop_music_immediate() -> void:
	if is_instance_valid(_music_player) and _music_player.playing:
		_music_player.stop()


func _on_music_finished() -> void:
	if _music_loop_active and _current_music_id != &"" and is_instance_valid(_music_player) and _music_player.stream != null:
		_music_player.play()


func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null


func _count_active_in_group(group: StringName) -> int:
	var count: int = 0
	for player in _sfx_pool:
		if player.playing and player.get_meta(&"throttle_group", &"") == group:
			count += 1
	return count


func _acquire_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_pool:
		if not player.playing:
			return player
	var fallback: AudioStreamPlayer = _sfx_pool[_sfx_pool_index]
	_sfx_pool_index = (_sfx_pool_index + 1) % _sfx_pool.size()
	return fallback


func _get_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	var loaded: AudioStream = null
	if ResourceLoader.exists(path):
		loaded = load(path) as AudioStream
	if loaded == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if path.ends_with(".ogg"):
			loaded = AudioStreamOggVorbis.load_from_file(abs_path)
		elif path.ends_with(".wav"):
			loaded = AudioStreamWAV.load_from_file(abs_path)
	if loaded == null:
		push_warning("AudioManager: failed to load audio stream at '%s'" % path)
		return null
	_stream_cache[path] = loaded
	return loaded
