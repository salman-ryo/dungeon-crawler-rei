extends Control
class_name FishingUI

const UINav = preload("res://ui/common/ui_nav.gd")
## Bottom-center fishing HUD, oscillating throw-power bar, bait selector, and timing-bar minigame.
## Phases: CASTING -> WAITING -> BITE -> REELING -> RESULT.

const PlayerScript = preload("res://entities/player/player.gd")
const WeaponData = preload("res://items/weapon_data.gd")
const FishData = preload("res://items/fish_data.gd")
const BaitData = preload("res://items/bait_data.gd")
const FishRegistry = preload("res://items/fish_registry.gd")
const MenuThemeScript = preload("res://ui/common/player_menu_theme.gd")
const TimingBarScript = preload("res://ui/modals/fishing_timing_bar.gd")
const WaterFishHelper = preload("res://world/props/water_fish_helper.gd")

signal fishing_started
signal fishing_ended(caught_fish: FishData)
signal visibility_toggled(is_open: bool)

enum State {
	IDLE,
	CASTING,
	WAITING,
	BITE,
	REELING,
	RESULT,
}

const BITE_WINDOW_SEC: float = 1.75
const GRIP_MAX: float = 100.0
const PHASE_INPUT_GUARD_SEC: float = 0.14

const WORD_POOLS: Dictionary = {
	0: ["FISH", "FIN", "SWIM", "HOOK"],                        # Common: short & in order!
	1: ["FISH", "CATCH", "REEL", "POND"],                      # Uncommon: 1 light swap
	2: ["TROUT", "RIVER", "SCALE", "CATCH"],                   # Rare: 5 letters, jumbled
	3: ["SPLASH", "ANGLER", "HOOKED", "STRIKE"],               # Epic: 6 letters, jumbled
	4: ["SERPENT", "CURRENT", "TEMPEST", "HUNTERS"],           # Legendary: 7 letters, jumbled
}

@onready var main_panel: PanelContainer = $MainPanel
@onready var title_icon: TextureRect = $MainPanel/Margin/Root/HeaderRow/TitleIcon
@onready var title_label: Label = $MainPanel/Margin/Root/HeaderRow/TitleLabel
@onready var bait_button: Button = $MainPanel/Margin/Root/HeaderRow/BaitButton
@onready var status_badge: Label = $MainPanel/Margin/Root/HeaderRow/StatusBadge
@onready var status_label: Label = $MainPanel/Margin/Root/StatusLabel
@onready var bite_bar: ProgressBar = $MainPanel/Margin/Root/BiteBar
@onready var timing_bar: TimingBarScript = $MainPanel/Margin/Root/TimingBar
@onready var grip_row: HBoxContainer = $MainPanel/Margin/Root/GripRow
@onready var grip_bar: ProgressBar = $MainPanel/Margin/Root/GripRow/GripBar
@onready var result_row: HBoxContainer = $MainPanel/Margin/Root/ResultRow
@onready var result_icon_frame: PanelContainer = $MainPanel/Margin/Root/ResultRow/IconFrame
@onready var result_icon: TextureRect = $MainPanel/Margin/Root/ResultRow/IconFrame/FishIcon
@onready var result_name: Label = $MainPanel/Margin/Root/ResultRow/Info/FishName
@onready var result_meta: Label = $MainPanel/Margin/Root/ResultRow/Info/FishMeta
@onready var result_note: Label = $MainPanel/Margin/Root/ResultRow/Info/FishNote
@onready var hint_label: Label = $MainPanel/Margin/Root/HintLabel
@onready var discovery_overlay: Control = $DiscoveryOverlay
@onready var discovery_backdrop: ColorRect = $DiscoveryOverlay/Backdrop
@onready var discovery_banner: Label = $DiscoveryOverlay/CenterBox/DiscoveryBanner
@onready var discovery_sub_label: Label = $DiscoveryOverlay/CenterBox/DiscoverySubLabel
@onready var discovery_stage: Control = $DiscoveryOverlay/CenterBox/SpriteStage
@onready var discovery_glow: TextureRect = $DiscoveryOverlay/CenterBox/SpriteStage/GlowAura
@onready var discovery_fish_sprite: TextureRect = $DiscoveryOverlay/CenterBox/SpriteStage/CenterFishSprite
@onready var discovery_name_label: Label = $DiscoveryOverlay/CenterBox/DiscoveryNameLabel
@onready var discovery_info_card: PanelContainer = $DiscoveryOverlay/CenterBox/InfoCard
@onready var discovery_desc_label: Label = $DiscoveryOverlay/CenterBox/InfoCard/Margin/VBox/DescLabel
@onready var discovery_stats_label: Label = $DiscoveryOverlay/CenterBox/InfoCard/Margin/VBox/StatsLabel
@onready var discovery_hint_label: Label = $DiscoveryOverlay/CenterBox/ContinueHint

var _player: PlayerScript = null
var _active_spot: Node2D = null
var _active_rod: WeaponData = null
var _cast_dir: Vector2 = Vector2.RIGHT
var _allow_dynamic_range: bool = false
var _bite_min: float = 1.5
var _bite_max: float = 3.6

var _state: State = State.IDLE
var _fish_pool: Array[FishData] = []
var _hooked_fish: FishData = null
var _caught_fish_result: FishData = null
var _active_bait: BaitData = null
var _bait_consumed_this_cast: bool = false
var _cast_power: float = 0.0

var _input_guard: float = 0.0
var _anim_time: float = 0.0
var _bite_wait_remaining: float = 0.0
var _bite_window_remaining: float = 0.0

