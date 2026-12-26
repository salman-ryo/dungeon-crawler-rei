extends RefCounted
class_name BookPageHelper
## Shared parchment ink styling, portrait frames, badges, and dividers for Compendium Book pages.

const PATH_ORNAMENTS := "res://assets/art/ui/book/book_ornaments.png"
const PATH_CROWN := "res://assets/art/ui/mini_boss_crown.png"
const VariantShader = preload("res://assets/shaders/enemy_variant.gdshader")
const ElementalProfileScript = preload("res://combat/elemental_profile.gd")
const ElementTypeScript = preload("res://combat/element_type.gd")

const INK_DARK := Color(0.12, 0.08, 0.05, 1.0)
const INK_BODY := Color(0.20, 0.14, 0.09, 1.0)
const INK_MUTED := Color(0.36, 0.26, 0.18, 1.0)
const INK_CRIMSON := Color(0.56, 0.10, 0.14, 1.0)
const INK_GOLD_DARK := Color(0.48, 0.31, 0.06, 1.0)

static var _ornaments_tex: Texture2D = null
static var _crown_tex: Texture2D = null
static var _frames_cache: Dictionary = {}


static func get_ornaments_texture() -> Texture2D:
	if _ornaments_tex != null:
		return _ornaments_tex
	if ResourceLoader.exists(PATH_ORNAMENTS):
		_ornaments_tex = load(PATH_ORNAMENTS) as Texture2D
	if _ornaments_tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(PATH_ORNAMENTS))
		if img != null and not img.is_empty():
			_ornaments_tex = ImageTexture.create_from_image(img)
	return _ornaments_tex


static func slice_ornament(region: Rect2) -> AtlasTexture:
	var tex := get_ornaments_texture()
	if tex == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = region
	return atlas


static func make_ink_label(
	text: String = "",
	font_size: int = 20,
	color: Color = INK_BODY,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	autowrap: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = align
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


static func make_parchment_box_style(
	bg: Color = Color(0.84, 0.74, 0.57, 0.55),
	border: Color = Color(0.62, 0.49, 0.33, 0.85),
	border_w: int = 2,
	radius: int = 4,
	pad_h: int = 16,
	pad_v: int = 12
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_right = radius
	s.corner_radius_bottom_left = radius
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


static func apply_row_button_styles(btn: Button, is_selected: bool, accent: Color = Color(0.75, 0.54, 0.16, 1.0)) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg_normal := Color(0.95, 0.88, 0.72, 0.85) if is_selected else Color(0.86, 0.76, 0.59, 0.45)
	var border_normal := accent if is_selected else Color(0.65, 0.52, 0.36, 0.75)
	var normal := make_parchment_box_style(bg_normal, border_normal, 2 if is_selected else 1, 4)
	if is_selected:
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.32)
		normal.shadow_size = 4
	var hover := make_parchment_box_style(Color(0.97, 0.90, 0.75, 0.95), accent, 2, 4)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.35)
	hover.shadow_size = 5
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func make_pill_badge(text: String, accent_color: Color, font_size: int = 16) -> PanelContainer:
	var pill := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.11, 0.15, 0.92)
	style.border_color = accent_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.corner_radius_bottom_left = 4
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", accent_color)
	pill.add_child(lbl)
	return pill


static func make_ornate_divider(is_calamity: bool = false) -> TextureRect:
	var div := TextureRect.new()
	div.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	div.texture = slice_ornament(Rect2(96, 48, 96, 16) if is_calamity else Rect2(0, 48, 96, 16))
	div.custom_minimum_size = Vector2(0, 22)
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


static func make_portrait_frame(frame_size: Vector2 = Vector2(132, 132), is_calamity: bool = false) -> Dictionary:
	var frame := NinePatchRect.new()
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.texture = slice_ornament(Rect2(48, 0, 48, 48) if is_calamity else Rect2(0, 0, 48, 48))
	frame.patch_margin_left = 8
	frame.patch_margin_top = 8
	frame.patch_margin_right = 8
	frame.patch_margin_bottom = 8
	frame.custom_minimum_size = frame_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(margin)

	var content := Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(content)

	return {"frame": frame, "content": content}


static func format_unix_date(unix_time: int) -> String:
	if unix_time <= 0:
		return "Recorded"
	var dt := Time.get_datetime_dict_from_unix_time(unix_time)
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]


static func get_crown_texture() -> Texture2D:
	if _crown_tex != null:
		return _crown_tex
	if ResourceLoader.exists(PATH_CROWN):
		_crown_tex = load(PATH_CROWN) as Texture2D
	if _crown_tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(PATH_CROWN))
		if img != null and not img.is_empty():
			_crown_tex = ImageTexture.create_from_image(img)
	return _crown_tex


static func resolve_sprite_frames(cache_key: String, frames_path: String, scene_path: String) -> SpriteFrames:
	if not cache_key.is_empty() and _frames_cache.has(cache_key):
		return _frames_cache[cache_key] as SpriteFrames
	var result: SpriteFrames = null
	if not frames_path.is_empty() and ResourceLoader.exists(frames_path):
		result = load(frames_path) as SpriteFrames
	if result == null and not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst != null:
				var anim := inst.get_node_or_null("EnemyVisual") as AnimatedSprite2D
				if anim == null:
					anim = inst.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
				if anim != null:
					result = anim.sprite_frames
				inst.free()
	if result != null and not cache_key.is_empty():
		_frames_cache[cache_key] = result
	return result


