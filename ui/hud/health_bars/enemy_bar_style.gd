extends RefCounted
class_name EnemyBarStyle
## Central visual configuration & pre-rendered texture cache for Enemy, Mini-Boss, and Boss/Calamity bars.

const ElementType = preload("res://combat/element_type.gd")
const EnemyVariantData = preload("res://entities/enemies/enemy_variant_data.gd")
const PlayerMenuTheme = preload("res://ui/common/player_menu_theme.gd")

enum Tier {
	NORMAL,
	ELEMENTAL,
	ELITE,
	MINI_BOSS,
	BOSS_WARDEN,
	BOSS_CALAMITY,
}

const ART_DIR := "res://assets/art/ui/health_bars/"
const CROWN_PATH := "res://assets/art/ui/mini_boss_crown.png"

static var _tex_cache: Dictionary = {}


static func get_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


static func resolve_tier(enemy: Node) -> Tier:
	if not is_instance_valid(enemy):
		return Tier.NORMAL
	if enemy.is_in_group("bosses"):
		if bool(enemy.get("is_calamity")):
			return Tier.BOSS_CALAMITY
		return Tier.BOSS_WARDEN
	var v: Variant = enemy.get("variant_data")
	if v is EnemyVariantData:
		var vt: EnemyVariantData.Tier = (v as EnemyVariantData).tier
		match vt:
			EnemyVariantData.Tier.MINI_BOSS:
				return Tier.MINI_BOSS
			EnemyVariantData.Tier.ELITE:
				return Tier.ELITE
			EnemyVariantData.Tier.ELEMENTAL_VARIANT:
				return Tier.ELEMENTAL
	if enemy.has_method("get_enemy_id") and String(enemy.call("get_enemy_id")) == "orc":
		return Tier.MINI_BOSS
	return Tier.NORMAL


static func resolve_element(enemy: Node) -> ElementType.Element:
	if not is_instance_valid(enemy):
		return ElementType.Element.PHYSICAL
	var prof: Variant = enemy.get("elemental_profile")
	if prof != null and "innate_attack_element" in prof:
		return int(prof.innate_attack_element) as ElementType.Element
	return ElementType.Element.PHYSICAL


static func resolve_display_name(enemy: Node) -> String:
	if not is_instance_valid(enemy):
		return ""
	var b_title: String = str(enemy.get("boss_title")).strip_edges()
	if not b_title.is_empty():
		return b_title
	var eid: String = String(enemy.call("get_enemy_id")) if enemy.has_method("get_enemy_id") else String(enemy.name)
	var base_name: String = eid.replace("_", " ").capitalize()
	if eid == "orc":
		base_name = "Orc Ravager"
	var v: Variant = enemy.get("variant_data")
	if v is EnemyVariantData:
		var prefix: String = (v as EnemyVariantData).prefix_name.strip_edges()
		if not prefix.is_empty():
			return "%s %s" % [prefix, base_name]
	return base_name