var _needle_pos: float = 0.0
var _needle_dir: float = 1.0
var _needle_speed: float = 0.85
var _word_target: String = "FISH"
var _word_letter_index: int = 0
var _bar_letters: Array[String] = []
var _slot_matched: Array[bool] = []
var _slot_target_order: Array[int] = [] # Maps bar_index -> which step index in _word_target it matches
var _target_bar_index: int = 0
var _hit_padding: float = 0.03
var _grip: float = GRIP_MAX
var _grip_display: float = GRIP_MAX
var _grip_miss_penalty: float = 34.0
var _grip_fill_style: StyleBoxFlat = null
var _shake_timer: float = 0.0
var _panel_base_offset_left: float = 0.0
var _panel_base_offset_right: float = 0.0
var _discovery_tween: Tween = null
var _discovery_bob_tween: Tween = null
var _showing_discovery: bool = false
var _discovery_burst: CPUParticles2D = null
var _fishing_context: Dictionary = {}


func _ready() -> void:
	add_to_group("fishing_ui")
	visible = false
	theme = MenuThemeScript.get_theme()
	if is_instance_valid(main_panel):
		MenuThemeScript.apply_bottom_safe_margin(main_panel, 256.0)
		main_panel.add_theme_stylebox_override(
			"panel",
			MenuThemeScript.make_panel_style(Color(0.065, 0.08, 0.13, 0.96), MenuThemeScript.COLOR_ACCENT_GOLD_DIM, 2, 3)
		)
		_panel_base_offset_left = main_panel.offset_left
		_panel_base_offset_right = main_panel.offset_right
	if is_instance_valid(grip_bar):
		_grip_fill_style = StyleBoxFlat.new()
		_grip_fill_style.bg_color = Color(0.32, 0.88, 0.56, 1.0)
		grip_bar.add_theme_stylebox_override("fill", _grip_fill_style)
	if is_instance_valid(discovery_overlay):
		discovery_overlay.visible = false
	if is_instance_valid(discovery_backdrop):
		discovery_backdrop.gui_input.connect(_on_discovery_backdrop_gui_input)
	if is_instance_valid(bait_button):
		bait_button.pressed.connect(_on_bait_button_pressed)
		MenuThemeScript.apply_button_styles(
			bait_button,
			Color(0.11, 0.14, 0.22, 1.0),
			Color(0.36, 0.42, 0.58, 1.0),
			Color(0.18, 0.22, 0.34, 1.0),
			MenuThemeScript.COLOR_ACCENT_GOLD,
			Color(0.09, 0.11, 0.18, 1.0),
			4, 1
		)


func bind_player(player: PlayerScript) -> void:
	_player = player
	if is_instance_valid(_player) and is_instance_valid(_player.inventory):
		if not _player.inventory.bait_changed.is_connected(_on_inventory_bait_changed):
			_player.inventory.bait_changed.connect(_on_inventory_bait_changed)


func is_open() -> bool:
	return visible and _state != State.IDLE


func get_state() -> int:
	return int(_state)


func start_fishing(
	spot: Node2D,
	fish_pool: Array[FishData],
	bite_min: float = 1.5,
	bite_max: float = 3.6,
	rod: WeaponData = null,
	cast_dir: Vector2 = Vector2.RIGHT,
	allow_dynamic_range: bool = false,
	context: Dictionary = {}
) -> bool:
	if _state != State.IDLE:
		return false
	_active_spot = spot
	_active_rod = rod
	if _active_rod == null and is_instance_valid(_player) and is_instance_valid(_player.equipment):
		_active_rod = _player.equipment.get_equipped_weapon()
	_cast_dir = cast_dir.normalized() if cast_dir.length_squared() > 0.01 else Vector2.RIGHT
	_allow_dynamic_range = allow_dynamic_range
	_bite_min = maxf(0.5, bite_min)
	_bite_max = maxf(_bite_min + 0.2, bite_max)
	_fishing_context = _build_fishing_context(context)

	_fish_pool = fish_pool.duplicate()
	if _fish_pool.is_empty():
		_fish_pool = FishRegistry.load_default_pool()
	if _fish_pool.is_empty():
		return false

	_hooked_fish = null
	_caught_fish_result = null
	_active_bait = null
	_bait_consumed_this_cast = false
	_cast_power = 0.0
	_needle_pos = 0.0
	_needle_dir = 1.0
	_needle_speed = 1.15

	if is_instance_valid(title_icon):
		title_icon.texture = _active_rod.get_display_icon() if _active_rod != null else _load_default_rod_icon()

	_refresh_bait_button()
	_set_state(State.CASTING)
	visible = true
	if is_instance_valid(_player):
		_player.set_input_enabled(false)
		if _player.has_method("set_rod_hidden_for_fishing"):
			_player.call("set_rod_hidden_for_fishing", true)
	_notify_spot_state("casting")
	fishing_started.emit()
	visibility_toggled.emit(true)
	return true


func cancel_fishing() -> void:
	if _state == State.IDLE:
		return
	_close()


