extends Node2D
class_name FishingSpot
## Interactive shoreline/pier fishing spot with animated water ripples,
## bobber, curved fishing rod + line visuals, and a bite exclamation indicator.

const InteractPromptHelperScript = preload("res://ui/interact_prompt_helper.gd")
const FishData = preload("res://items/fish_data.gd")
const FishRegistry = preload("res://items/fish_registry.gd")

@export var prompt_verb: String = "Fish"
## Offset from this node (player standing spot on pier/bank) to open water where ripples & bobber float.
@export var water_offset: Vector2 = Vector2(56.0, 0.0)
@export var fish_pool: Array[FishData] = []
@export var bite_time_min: float = 1.5
@export var bite_time_max: float = 3.6
@export var ripple_texture: Texture2D = null
@export var bobber_texture: Texture2D = null
@export_file("*.png") var ripple_texture_path: String = "res://assets/art/props/fishing_spot/fishing_ripple_sheet.png"
@export_file("*.png") var bobber_texture_path: String = "res://assets/art/props/fishing_spot/fishing_bobber.png"

@onready var interaction_area: Area2D = $InteractionArea
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var ripple_sprite: AnimatedSprite2D = $RippleSprite
@onready var bobber_sprite: Sprite2D = $BobberSprite
@onready var bite_badge: Label = $BiteBadge

var _player_in_range: bool = false
var _player_ref: Node2D = null
var _prompt_base_y: float = 0.0
var _time: float = 0.0
var _fishing_state: String = "idle"
var _is_fishing_here: bool = false


func _ready() -> void:
	_setup_ripple_animation()
	if is_instance_valid(ripple_sprite):
		ripple_sprite.position = water_offset
	if is_instance_valid(bobber_sprite):
		bobber_sprite.position = water_offset + Vector2(0.0, -3.0)
		var b_tex := _load_texture_safe(bobber_texture, bobber_texture_path)
		if b_tex != null:
			bobber_sprite.texture = b_tex
		bobber_sprite.visible = false
	if is_instance_valid(bite_badge):
		bite_badge.position = water_offset + Vector2(-4.0, -24.0)
		bite_badge.visible = false
	if is_instance_valid(prompt_label):
		prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb)
	if is_instance_valid(prompt_panel):
		_prompt_base_y = prompt_panel.position.y
		prompt_panel.visible = false
	if is_instance_valid(interaction_area):
		interaction_area.collision_layer = 0
		interaction_area.collision_mask = 2
		interaction_area.body_entered.connect(_on_body_entered)
		interaction_area.body_exited.connect(_on_body_exited)


func _load_texture_safe(tex: Texture2D, path: String) -> Texture2D:
	if tex != null:
		return tex
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded := load(path) as Texture2D
		if loaded != null:
			return loaded
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


func _setup_ripple_animation() -> void:
	if not is_instance_valid(ripple_sprite):
		return
	var tex: Texture2D = _load_texture_safe(ripple_texture, ripple_texture_path)
	if tex == null:
		return
	var frames := SpriteFrames.new()
	frames.add_animation(&"ripple")
	frames.set_animation_loop(&"ripple", true)
	frames.set_animation_speed(&"ripple", 2.6)
	for i in range(3):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * 16, 0, 16, 16)
		frames.add_frame(&"ripple", atlas)
	ripple_sprite.sprite_frames = frames
	ripple_sprite.play(&"ripple")


func _process(delta: float) -> void:
	_time += delta

	if is_instance_valid(prompt_panel):
		var should_show: bool = _player_in_range and not _is_fishing_here and not _is_any_overlay_open()
		prompt_panel.visible = should_show
		if should_show:
			prompt_panel.position.y = _prompt_base_y + sin(_time * 4.5) * 1.5
			if is_instance_valid(prompt_label):
				var has_rod: bool = _player_has_rod()
				prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb) if has_rod else "Equip Rod to Fish"

	if _is_fishing_here:
		if _fishing_state == "casting":
			if is_instance_valid(bobber_sprite):
				bobber_sprite.visible = false
			if is_instance_valid(bite_badge):
				bite_badge.visible = false
			queue_redraw()
			return
		var bob_y: float = sin(_time * 3.0) * 1.5
		if _fishing_state == "bite":
			bob_y = 3.5 + sin(_time * 24.0) * 2.0
		elif _fishing_state == "reeling":
			bob_y = 1.5 + sin(_time * 18.0) * 2.5
		elif _fishing_state == "result":
			bob_y = -1.0
		if is_instance_valid(bobber_sprite):
			var bob_x: float = water_offset.x + (sin(_time * 10.0) * 3.0 if _fishing_state == "reeling" else 0.0)
			bobber_sprite.position = Vector2(bob_x, water_offset.y - 3.0 + bob_y)
		if is_instance_valid(bite_badge):
			bite_badge.visible = (_fishing_state == "bite")
			if bite_badge.visible:
				bite_badge.position = water_offset + Vector2(-4.0, -24.0 + absf(sin(_time * 14.0)) * -5.0)
		if is_instance_valid(ripple_sprite):
			ripple_sprite.speed_scale = 2.8 if (_fishing_state == "bite" or _fishing_state == "reeling") else 1.25
		queue_redraw()
	else:
		if is_instance_valid(ripple_sprite):
			ripple_sprite.speed_scale = 1.0