static func get_preset(tier: Tier, elem: ElementType.Element = ElementType.Element.PHYSICAL) -> Dictionary:
	var elem_col: Color = ElementType.get_color(elem)
	match tier:
		Tier.ELEMENTAL:
			return {
				"width": 72.0,
				"hp_height": 12.0,
				"armor_height": 6.0,
				"frame_path": ART_DIR + "normal_frame.png",
				"patch_margin": 3,
				"frame_scale": 4,
				"frame_modulate": elem_col.lerp(Color.WHITE, 0.45),
				"hp_fill": Color(0.86, 0.22, 0.26, 1.0),
				"hp_hi": Color(1.0, 0.56, 0.56, 0.75),
				"trail_color": Color(1.0, 0.92, 0.72, 0.95),
				"armor_fill": Color(0.95, 0.78, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.94, 0.65, 0.85),
				"badge_path": ART_DIR + "element_gem.png",
				"badge_modulate": elem_col,
				"show_title": false,
				"tick_count": 0,
			}
		Tier.ELITE:
			return {
				"width": 88.0,
				"hp_height": 14.0,
				"armor_height": 6.0,
				"frame_path": ART_DIR + "elite_frame.png",
				"patch_margin": 4,
				"frame_scale": 4,
				"frame_modulate": Color.WHITE,
				"hp_fill": Color(0.88, 0.20, 0.25, 1.0),
				"hp_hi": Color(1.0, 0.55, 0.58, 0.8),
				"trail_color": Color(1.0, 0.94, 0.76, 0.95),
				"armor_fill": Color(0.96, 0.78, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.94, 0.68, 0.85),
				"badge_path": ART_DIR + "elite_wing.png",
				"badge_modulate": elem_col if elem != ElementType.Element.PHYSICAL else Color(0.86, 0.92, 1.0, 1.0),
				"show_title": false,
				"tick_count": 2,
			}
		Tier.MINI_BOSS:
			return {
				"width": 116.0,
				"hp_height": 16.0,
				"armor_height": 8.0,
				"frame_path": ART_DIR + "miniboss_frame.png",
				"patch_margin": 5,
				"frame_scale": 4,
				"frame_modulate": Color.WHITE,
				"hp_fill": Color(0.90, 0.20, 0.24, 1.0),
				"hp_hi": Color(1.0, 0.60, 0.55, 0.85),
				"trail_color": Color(1.0, 0.95, 0.80, 0.98),
				"armor_fill": Color(0.98, 0.80, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.96, 0.72, 0.9),
				"badge_path": CROWN_PATH,
				"badge_modulate": elem_col if elem != ElementType.Element.PHYSICAL else PlayerMenuTheme.COLOR_ACCENT_GOLD,
				"show_title": true,
				"tick_count": 4,
			}
		Tier.BOSS_WARDEN:
			return {
				"width": 660.0,
				"hp_height": 22.0,
				"armor_height": 10.0,
				"frame_path": ART_DIR + "boss_warden_frame.png",
				"patch_margin": 6,
				"frame_scale": 4,
				"frame_modulate": Color.WHITE,
				"hp_fill": Color(0.86, 0.20, 0.24, 1.0),
				"hp_hi": Color(1.0, 0.58, 0.54, 0.8),
				"trail_color": Color(1.0, 0.94, 0.76, 0.98),
				"armor_fill": Color(0.96, 0.78, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.95, 0.70, 0.9),
				"title_color": PlayerMenuTheme.COLOR_ACCENT_GOLD,
				"epithet_color": PlayerMenuTheme.COLOR_TEXT_SECONDARY,
			}
		Tier.BOSS_CALAMITY:
			return {
				"width": 700.0,
				"hp_height": 24.0,
				"armor_height": 10.0,
				"frame_path": ART_DIR + "boss_calamity_frame.png",
				"patch_margin": 6,
				"frame_scale": 4,
				"frame_modulate": Color.WHITE,
				"hp_fill": Color(0.88, 0.16, 0.26, 1.0),
				"hp_hi": Color(1.0, 0.52, 0.44, 0.85),
				"trail_color": Color(1.0, 0.92, 0.65, 0.98),
				"armor_fill": Color(0.98, 0.80, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.96, 0.72, 0.9),
				"title_color": Color(1.0, 0.86, 0.44, 1.0),
				"epithet_color": Color(0.96, 0.70, 0.68, 1.0),
			}
		_:
			return {
				"width": 64.0,
				"hp_height": 12.0,
				"armor_height": 6.0,
				"frame_path": ART_DIR + "normal_frame.png",
				"patch_margin": 3,
				"frame_scale": 4,
				"frame_modulate": Color.WHITE,
				"hp_fill": Color(0.84, 0.22, 0.26, 1.0),
				"hp_hi": Color(1.0, 0.56, 0.56, 0.7),
				"trail_color": Color(1.0, 0.92, 0.72, 0.95),
				"armor_fill": Color(0.95, 0.78, 0.22, 1.0),
				"armor_hi": Color(1.0, 0.94, 0.65, 0.85),
				"badge_path": "",
				"badge_modulate": Color.WHITE,
				"show_title": false,
				"tick_count": 0,
			}