func _process(delta: float) -> void:
	if _state == State.IDLE:
		return

	_anim_time += delta
	if _input_guard > 0.0:
		_input_guard = maxf(0.0, _input_guard - delta)

	if _shake_timer > 0.0 and is_instance_valid(main_panel):
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var amp: float = 3.0 * (_shake_timer / 0.2)
		var dx: float = sin(_anim_time * 70.0) * amp
		main_panel.offset_left = _panel_base_offset_left + dx
		main_panel.offset_right = _panel_base_offset_right + dx
	elif is_instance_valid(main_panel):
		main_panel.offset_left = _panel_base_offset_left
		main_panel.offset_right = _panel_base_offset_right

	if is_instance_valid(timing_bar) and timing_bar.flash_alpha > 0.0:
		timing_bar.flash_alpha = maxf(0.0, timing_bar.flash_alpha - delta * 3.0)
		timing_bar.queue_redraw()

	match _state:
		State.CASTING:
			_needle_pos += _needle_dir * _needle_speed * delta
			if _needle_pos >= 1.0:
				_needle_pos = 1.0
				_needle_dir = -1.0
			elif _needle_pos <= 0.0:
				_needle_pos = 0.0
				_needle_dir = 1.0
			timing_bar.needle_pos = _needle_pos
			timing_bar.queue_redraw()
			status_badge.text = "%d%%" % int(roundf(_needle_pos * 100.0))
			if is_instance_valid(_player) and is_instance_valid(_active_spot) and _active_spot.has_method("update_aim_preview"):
				var max_d: float = _active_rod.max_cast_distance if _active_rod != null else 60.0
				var aim_d: float = lerpf(WaterFishHelper.MIN_CAST_DISTANCE_PX, max_d, _needle_pos)
				var aim_pt: Vector2 = _player.global_position + _cast_dir * aim_d
				var surface: String = WaterFishHelper.inspect_cast_point(_player, aim_pt)
				var is_w: bool = (surface == "water")
				_active_spot.call("update_aim_preview", aim_pt, is_w)
				var aim_tag: String = "WATER ✓" if surface == "water" else ("TOO SHALLOW ✕" if surface == "too_shallow" else "GROUND ✕")
				status_label.text = "Aim: %s  (%d px)" % [aim_tag, int(roundf(aim_d))]
		State.WAITING:
			var dots: int = int(floor(_anim_time * 2.5)) % 4
			var cast_pct: int = int(roundf(_cast_power * 100.0))
			var env_tag: String = String(_fishing_context.get("display_tag", ""))
			if env_tag.is_empty():
				status_label.text = "Cast %d%%  •  Waiting for a bite%s" % [cast_pct, ".".repeat(dots)]
			else:
				status_label.text = "Cast %d%% (%s)  •  Waiting%s" % [cast_pct, env_tag, ".".repeat(dots)]
			_bite_wait_remaining -= delta
			if _bite_wait_remaining <= 0.0:
				_trigger_bite()
		State.BITE:
			_bite_window_remaining -= delta
			bite_bar.value = clampf(_bite_window_remaining / BITE_WINDOW_SEC, 0.0, 1.0)
			var pulse: float = 0.5 + 0.5 * sin(_anim_time * 16.0)
			title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3).lerp(Color.WHITE, pulse))
			if _bite_window_remaining <= 0.0:
				_finish_escape("Too slow! The fish slipped away.")
		State.REELING:
			_needle_pos += _needle_dir * _needle_speed * delta
			if _needle_pos >= 1.0:
				_needle_pos = 1.0
				_needle_dir = -1.0
			elif _needle_pos <= 0.0:
				_needle_pos = 0.0
				_needle_dir = 1.0
			timing_bar.needle_pos = _needle_pos
			timing_bar.anim_time = _anim_time
			timing_bar.queue_redraw()
			_grip_display = move_toward(_grip_display, _grip, 140.0 * delta)
			_refresh_grip_bar()
		State.RESULT:
			if _showing_discovery:
				var wave: float = 0.5 + 0.5 * sin(_anim_time * 3.4)
				if is_instance_valid(discovery_glow):
					discovery_glow.modulate.a = 0.45 + 0.30 * wave
					var gs: float = 0.94 + 0.10 * wave
					discovery_glow.scale = Vector2(gs, gs)
				if is_instance_valid(discovery_hint_label):
					discovery_hint_label.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_anim_time * 3.0))


func _unhandled_input(event: InputEvent) -> void:
	if _state == State.IDLE:
		return

	if UINav.is_cancel(event):
		get_viewport().set_input_as_handled()
		# Canceling during CASTING or WAITING keeps bait; canceling during BITE/REELING loses the hooked fish & bait.
		if _state == State.BITE or _state == State.REELING:
			_finish_escape("Line cut! The fish escaped.")
		else:
			_close()
		return

	if _input_guard > 0.0:
		return

	var is_action: bool = (
		UINav.is_confirm(event)
		or event.is_action_pressed(&"attack")
		or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_SPACE)
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	)
	if not is_action:
		return

	get_viewport().set_input_as_handled()
	match _state:
		State.CASTING:
			_lock_cast()
		State.WAITING:
			_close()
		State.BITE:
			_begin_reeling()
		State.REELING:
			_attempt_strike()
		State.RESULT:
			_close()


func _lock_cast() -> void:
	_cast_power = clampf(_needle_pos, 0.0, 1.0)
	var max_dist: float = _active_rod.max_cast_distance if _active_rod != null else 60.0
	var desired_dist: float = lerpf(WaterFishHelper.MIN_CAST_DISTANCE_PX, max_dist, _cast_power)

	var target_pos: Vector2 = _player.global_position + _cast_dir * desired_dist if is_instance_valid(_player) else Vector2.ZERO
	if _allow_dynamic_range and is_instance_valid(_player):
		var surface: String = WaterFishHelper.inspect_cast_point(_player, target_pos)
		if surface == "ground":
			if is_instance_valid(AudioManager):
				AudioManager.play_sfx(&"altar_error")
			_close()
			return
		if surface == "too_shallow":
			if is_instance_valid(AudioManager):
				AudioManager.play_sfx(&"altar_error")
			WaterFishHelper.show_head_bubble(_player, "Too shallow!")
			_close()
			return
		var fish_info: Dictionary = WaterFishHelper.has_fish_in_pond(_player, target_pos)
		_fishing_context["pond_cells"] = int(fish_info.get("pond_cells", _fishing_context.get("pond_cells", 0)))
		_fishing_context["has_fish"] = bool(fish_info.get("has_fish", true))
		_refresh_context_display_tag()
		if is_instance_valid(_active_spot) and _active_spot.has_method("start_cast_arc"):
			_active_spot.call("start_cast_arc", target_pos, 0.34)
	elif is_instance_valid(_active_spot) and _active_spot.has_method("start_cast_arc"):
		_fishing_context["has_fish"] = true
		_active_spot.call("start_cast_arc", _active_spot.global_position, 0.34)

	# Compute bite wait using rod + currently equipped bait + town weather speed modifier.
	# If the water body has no fish (e.g. a small dungeon puddle without ripples), nothing will ever bite.
	if not bool(_fishing_context.get("has_fish", true)):
		_bite_wait_remaining = 999999.0
	else:
		var equipped_bait: BaitData = _player.inventory.get_equipped_bait_item() if is_instance_valid(_player) and is_instance_valid(_player.inventory) else null
		var rod_speed: float = _active_rod.rod_bite_speed_mult if _active_rod != null else 1.0
		var bait_speed: float = equipped_bait.bite_speed_mult if equipped_bait != null else 1.0
		var weather_speed: float = maxf(0.5, float(_fishing_context.get("weather_bite_speed_mult", 1.0)))
		var total_mult: float = clampf((rod_speed * bait_speed) / weather_speed, 0.28, 1.4)
		_bite_wait_remaining = randf_range(maxf(0.45, _bite_min * total_mult), maxf(_bite_min * total_mult + 0.25, _bite_max * total_mult))

	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"fish_cast")
	_set_state(State.WAITING)
	_notify_spot_state("waiting")


