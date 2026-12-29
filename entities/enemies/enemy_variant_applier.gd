extends RefCounted
class_name EnemyVariantApplier
## Applies Elemental Variant, Elite, and Elemental Mini-Boss modifiers (shader tint, scale, aura, stats, extra attacks).

const EnemyVariantData = preload("res://entities/enemies/enemy_variant_data.gd")
const ElementalAura = preload("res://combat/vfx/elemental_aura.gd")
const ElementType = preload("res://combat/element_type.gd")
const EnemyHPBar = preload("res://entities/enemies/enemy_hp_bar.gd")
const VariantShader = preload("res://assets/shaders/enemy_variant.gdshader")

const INFUSION_PATHS: Array[String] = [
	"res://data/enemies/variants/ember_variant.tres",
	"res://data/enemies/variants/frost_variant.tres",
	"res://data/enemies/variants/storm_variant.tres",
	"res://data/enemies/variants/venom_variant.tres",
	"res://data/enemies/variants/arcane_variant.tres",
]


static func roll_tier(floor_depth: int = 1) -> EnemyVariantData.Tier:
	var roll: float = randf()
	if floor_depth <= 2:
		return EnemyVariantData.Tier.ELEMENTAL_VARIANT if roll < 0.05 else EnemyVariantData.Tier.NORMAL
	elif floor_depth <= 5:
		if roll < 0.02:
			return EnemyVariantData.Tier.MINI_BOSS
		if roll < 0.08:
			return EnemyVariantData.Tier.ELITE
		if roll < 0.20:
			return EnemyVariantData.Tier.ELEMENTAL_VARIANT
		return EnemyVariantData.Tier.NORMAL
	else:
		if roll < 0.06:
			return EnemyVariantData.Tier.MINI_BOSS
		if roll < 0.22:
			return EnemyVariantData.Tier.ELITE
		if roll < 0.45:
			return EnemyVariantData.Tier.ELEMENTAL_VARIANT
		return EnemyVariantData.Tier.NORMAL


static func roll_and_apply(enemy: Node, floor_depth: int = 1, forced_tier: int = -1) -> void:
	if not is_instance_valid(enemy):
		return
	var tier: EnemyVariantData.Tier = forced_tier as EnemyVariantData.Tier if forced_tier >= 0 else roll_tier(floor_depth)
	if tier == EnemyVariantData.Tier.NORMAL:
		return

	var base_path: String = INFUSION_PATHS[randi() % INFUSION_PATHS.size()]
	var base_var := load(base_path) as EnemyVariantData
	if base_var == null:
		return

	apply_tier_and_variant(enemy, base_var, tier)


static func roll_tier_for_zone(zone_data: Resource, rng: RandomNumberGenerator = null) -> EnemyVariantData.Tier:
	if zone_data == null:
		return EnemyVariantData.Tier.NORMAL
	var roll: float = rng.randf() if rng != null else randf()
	var mb_chance: float = float(zone_data.get("miniboss_spawn_chance"))
	var elite_chance: float = float(zone_data.get("enlarged_elite_chance"))
	var var_chance: float = float(zone_data.get("variant_apply_chance"))

	if roll < mb_chance:
		return EnemyVariantData.Tier.MINI_BOSS
	if roll < mb_chance + elite_chance:
		return EnemyVariantData.Tier.ELITE
	if roll < mb_chance + elite_chance + var_chance:
		return EnemyVariantData.Tier.ELEMENTAL_VARIANT
	return EnemyVariantData.Tier.NORMAL