static func pick_idle_animation(frames: SpriteFrames) -> StringName:
	if frames == null:
		return &""
	for candidate in [&"idle_down", &"idle", &"down_idle", &"walk_down", &"move_down", &"fly_down"]:
		if frames.has_animation(candidate) and frames.get_frame_count(candidate) > 0:
			return candidate
	var anims: PackedStringArray = frames.get_animation_names()
	for a in anims:
		var sn := StringName(a)
		if frames.get_frame_count(sn) > 0:
			return sn
	return &""


static func get_idle_frame_texture(frames: SpriteFrames) -> Texture2D:
	var anim_name := pick_idle_animation(frames)
	if anim_name == &"":
		return null
	return make_cropped_texture(frames.get_frame_texture(anim_name, 0))


static func make_cropped_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.is_empty():
		return tex
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return tex
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(used)
	return atlas


static func build_animated_portrait(
	frames: SpriteFrames,
	target_size: Vector2,
	tint_color: Color = Color.WHITE,
	tint_strength: float = 0.0
) -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frames == null:
		return holder

	var anim_name := pick_idle_animation(frames)
	if anim_name == &"":
		return holder

	var sample_tex := frames.get_frame_texture(anim_name, 0)
	var tex_size := sample_tex.get_size() if sample_tex != null else Vector2(32.0, 32.0)
	var used_rect := Rect2(Vector2.ZERO, tex_size)
	if sample_tex != null:
		var img := sample_tex.get_image()
		if img != null and not img.is_empty():
			var ur := img.get_used_rect()
			if ur.size.x > 0 and ur.size.y > 0:
				used_rect = Rect2(ur)

	var max_dim: float = maxf(1.0, maxf(used_rect.size.x, used_rect.size.y))
	var fit_scale: float = minf((target_size.x * 0.86) / max_dim, (target_size.y * 0.86) / max_dim)
	fit_scale = clampf(fit_scale, 0.75, 5.0)

	# Offset so the actual visible pixels (used_rect) sit dead-center inside target_size.
	var visual_center_offset: Vector2 = (used_rect.position + used_rect.size * 0.5) - (tex_size * 0.5)

	var anim := AnimatedSprite2D.new()
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.process_mode = Node.PROCESS_MODE_ALWAYS
	anim.sprite_frames = frames
	anim.centered = true
	anim.position = target_size * 0.5 - visual_center_offset * fit_scale
	anim.scale = Vector2(fit_scale, fit_scale)
	if tint_strength > 0.0 and tint_color != Color.WHITE:
		var mat := ShaderMaterial.new()
		mat.shader = VariantShader
		mat.set_shader_parameter("variant_tint", tint_color)
		mat.set_shader_parameter("tint_strength", tint_strength)
		anim.material = mat
	holder.add_child(anim)
	anim.play(anim_name)
	return holder


static func load_elemental_profile(path: String) -> ElementalProfileScript:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as ElementalProfileScript


static func format_elemental_notes(profile: ElementalProfileScript) -> Array[String]:
	var out: Array[String] = []
	if profile == null:
		out.append("Neutral against all elements")
		return out
	var res_map: Dictionary = profile.get_resistances_map()
	for elem_key in res_map.keys():
		var val: float = float(res_map[elem_key])
		if absf(val) < 0.05:
			continue
		var elem_name := ElementTypeScript.get_label(int(elem_key) as ElementTypeScript.Element)
		var pct := int(roundf(absf(val) * 100.0))
		if val > 0.0:
			out.append("%s: +%d%% Resist" % [elem_name, pct])
		else:
			out.append("%s: +%d%% Weak" % [elem_name, pct])
	if out.is_empty():
		out.append("No notable elemental weaknesses")
	return out


static func build_boss_showcase(entry_scene_path: String, frames_path: String, target_size: Vector2) -> Control:
	var frames := resolve_sprite_frames("", frames_path, entry_scene_path)
	if frames != null:
		return build_animated_portrait(frames, target_size)

	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if entry_scene_path.is_empty() or not ResourceLoader.exists(entry_scene_path):
		return holder

	var packed := load(entry_scene_path) as PackedScene
	if packed == null:
		return holder
	var inst := packed.instantiate()
	if inst == null:
		return holder

	var enemy_vis := inst.get_node_or_null("EnemyVisual") as Node2D
	var anim_player := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if enemy_vis != null:
		inst.remove_child(enemy_vis)
		if anim_player != null:
			inst.remove_child(anim_player)
		inst.free()

		var rig := Node2D.new()
		rig.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rig.process_mode = Node.PROCESS_MODE_ALWAYS
		rig.position = target_size * 0.5 + Vector2(0.0, 14.0)
		var scale_factor: float = clampf(minf(target_size.x, target_size.y) / 54.0, 2.0, 4.0)
		rig.scale = Vector2(scale_factor, scale_factor)
		enemy_vis.position = Vector2.ZERO
		rig.add_child(enemy_vis)
		if anim_player != null:
			anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
			rig.add_child(anim_player)
			if anim_player.has_animation(&"idle_east"):
				anim_player.play(&"idle_east")
			elif anim_player.has_animation(&"idle"):
				anim_player.play(&"idle")
		holder.add_child(rig)
	else:
		inst.free()
	return holder