func _trigger_bite() -> void:
	# Consume 1 equipped bait ONLY when a fish bites!
	_active_bait = null
	_bait_consumed_this_cast = false
	if is_instance_valid(_player) and is_instance_valid(_player.inventory):
		_active_bait = _player.inventory.consume_equipped_bait()
		_bait_consumed_this_cast = (_active_bait != null)
	_refresh_bait_button()

	# Tiered rarity formula: Rod + Bait + Cast Power + Town Weather + Pond Size!
	var rod_bonus: float = _active_rod.rod_rarity_bonus if _active_rod != null else 0.0
	var bait_bonus: float = _active_bait.rarity_boost if _active_bait != null else 0.0
	var cast_bonus: float = _cast_power * 0.45
	var weather_bonus: float = float(_fishing_context.get("weather_rarity_boost", 0.0))
	var pond_cells: int = int(_fishing_context.get("pond_cells", 0))
	var in_dungeon: bool = bool(_fishing_context.get("in_dungeon", false))
	var pond_tier: Dictionary = WaterFishHelper.get_pond_size_tier(pond_cells, in_dungeon)
	var pond_bonus: float = float(pond_tier.get("rarity_bonus", 0.0))
	var total_rarity_boost: float = rod_bonus + bait_bonus + cast_bonus + weather_bonus + pond_bonus

	_hooked_fish = FishRegistry.roll_fish_with_context(_fish_pool, {
		"rarity_boost": total_rarity_boost,
		"zone_id": String(_fishing_context.get("zone_id", "")),
		"dungeon_floor": int(_fishing_context.get("dungeon_floor", 0)),
		"pond_cells": pond_cells,
		"weather_id": String(_fishing_context.get("weather_id", "clear")),
	})
	if _hooked_fish == null:
		_finish_escape("Nothing took the bait.")
		return
	_bite_window_remaining = BITE_WINDOW_SEC
	_set_state(State.BITE)
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"fish_bite")
	_notify_spot_state("bite")


func _begin_reeling() -> void:
	if _hooked_fish == null:
		_finish_escape("The line went slack.")
		return
	var diff: float = clampf(_hooked_fish.catch_difficulty, 0.15, 0.98)
	var rod_zone: float = _active_rod.rod_zone_bonus if _active_rod != null else 0.0
	var bait_zone: float = _active_bait.zone_bonus if _active_bait != null else 0.0
	# Better rods & baits give wider forgiveness around each target letter box!
	_hit_padding = clampf(0.025 + (rod_zone + bait_zone) * 0.45, 0.02, 0.08)
	_needle_speed = lerpf(0.56, 1.05, diff)
	var rarity_int: int = clampi(int(_hooked_fish.rarity), 0, 4)
	_grip = GRIP_MAX
	_grip_display = GRIP_MAX
	# Harder/rarer fish drain more grip per slip!
	match rarity_int:
		0:
			_grip_miss_penalty = 25.0
		1:
			_grip_miss_penalty = 30.0
		2:
			_grip_miss_penalty = 34.0
		3:
			_grip_miss_penalty = 38.0
		_:
			_grip_miss_penalty = 42.0
	_refresh_grip_bar()

	_build_word_puzzle(rarity_int)
	_needle_pos = 0.0
	_needle_dir = 1.0
	timing_bar.cast_mode = false
	timing_bar.bar_letters = _bar_letters
	timing_bar.matched_slots = _slot_matched
	timing_bar.target_bar_index = _target_bar_index
	timing_bar.needle_pos = _needle_pos
	timing_bar.anim_time = _anim_time
	timing_bar.queue_redraw()

	_set_state(State.REELING)
	_update_reel_badges()


func _build_word_puzzle(rarity_int: int) -> void:
	var pool: Array = WORD_POOLS.get(rarity_int, WORD_POOLS[0])
	_word_target = String(pool[randi() % pool.size()]).to_upper()
	_word_letter_index = 0
	var n: int = _word_target.length()

	# Build order indices [0, 1, ..., n-1] representing which target step sits in each bar slot.
	_slot_target_order.clear()
	for i in range(n):
		_slot_target_order.append(i)

	if rarity_int == 1 and n >= 3:
		# Uncommon: gently swap one adjacent pair so it feels playful and readable.
		var swap_i: int = randi() % (n - 1)
		var tmp: int = _slot_target_order[swap_i]
		_slot_target_order[swap_i] = _slot_target_order[swap_i + 1]
		_slot_target_order[swap_i + 1] = tmp
	elif rarity_int >= 2 and n >= 3:
		# Rare / Epic / Legendary: shuffle letter positions thoroughly!
		for i in range(n - 1, 0, -1):
			var j: int = randi() % (i + 1)
			var tmp: int = _slot_target_order[i]
			_slot_target_order[i] = _slot_target_order[j]
			_slot_target_order[j] = tmp
		# Guarantee it's actually jumbled (not accidentally left in order).
		var in_order: bool = true
		for i in range(n):
			if _slot_target_order[i] != i:
				in_order = false
				break
		if in_order:
			var t0: int = _slot_target_order[0]
			_slot_target_order[0] = _slot_target_order[n - 1]
			_slot_target_order[n - 1] = t0

	_bar_letters.clear()
	_slot_matched.clear()
	for slot_idx in range(n):
		var step_idx: int = _slot_target_order[slot_idx]
		_bar_letters.append(_word_target.substr(step_idx, 1))
		_slot_matched.append(false)

	_target_bar_index = _find_bar_index_for_step(0)