static func pick_variant_for_zone(zone_data: Resource, rng: RandomNumberGenerator = null) -> EnemyVariantData:
	var pool: Array[EnemyVariantData] = []
	if zone_data != null:
		var primary: Variant = zone_data.get("primary_variants")
		if primary is Array:
			for v in primary:
				if v is EnemyVariantData:
					pool.append(v as EnemyVariantData)
		var allow_mixed: bool = bool(zone_data.get("allow_mixed_elements"))
		if allow_mixed:
			var mixed: Variant = zone_data.get("mixed_variants")
			if mixed is Array:
				for v in mixed:
					if v is EnemyVariantData and not (v in pool):
						pool.append(v as EnemyVariantData)
	if not pool.is_empty():
		var idx: int = rng.randi_range(0, pool.size() - 1) if rng != null else (randi() % pool.size())
		return pool[idx]
	var fallback_path: String = INFUSION_PATHS[rng.randi_range(0, INFUSION_PATHS.size() - 1) if rng != null else (randi() % INFUSION_PATHS.size())]
	return load(fallback_path) as EnemyVariantData


static func apply_tier_and_variant(enemy: Node, base_var: EnemyVariantData, tier: EnemyVariantData.Tier) -> void:
	if not is_instance_valid(enemy) or tier == EnemyVariantData.Tier.NORMAL:
		return
	if base_var == null:
		return

	var runtime_var := base_var.duplicate() as EnemyVariantData
	runtime_var.tier = tier
	if tier == EnemyVariantData.Tier.ELITE:
		runtime_var.scale_multiplier = 1.20
		runtime_var.hp_multiplier = 2.0
		runtime_var.armor_multiplier = 1.35
		runtime_var.bonus_armor = 25
		runtime_var.damage_multiplier = 1.35
		runtime_var.speed_multiplier = 1.12
		runtime_var.exp_multiplier = 2.5
		runtime_var.unlocked_extras = _pick_extras_for_enemy(enemy, false)
	elif tier == EnemyVariantData.Tier.MINI_BOSS:
		runtime_var.scale_multiplier = 1.40
		runtime_var.hp_multiplier = 3.5
		runtime_var.armor_multiplier = 1.60
		runtime_var.bonus_armor = 55
		runtime_var.damage_multiplier = 1.60
		runtime_var.speed_multiplier = 1.18
		runtime_var.exp_multiplier = 5.0
		runtime_var.grant_super_armor = true
		runtime_var.unlocked_extras = _pick_extras_for_enemy(enemy, true)

	apply(enemy, runtime_var)