func _draw() -> void:
	if not _is_fishing_here:
		return
	var hand_local := Vector2(0.0, -6.0)
	if is_instance_valid(_player_ref):
		hand_local = to_local(_player_ref.global_position) + Vector2(0.0, -6.0)
	var dir_sign: float = 1.0 if water_offset.x >= 0.0 else -1.0
	var rod_tip: Vector2 = hand_local + Vector2(dir_sign * 20.0, -14.0)
	if _fishing_state == "reeling":
		rod_tip += Vector2(dir_sign * 2.0, sin(_time * 20.0) * 2.5 + 3.0)
	elif _fishing_state == "bite":
		rod_tip += Vector2(dir_sign * 3.0, 4.0)

	# Fishing rod (dark outline + rod-tier color)
	var rod_col := Color(0.76, 0.50, 0.25, 1.0)
	if is_instance_valid(_player_ref) and "equipment" in _player_ref:
		var eq: Variant = _player_ref.get("equipment")
		if is_instance_valid(eq) and eq.has_method("get_equipped_weapon"):
			var w: Variant = eq.call("get_equipped_weapon")
			if w != null and "rod_color" in w:
				rod_col = w.get("rod_color")
	draw_line(hand_local, rod_tip, Color(0.12, 0.08, 0.05, 1.0), 3.0)
	draw_line(hand_local, rod_tip, rod_col, 1.5)
	if _fishing_state == "casting" or _fishing_state == "result":
		return

	# Curved line from rod tip down to bobber
	var end_pt: Vector2 = bobber_sprite.position if is_instance_valid(bobber_sprite) else water_offset
	var slack: float = 10.0
	if _fishing_state == "bite":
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


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _is_fishing_here:
		return
	if not event.is_action_pressed(&"interact"):
		return
	if _is_any_overlay_open():
		return

	if not _player_has_rod():
		if is_instance_valid(AudioManager):
			AudioManager.play_sfx(&"altar_error")
		return

	var fishing_ui: Node = _get_fishing_ui()
	if not is_instance_valid(fishing_ui) or not fishing_ui.has_method("start_fishing"):
		return

	var pool: Array[FishData] = fish_pool if not fish_pool.is_empty() else FishRegistry.load_default_pool()
	if pool.is_empty():
		return

	get_viewport().set_input_as_handled()
	_is_fishing_here = true
	if is_instance_valid(bobber_sprite):
		bobber_sprite.visible = true
	var rod_ref: Resource = null
	if is_instance_valid(_player_ref) and "equipment" in _player_ref:
		var eq: Variant = _player_ref.get("equipment")
		if is_instance_valid(eq) and eq.has_method("get_equipped_weapon"):
			rod_ref = eq.call("get_equipped_weapon")
	var cast_dir: Vector2 = water_offset.normalized() if water_offset.length_squared() > 0.01 else Vector2.RIGHT
	var started: bool = bool(fishing_ui.call("start_fishing", self, pool, bite_time_min, bite_time_max, rod_ref, cast_dir, false))
	if not started:
		set_fishing_state("idle")


func set_fishing_state(state_name: String) -> void:
	_fishing_state = state_name
	if state_name == "idle":
		_is_fishing_here = false
		if is_instance_valid(bobber_sprite):
			bobber_sprite.visible = false
		if is_instance_valid(bite_badge):
			bite_badge.visible = false
		queue_redraw()
	else:
		_is_fishing_here = true
		if is_instance_valid(bobber_sprite):
			bobber_sprite.visible = (state_name != "result")
		if is_instance_valid(bite_badge):
			bite_badge.visible = (state_name == "bite")
		queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = true
		_player_ref = body as Node2D
		if is_instance_valid(prompt_label):
			prompt_label.text = InteractPromptHelperScript.get_prompt_text(prompt_verb)


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = false
		if not _is_fishing_here:
			_player_ref = null


func _player_has_rod() -> bool:
	return is_instance_valid(_player_ref) and _player_ref.has_method("has_fishing_rod_equipped") and bool(_player_ref.call("has_fishing_rod_equipped"))


func _get_fishing_ui() -> Node:
	var tree := get_tree()
	return tree.get_first_node_in_group("fishing_ui") if tree != null else null


func _is_any_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	for node_name in [
		"UI/SettingsMenuUI",
		"UI/PlayerMenuUI",
		"UI/DialogueUI",
		"UI/NPCIntroOverlay",
		"UI/ShrineCinematicOverlay",
		"UI/ZoneSelectUI",
		"UI/StashUI",
		"UI/GemAltarUI",
		"UI/FishingUI",
	]:
		var node := tree.current_scene.get_node_or_null(node_name)
		if is_instance_valid(node) and node.visible:
			return true
	return false