func _find_bar_index_for_step(step_idx: int) -> int:
	for slot_idx in range(_slot_target_order.size()):
		if _slot_target_order[slot_idx] == step_idx:
			return slot_idx
	return -1


func _attempt_strike() -> void:
	if _target_bar_index < 0 or _target_bar_index >= _bar_letters.size():
		return
	var bounds: Vector2 = timing_bar.get_slot_bounds(_target_bar_index)
	var lo: float = bounds.x - _hit_padding
	var hi: float = bounds.y + _hit_padding
	if _needle_pos >= lo and _needle_pos <= hi:
		_slot_matched[_target_bar_index] = true
		_word_letter_index += 1
		timing_bar.matched_slots = _slot_matched
		timing_bar.flash_color = Color(0.4, 1.0, 0.65)
		timing_bar.flash_alpha = 0.35

		if _word_letter_index >= _word_target.length():
			timing_bar.target_bar_index = -1
			timing_bar.queue_redraw()
			_finish_catch()
		else:
			if is_instance_valid(AudioManager):
				var pitch_step: float = 1.0 + float(_word_letter_index) * 0.08
				AudioManager.play_sfx(&"fish_hit_zone", {"pitch_min": pitch_step, "pitch_max": pitch_step + 0.03})
			_grip = minf(GRIP_MAX, _grip + 6.0)
			_target_bar_index = _find_bar_index_for_step(_word_letter_index)
			timing_bar.target_bar_index = _target_bar_index
			_needle_speed *= 1.06
			# On Rare+ fish, flip needle direction on hit to keep players on their toes!
			if _hooked_fish != null and int(_hooked_fish.rarity) >= 2 and randf() < 0.55:
				_needle_dir = -_needle_dir
			timing_bar.queue_redraw()
			_update_reel_badges()
	else:
		_grip = maxf(0.0, _grip - _grip_miss_penalty)
		_shake_timer = 0.2
		timing_bar.flash_color = Color(1.0, 0.35, 0.35)
		timing_bar.flash_alpha = 0.45
		timing_bar.queue_redraw()
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"fish_escape")
		if _grip <= 0.0:
			_grip_display = 0.0
			_refresh_grip_bar()
			_finish_escape("Lost your grip! It broke free!")
		else:
			_update_reel_badges()
			status_label.text = "Slip! Missed '%s' — hold tight!" % _word_target.substr(_word_letter_index, 1)


func _refresh_grip_bar() -> void:
	if is_instance_valid(grip_bar):
		grip_bar.value = clampf(_grip_display, 0.0, GRIP_MAX)
	if _grip_fill_style != null:
		var pct: float = _grip_display / GRIP_MAX
		if pct > 0.60:
			_grip_fill_style.bg_color = Color(0.32, 0.88, 0.56, 1.0)
		elif pct > 0.30:
			_grip_fill_style.bg_color = Color(0.98, 0.72, 0.24, 1.0)
		else:
			_grip_fill_style.bg_color = Color(0.98, 0.34, 0.32, 1.0)


func _update_reel_badges() -> void:
	var progress := ""
	for i in range(_word_target.length()):
		var ch: String = _word_target.substr(i, 1)
		if i < _word_letter_index:
			progress += ch + " "
		elif i == _word_letter_index:
			progress += "[" + ch + "] "
		else:
			progress += ch.to_lower() + " "
	status_badge.text = "GRIP %d%%" % int(roundf(_grip))
	status_label.text = "Spell:  %s" % progress.strip_edges()


func _finish_catch() -> void:
	var fish: FishData = _hooked_fish
	_caught_fish_result = fish
	var size_cm: float = fish.roll_size_cm()
	var added_ok: bool = false
	if is_instance_valid(_player) and is_instance_valid(_player.inventory):
		var leftover: int = _player.inventory.add_item(fish, 1)
		added_ok = (leftover == 0)

	if is_instance_valid(AudioManager):
		if int(fish.rarity) >= int(ItemData.Rarity.RARE):
			AudioManager.play_sfx(&"fish_catch_rare")
		else:
			AudioManager.play_sfx(&"fish_catch")

	var rec: Dictionary = {}
	if is_instance_valid(RecordsManager):
		rec = RecordsManager.record_fish_catch(fish, size_cm)
	var is_new_species: bool = bool(rec.get("is_new_species", true))
	var is_new_size_record: bool = bool(rec.get("is_new_size_record", false))

	if not is_new_species:
		if is_instance_valid(_player):
			var msg: String = "Caught %s! (%.1f cm)" % [fish.display_name, size_cm]
			if not added_ok:
				msg = "Bag full! (%s)" % fish.display_name
			elif is_new_size_record:
				msg = "New Best! %s (%.1f cm)" % [fish.display_name, size_cm]
			WaterFishHelper.show_head_bubble(_player, msg)
		_close()
		return

	var rc: Color = fish.get_display_color()
	_showing_discovery = true
	if is_instance_valid(main_panel):
		main_panel.visible = false

	var diff_tag: String = fish.get_difficulty_label()
	var rarity_tag: String = fish.get_display_tag()
	if is_instance_valid(discovery_banner):
		discovery_banner.text = "NEW FISH RECORD!"
	if is_instance_valid(discovery_sub_label):
		discovery_sub_label.text = "%s  •  %.1f cm  •  %s" % [rarity_tag.to_upper(), size_cm, diff_tag]
		discovery_sub_label.add_theme_color_override("font_color", rc)
	if is_instance_valid(discovery_fish_sprite):
		discovery_fish_sprite.texture = fish.get_display_icon()
	if is_instance_valid(discovery_name_label):
		discovery_name_label.text = fish.display_name
		discovery_name_label.add_theme_color_override("font_color", rc)
	if is_instance_valid(discovery_info_card):
		discovery_info_card.add_theme_stylebox_override(
			"panel",
			MenuThemeScript.make_panel_style(Color(0.055, 0.075, 0.145, 0.92), rc, 2, 8)
		)
	if is_instance_valid(discovery_desc_label):
		discovery_desc_label.text = fish.description if not fish.description.is_empty() else "A newly discovered aquatic species."
	if is_instance_valid(discovery_stats_label):
		var stat_parts: Array[String] = []
		if fish.restore_hp > 0:
			stat_parts.append("+%d HP" % fish.restore_hp)
		if fish.restore_mp > 0:
			stat_parts.append("+%d MP" % fish.restore_mp)
		stat_parts.append("Sell %dG" % fish.get_sell_price())
		stat_parts.append("Recorded & Added to Bag!" if added_ok else "Recorded! (Bag full)")
		discovery_stats_label.text = "  •  ".join(stat_parts)
		discovery_stats_label.add_theme_color_override("font_color", Color(0.58, 0.94, 0.72) if added_ok else Color(1.0, 0.65, 0.45))

	_set_state(State.RESULT)
	_notify_spot_state("result")
	_play_first_catch_animation(rc)