static func apply(enemy: Node, variant: EnemyVariantData) -> void:
	if not is_instance_valid(enemy) or variant == null:
		return
	if "variant_data" in enemy:
		enemy.variant_data = variant

	enemy.max_hp = maxi(1, int(roundf(float(enemy.max_hp) * variant.hp_multiplier)))
	enemy.hp = enemy.max_hp
	if "max_armor" in enemy:
		var base_arm: int = int(enemy.max_armor)
		var scaled_arm: int = int(roundf(float(base_arm) * variant.armor_multiplier)) + variant.bonus_armor
		if scaled_arm > 0:
			enemy.max_armor = scaled_arm
			enemy.armor = scaled_arm
			if float(enemy.armor_regen_rate) <= 0.0 and (variant.tier == EnemyVariantData.Tier.ELITE or variant.tier == EnemyVariantData.Tier.MINI_BOSS):
				enemy.armor_regen_delay = 6.5
				enemy.armor_regen_rate = 6.0 if variant.tier == EnemyVariantData.Tier.ELITE else 10.0
	enemy.contact_damage = maxi(1, int(roundf(float(enemy.contact_damage) * variant.damage_multiplier)))
	enemy.projectile_damage = maxi(1, int(roundf(float(enemy.projectile_damage) * variant.damage_multiplier)))
	enemy.move_speed *= variant.speed_multiplier
	enemy.exp_reward = maxi(1, int(roundf(float(enemy.exp_reward) * variant.exp_multiplier)))

	if variant.grant_super_armor:
		enemy.stagger_on_hit = false
	if variant.elemental_profile != null:
		enemy.elemental_profile = variant.elemental_profile

	for extra in variant.unlocked_extras:
		if not (extra in enemy.unlocked_extras):
			enemy.unlocked_extras.append(extra)

	var elem: ElementType.Element = enemy.elemental_profile.innate_attack_element if enemy.elemental_profile != null else ElementType.Element.PHYSICAL
	var visual: CanvasItem = enemy.visual as CanvasItem
	if is_instance_valid(visual) and variant.tint_color != Color.WHITE:
		var mat := ShaderMaterial.new()
		mat.shader = VariantShader
		mat.set_shader_parameter("variant_tint", variant.tint_color)
		mat.set_shader_parameter("tint_strength", variant.tint_strength)
		visual.material = mat

	if variant.scale_multiplier != 1.0:
		var s: float = variant.scale_multiplier
		if is_instance_valid(visual):
			visual.scale *= s
			visual.position.y *= s
			if "_base_visual_y" in enemy:
				enemy._base_visual_y = visual.position.y
			if enemy.has_method("_apply_elevation_visuals") and enemy.has_method("get_elevation_z"):
				enemy._apply_elevation_visuals(enemy.get_elevation_z())
		_scale_collision_node(enemy.get_node_or_null("BodyCollision") as CollisionShape2D, s)
		_scale_collision_node(enemy.get_node_or_null("Hurtbox/HurtboxShape") as CollisionShape2D, s)
		if "body_height" in enemy:
			enemy.body_height *= s
			if is_instance_valid(enemy.elevation):
				enemy.elevation.body_height = enemy.body_height
				enemy.elevation.shadow_radius_x *= s
				enemy.elevation.shadow_radius_y *= s
				enemy.elevation.queue_redraw()
		enemy.hp_bar_offset.y *= s
		enemy.separation_radius *= s
		if is_instance_valid(enemy._hp_bar):
			enemy._hp_bar.position = enemy.hp_bar_offset

	var aura_tier: int = 1 if variant.tier == EnemyVariantData.Tier.ELEMENTAL_VARIANT else (2 if variant.tier == EnemyVariantData.Tier.ELITE else 3)
	var aura := enemy.get_node_or_null("ElementalAura") as ElementalAura
	if aura == null:
		aura = ElementalAura.new()
		aura.name = "ElementalAura"
		enemy.add_child(aura)
	aura.setup(elem, aura_tier, variant.scale_multiplier)

	if enemy.is_in_group("bosses"):
		var boss_hud := enemy.get_tree().get_first_node_in_group("boss_health_hud") if enemy.get_tree() != null else null
		if is_instance_valid(boss_hud) and boss_hud.has_method("register_boss"):
			boss_hud.call("register_boss", enemy)
	else:
		EnemyHPBar.refresh_tier(enemy._hp_bar, enemy)
		EnemyHPBar.update_value(enemy._hp_bar, enemy.hp, enemy.max_hp)
		EnemyHPBar.update_armor(enemy._hp_bar, enemy.armor, enemy.max_armor)
		EnemyHPBar.set_mini_boss_badge(enemy._hp_bar, variant.tier == EnemyVariantData.Tier.MINI_BOSS, ElementType.get_color(elem))


static func _pick_extras_for_enemy(enemy: Node, is_mini_boss: bool) -> Array[StringName]:
	var extras: Array[StringName] = []
	if enemy.attack_mode == 1: # RANGED
		extras.append(&"spread_shot")
	elif enemy.max_hp >= 90 and int(enemy.get("domain")) != 1: # Non-flying bruisers
		extras.append(&"ranged_throw")
		if is_mini_boss:
			extras.append(&"shockwave_slam")
	else:
		extras.append(&"death_nova")
		if is_mini_boss:
			extras.append(&"shockwave_slam")
	return extras


static func _scale_collision_node(col: CollisionShape2D, scale_mult: float) -> void:
	if not is_instance_valid(col) or col.shape == null:
		return
	var dup_shape := col.shape.duplicate() as Shape2D
	if dup_shape is CircleShape2D:
		(dup_shape as CircleShape2D).radius *= scale_mult
	elif dup_shape is CapsuleShape2D:
		var cap := dup_shape as CapsuleShape2D
		cap.radius *= scale_mult
		cap.height *= scale_mult
	elif dup_shape is RectangleShape2D:
		(dup_shape as RectangleShape2D).size *= scale_mult
	col.shape = dup_shape
	col.position *= scale_mult