func _finish_escape(reason: String) -> void:
	_showing_discovery = false
	if is_instance_valid(main_panel):
		main_panel.visible = true
	if is_instance_valid(discovery_overlay):
		discovery_overlay.visible = false
	_caught_fish_result = null
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"fish_escape")
	title_label.text = "ESCAPED"
	title_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.48))
	status_badge.text = ""
	result_icon_frame.add_theme_stylebox_override(
		"panel",
		MenuThemeScript.make_panel_style(Color(0.09, 0.10, 0.15, 0.9), Color(0.42, 0.34, 0.38, 1.0), 1, 2)
	)
	result_icon.texture = null
	result_icon.visible = false
	result_name.text = reason
	result_name.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_PRIMARY)
	if _bait_consumed_this_cast and _active_bait != null:
		result_meta.text = "Lost 1 %s." % _active_bait.display_name
		result_note.text = "Better luck on the next cast!"
		result_note.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))
	else:
		result_meta.text = "Better luck on the next cast!"
		result_note.text = ""
	_set_state(State.RESULT)
	_notify_spot_state("idle")


func _set_state(next: State) -> void:
	_state = next
	_input_guard = PHASE_INPUT_GUARD_SEC

	status_label.visible = (next == State.CASTING or next == State.WAITING or next == State.BITE or next == State.REELING)
	bite_bar.visible = (next == State.BITE)
	timing_bar.visible = (next == State.CASTING or next == State.REELING)
	if is_instance_valid(grip_row):
		grip_row.visible = (next == State.REELING)
	result_row.visible = (next == State.RESULT)
	if is_instance_valid(grip_bar):
		_grip_fill_style = StyleBoxFlat.new()
		_grip_fill_style.bg_color = Color(0.32, 0.88, 0.56, 1.0)
		grip_bar.add_theme_stylebox_override("fill", _grip_fill_style)
	if is_instance_valid(discovery_overlay):
		discovery_overlay.visible = false
	if is_instance_valid(discovery_backdrop):
		discovery_backdrop.gui_input.connect(_on_discovery_backdrop_gui_input)
	if is_instance_valid(bait_button):
		bait_button.visible = (next == State.CASTING or next == State.WAITING)
		bait_button.disabled = (next != State.CASTING)

	match next:
		State.CASTING:
			var rod_name: String = _active_rod.display_name if _active_rod != null else "Fishing Rod"
			title_label.text = rod_name.to_upper()
			title_label.add_theme_color_override("font_color", _active_rod.get_display_color() if _active_rod != null else MenuThemeScript.COLOR_ACCENT_GOLD)
			timing_bar.cast_mode = true
			timing_bar.needle_pos = _needle_pos
			timing_bar.queue_redraw()
			status_badge.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
			status_badge.text = "0%"
			status_label.text = "Tap to set throw distance (farther = rarer fish!)"
			hint_label.text = "Space / G / Click: Cast   •   Esc: Cancel"
		State.WAITING:
			title_label.text = "FISHING"
			title_label.add_theme_color_override("font_color", MenuThemeScript.COLOR_ACCENT_GOLD)
			status_badge.text = ""
			status_label.text = "Waiting for a bite..."
			hint_label.text = "Esc: Cancel (keeps bait)"
		State.BITE:
			title_label.text = "BITE!"
			status_badge.text = "!"
			status_badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
			status_label.text = "A fish took the bait! Strike now!" if _bait_consumed_this_cast else "A fish is biting! Strike now!"
			hint_label.text = "Space / G / Click: Hook!"
			bite_bar.value = 1.0
		State.REELING:
			title_label.text = "SPELL TO REEL!"
			title_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.72))
			status_badge.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)
			hint_label.text = "Space / G / Click on the glowing letter   •   Esc: Give up"
			_notify_spot_state("reeling")
		State.RESULT:
			hint_label.text = "Space / G / Click / Esc: Close"


func _on_bait_button_pressed() -> void:
	if _state != State.CASTING:
		return
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory):
		return
	_player.inventory.cycle_equipped_bait(1)
	_refresh_bait_button()
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(&"consume_fish", {"volume_db": -12.0, "pitch_min": 1.25, "pitch_max": 1.35})


func _on_inventory_bait_changed(_bait_id: StringName) -> void:
	if is_open():
		_refresh_bait_button()


func _refresh_bait_button() -> void:
	if not is_instance_valid(bait_button):
		return
	if not is_instance_valid(_player) or not is_instance_valid(_player.inventory):
		bait_button.text = "Bait: None"
		return
	var b: BaitData = _player.inventory.get_equipped_bait_item()
	if b == null:
		bait_button.text = "Bait: None ▾"
		bait_button.add_theme_color_override("font_color", MenuThemeScript.COLOR_TEXT_SECONDARY)
	else:
		var cnt: int = _player.inventory.get_equipped_bait_count()
		bait_button.text = "%s (%d) ▾" % [b.display_name.replace(" Bait", ""), cnt]
		bait_button.add_theme_color_override("font_color", b.get_display_color())


func _load_default_rod_icon() -> Texture2D:
	var rod_path := "res://assets/art/items/fish/fishing_rod.png"
	if ResourceLoader.exists(rod_path):
		return load(rod_path) as Texture2D
	var img := Image.load_from_file(ProjectSettings.globalize_path(rod_path))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


func _notify_spot_state(spot_state: String) -> void:
	if is_instance_valid(_active_spot) and _active_spot.has_method("set_fishing_state"):
		_active_spot.call("set_fishing_state", spot_state)


func _close() -> void:
	_stop_discovery_animations()
	_showing_discovery = false
	if is_instance_valid(discovery_overlay):
		discovery_overlay.visible = false
	if is_instance_valid(main_panel):
		main_panel.visible = true
	var caught := _caught_fish_result
	_state = State.IDLE
	visible = false
	_notify_spot_state("idle")
	_active_spot = null
	_active_rod = null
	_hooked_fish = null
	_caught_fish_result = null
	_active_bait = null
	_bait_consumed_this_cast = false
	if is_instance_valid(_player) and not _player.is_dead():
		if _player.has_method("set_rod_hidden_for_fishing"):
			_player.call("set_rod_hidden_for_fishing", false)
		_player.set_input_enabled(true)
	visibility_toggled.emit(false)
	fishing_ended.emit(caught)


func _on_discovery_backdrop_gui_input(event: InputEvent) -> void:
	if _state != State.RESULT or not _showing_discovery or _input_guard > 0.0:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_close()


func _play_first_catch_animation(rarity_color: Color = Color(1.0, 0.88, 0.42)) -> void:
	_stop_discovery_animations()
	if not is_instance_valid(discovery_overlay):
		return
	discovery_overlay.visible = true
	discovery_overlay.modulate.a = 0.0

	if is_instance_valid(discovery_backdrop) and discovery_backdrop.material is ShaderMaterial:
		var mat := discovery_backdrop.material as ShaderMaterial
		mat.set_shader_parameter("spotlight_color", rarity_color)
		mat.set_shader_parameter("spotlight_radius", 0.02)
		mat.set_shader_parameter("spotlight_intensity", 0.0)

	if is_instance_valid(discovery_glow):
		var glow_sz := discovery_glow.size if discovery_glow.size.x > 0.0 else Vector2(330.0, 330.0)
		discovery_glow.pivot_offset = glow_sz * 0.5
		discovery_glow.scale = Vector2(0.45, 0.45)
		discovery_glow.modulate = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.0)

	var fish_base_y: float = 29.0
	if is_instance_valid(discovery_stage) and is_instance_valid(discovery_fish_sprite):
		var stage_h: float = discovery_stage.size.y if discovery_stage.size.y > 0.0 else 250.0
		var sprite_sz: Vector2 = discovery_fish_sprite.size if discovery_fish_sprite.size.x > 0.0 else Vector2(192.0, 192.0)
		fish_base_y = (stage_h - sprite_sz.y) * 0.5
		discovery_fish_sprite.pivot_offset = sprite_sz * 0.5
		discovery_fish_sprite.position.y = fish_base_y + 110.0
		discovery_fish_sprite.scale = Vector2(0.25, 0.25)
		discovery_fish_sprite.rotation = -0.35
		discovery_fish_sprite.modulate = Color(1.9, 1.9, 1.9, 0.0)

	if is_instance_valid(discovery_banner):
		discovery_banner.modulate.a = 0.0
	if is_instance_valid(discovery_sub_label):
		discovery_sub_label.modulate.a = 0.0
	if is_instance_valid(discovery_name_label):
		discovery_name_label.modulate.a = 0.0
	if is_instance_valid(discovery_info_card):
		discovery_info_card.modulate.a = 0.0
		discovery_info_card.pivot_offset = discovery_info_card.size * 0.5
		discovery_info_card.scale = Vector2(0.92, 0.92)
	if is_instance_valid(discovery_hint_label):
		discovery_hint_label.modulate.a = 0.0

	_spawn_discovery_burst(rarity_color)

	_discovery_tween = create_tween()
	_discovery_tween.set_parallel(true)
	_discovery_tween.tween_property(discovery_overlay, "modulate:a", 1.0, 0.22)

	if is_instance_valid(discovery_backdrop) and discovery_backdrop.material is ShaderMaterial:
		var mat_id: int = (discovery_backdrop.material as ShaderMaterial).get_instance_id()
		_discovery_tween.tween_method(func(v: float) -> void:
			var m := instance_from_id(mat_id) as ShaderMaterial
			if is_instance_valid(m):
				m.set_shader_parameter("spotlight_radius", v)
		, 0.02, 0.28, 0.52).set_delay(0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_discovery_tween.tween_method(func(v: float) -> void:
			var m := instance_from_id(mat_id) as ShaderMaterial
			if is_instance_valid(m):
				m.set_shader_parameter("spotlight_intensity", v)
		, 0.0, 1.0, 0.45).set_delay(0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if is_instance_valid(discovery_glow):
		_discovery_tween.tween_property(discovery_glow, "modulate:a", 0.65, 0.45).set_delay(0.10)
		_discovery_tween.tween_property(discovery_glow, "scale", Vector2.ONE, 0.55).set_delay(0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_instance_valid(discovery_fish_sprite):
		_discovery_tween.tween_property(discovery_fish_sprite, "position:y", fish_base_y - 16.0, 0.26).set_delay(0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_discovery_tween.tween_property(discovery_fish_sprite, "position:y", fish_base_y, 0.22).set_delay(0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_discovery_tween.tween_property(discovery_fish_sprite, "scale", Vector2.ONE, 0.48).set_delay(0.06).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_discovery_tween.tween_property(discovery_fish_sprite, "rotation", 0.0, 0.42).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_discovery_tween.tween_property(discovery_fish_sprite, "modulate", Color.WHITE, 0.36).set_delay(0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if is_instance_valid(discovery_banner):
		_discovery_tween.tween_property(discovery_banner, "modulate:a", 1.0, 0.28).set_delay(0.14)
	if is_instance_valid(discovery_sub_label):
		_discovery_tween.tween_property(discovery_sub_label, "modulate:a", 1.0, 0.28).set_delay(0.20)
	if is_instance_valid(discovery_name_label):
		_discovery_tween.tween_property(discovery_name_label, "modulate:a", 1.0, 0.28).set_delay(0.24)
	if is_instance_valid(discovery_info_card):
		_discovery_tween.tween_property(discovery_info_card, "modulate:a", 1.0, 0.30).set_delay(0.28)
		_discovery_tween.tween_property(discovery_info_card, "scale", Vector2.ONE, 0.32).set_delay(0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(discovery_hint_label):
		_discovery_tween.tween_property(discovery_hint_label, "modulate:a", 1.0, 0.30).set_delay(0.45)

	_discovery_tween.chain().tween_callback(_start_discovery_bob.bind(fish_base_y))


func _spawn_discovery_burst(rarity_color: Color) -> void:
	if is_instance_valid(_discovery_burst):
		_discovery_burst.queue_free()
		_discovery_burst = null
	if not is_instance_valid(discovery_stage):
		return
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	var p := CPUParticles2D.new()
	p.texture = tex
	var stage_sz: Vector2 = discovery_stage.size if discovery_stage.size.x > 0.0 else Vector2(360.0, 250.0)
	p.position = stage_sz * 0.5
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 28
	p.lifetime = 0.85
	p.spread = 180.0
	p.gravity = Vector2(0.0, 140.0)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 220.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	p.color = rarity_color.lerp(Color.WHITE, 0.35)
	discovery_stage.add_child(p)
	p.emitting = true
	_discovery_burst = p


func _start_discovery_bob(fish_base_y: float = 0.0) -> void:
	if _state != State.RESULT or not _showing_discovery or not is_instance_valid(discovery_fish_sprite):
		return
	if is_instance_valid(_discovery_bob_tween):
		_discovery_bob_tween.kill()
	discovery_fish_sprite.pivot_offset = discovery_fish_sprite.size * 0.5
	_discovery_bob_tween = create_tween()
	_discovery_bob_tween.set_loops()
	_discovery_bob_tween.tween_property(discovery_fish_sprite, "position:y", fish_base_y - 8.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_discovery_bob_tween.parallel().tween_property(discovery_fish_sprite, "rotation", 0.05, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_discovery_bob_tween.tween_property(discovery_fish_sprite, "position:y", fish_base_y + 4.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_discovery_bob_tween.parallel().tween_property(discovery_fish_sprite, "rotation", -0.05, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_discovery_animations() -> void:
	if is_instance_valid(_discovery_tween):
		_discovery_tween.kill()
		_discovery_tween = null
	if is_instance_valid(_discovery_bob_tween):
		_discovery_bob_tween.kill()
		_discovery_bob_tween = null
	if is_instance_valid(_discovery_burst):
		_discovery_burst.queue_free()
		_discovery_burst = null
	if is_instance_valid(discovery_fish_sprite):
		discovery_fish_sprite.scale = Vector2.ONE
		discovery_fish_sprite.rotation = 0.0
		discovery_fish_sprite.modulate = Color.WHITE
	if is_instance_valid(discovery_info_card):
		discovery_info_card.scale = Vector2.ONE


func _build_fishing_context(extra: Dictionary) -> Dictionary:
	var in_dungeon: bool = false
	var zone_id: String = "town"
	var dungeon_floor: int = 0
	var dm := get_node_or_null("/root/DungeonManager")
	if is_instance_valid(dm) and bool(dm.get("is_in_dungeon")):
		in_dungeon = true
		dungeon_floor = maxi(1, int(dm.get("current_floor")))
		var az: Variant = dm.get("active_zone")
		if az != null and az.get("zone_id") != null:
			zone_id = String(az.get("zone_id"))

	var weather_mods: Dictionary = {
		"weather_id": "underground" if in_dungeon else "clear",
		"weather_name": "Underground" if in_dungeon else "Clear",
		"bite_speed_mult": 1.0,
		"rarity_boost": 0.0,
		"size_mult": 1.0,
	}
	var wm := get_node_or_null("/root/WeatherManager")
	if is_instance_valid(wm) and wm.has_method("get_fishing_modifiers"):
		weather_mods = wm.call("get_fishing_modifiers", in_dungeon) as Dictionary

	var ctx: Dictionary = {
		"in_dungeon": in_dungeon,
		"zone_id": zone_id,
		"dungeon_floor": dungeon_floor,
		"pond_cells": int(extra.get("pond_cells", 0)),
		"weather_id": String(weather_mods.get("weather_id", "clear")),
		"weather_name": String(weather_mods.get("weather_name", "Clear")),
		"weather_bite_speed_mult": float(weather_mods.get("bite_speed_mult", 1.0)),
		"weather_rarity_boost": float(weather_mods.get("rarity_boost", 0.0)),
		"display_tag": "",
	}
	_fishing_context = ctx
	_refresh_context_display_tag()
	return _fishing_context


func _refresh_context_display_tag() -> void:
	var in_dungeon: bool = bool(_fishing_context.get("in_dungeon", false))
	if in_dungeon:
		var floor_num: int = maxi(1, int(_fishing_context.get("dungeon_floor", 1)))
		var pond_cells: int = int(_fishing_context.get("pond_cells", 0))
		var tier: Dictionary = WaterFishHelper.get_pond_size_tier(pond_cells, true)
		var tier_label: String = String(tier.get("label", ""))
		_fishing_context["display_tag"] = "F%d • %s" % [floor_num, tier_label] if not tier_label.is_empty() else "F%d" % floor_num
	else:
		var w_name: String = String(_fishing_context.get("weather_name", "Clear"))
		_fishing_context["display_tag"] = w_name if w_name != "Clear" else ""
