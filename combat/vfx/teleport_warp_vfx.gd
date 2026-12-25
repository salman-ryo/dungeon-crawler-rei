extends RefCounted
class_name TeleportWarpVFX
## Shared pixel-art warp choreography for both Teleportation Portals and Teleportation Circles.
## Coordinates departure (warp-out), arrival (warp-in), sprite shader states, echoes, light pillars,
## perspective rings, star flares, and radial transition curtain wipes.

const HitFeedback = preload("res://components/hit_feedback.gd")
const TeleportCircleTexture = preload("res://assets/art/props/teleport_circle/teleport_circle.png")
const GlowWarmTexture = preload("res://assets/art/village/props/glow_warm.png")

enum WarpStyle {
	NONE = 0,
	PORTAL = 1,
	CIRCLE = 2,
}

const CIRCLE_COLOR := Color(0.32, 0.90, 1.0, 1.0)
const CIRCLE_ACCENT := Color(1.0, 0.85, 0.34, 1.0)
const CIRCLE_CORE := Color(0.92, 0.99, 1.0, 1.0)

const PORTAL_COLOR := Color(0.68, 0.38, 1.0, 1.0)
const PORTAL_ACCENT := Color(0.42, 0.94, 1.0, 1.0)
const PORTAL_CORE := Color(0.95, 0.92, 1.0, 1.0)

static var _pixel_tex: ImageTexture = null


static func get_style_color(style: int) -> Color:
	return CIRCLE_COLOR if style == WarpStyle.CIRCLE else PORTAL_COLOR


static func get_style_accent_color(style: int) -> Color:
	return CIRCLE_ACCENT if style == WarpStyle.CIRCLE else PORTAL_ACCENT


static func _get_pixel_texture() -> ImageTexture:
	if _pixel_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex


static func _play_sfx(tree: SceneTree, sfx_id: StringName) -> void:
	if tree == null or tree.root == null:
		return
	var am := tree.root.get_node_or_null("AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_id)


static func _get_dungeon_manager(tree: SceneTree) -> Node:
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("DungeonManager")


static func _get_vfx_density_mult(tree: SceneTree) -> float:
	if tree == null or tree.root == null:
		return 1.0
	var sm := tree.root.get_node_or_null("SettingsManager")
	if sm == null:
		return 1.0
	var density: String = String(sm.call("get_value", "performance", "vfx_density", "high"))
	if density == "low":
		return 0.45
	if density == "medium":
		return 0.72
	return 1.0


static func find_nearest_portal(tree: SceneTree, world_pos: Vector2, max_dist: float = 180.0) -> Node2D:
	if tree == null:
		return null
	var best: Node2D = null
	var best_dist_sq: float = max_dist * max_dist
	for node in tree.get_nodes_in_group(&"zone_portals"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var portal := node as Node2D
		if not portal.visible:
			continue
		var d_sq: float = portal.global_position.distance_squared_to(world_pos)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = portal
	return best


static func play_circle_departure(player: Node2D, circle_node: Node2D) -> void:
	if not is_instance_valid(circle_node):
		return
	var tree := circle_node.get_tree()
	if tree == null:
		return

	var vfx_parent: Node = circle_node.get_parent() if is_instance_valid(circle_node.get_parent()) else circle_node
	var center_pos: Vector2 = circle_node.global_position + Vector2(0.0, 3.0)

	if is_instance_valid(player):
		if player.has_method("set_input_enabled"):
			player.call("set_input_enabled", false)
		if player.has_method("face_direction_for_warp"):
			player.call("face_direction_for_warp", Vector2.DOWN)

	if circle_node.has_method("set_warp_active"):
		circle_node.call("set_warp_active", true)

	_play_sfx(tree, &"teleport_charge")

	var fx_root := Node2D.new()
	fx_root.name = "CircleDepartureFX"
	fx_root.global_position = center_pos
	fx_root.z_as_relative = false
	fx_root.z_index = 5
	vfx_parent.add_child(fx_root)

	# Expanding base shockwave ring on the stone sigil
	_spawn_ground_ring(vfx_parent, center_pos, 10.0, 30.0, 0.34, CIRCLE_COLOR, 2.2, -2, 6)

	# Staggered rising 2.5D perspective halo rings
	_spawn_rising_halo(fx_root, Vector2.ZERO, Vector2(0.0, -34.0), 17.0, 11.0, 0.48, CIRCLE_COLOR, CIRCLE_ACCENT, 8)
	_spawn_rising_halo(fx_root, Vector2(0.0, 2.0), Vector2(0.0, -40.0), 13.0, 8.0, 0.44, CIRCLE_ACCENT, CIRCLE_CORE, 6, 0.10)

	# Vertical pixel-art beam pillar
	var pillar := _TeleportPillar.new()
	pillar.primary_color = CIRCLE_COLOR
	pillar.accent_color = CIRCLE_ACCENT
	pillar.core_color = CIRCLE_CORE
	pillar.base_width = 22.0
	pillar.pillar_height = 152.0
	pillar.direction = -1.0
	fx_root.add_child(pillar)

	var p_tw := fx_root.create_tween()
	p_tw.tween_property(pillar, "width_scale", 1.15, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	p_tw.tween_property(pillar, "width_scale", 0.92, 0.18)
	p_tw.tween_property(pillar, "width_scale", 0.0, 0.14).set_delay(0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Phase 1: Slide smoothly onto sigil center & anticipation squash + glow charge
	var start_pos: Vector2 = player.global_position if is_instance_valid(player) else center_pos
	var player_id: int = player.get_instance_id() if is_instance_valid(player) else 0
	var prep_tw := fx_root.create_tween()
	prep_tw.set_parallel(true)
	prep_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		p.global_position = start_pos.lerp(center_pos, clampf(t, 0.0, 1.0))
		var sx: float = lerpf(1.0, 1.18, t)
		var sy: float = lerpf(1.0, 0.82, t)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2.ZERO, Vector2(sx, sy), 0.0, 0.0, t * 0.82, CIRCLE_COLOR, CIRCLE_CORE, 0.0, 1.0, 1.0 - t * 0.35)
	, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await prep_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		return

	# Phase 2: Beam ignition, particles, camera pulse & vertical warp streak
	_play_sfx(tree, &"teleport_spawn")
	var cam := tree.get_first_node_in_group(&"camera") if tree != null else null
	if cam == null and tree.current_scene != null:
		cam = tree.current_scene.find_child("Camera2D", true, false)
	if cam is Camera2D:
		HitFeedback.shake_camera(tree, cam as Camera2D, 1.6, 0.22)

	_spawn_burst_particles(fx_root, Vector2(0.0, -4.0), 20, 0.44, Vector2(0.0, -165.0), 24.0, 62.0, CIRCLE_COLOR, CIRCLE_ACCENT)
	_spawn_ground_ring(vfx_parent, center_pos, 8.0, 34.0, 0.30, CIRCLE_ACCENT, 1.8, -2, 0)

	var echo_state := {"next_t": 0.10}
	var launch_tw := fx_root.create_tween()
	launch_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		var ease_t: float = t * t * (1.4 - 0.4 * t)
		var lift_y: float = lerpf(0.0, -42.0, ease_t)
		var sx: float = lerpf(1.18, 0.16, minf(1.0, t * 1.15))
		var sy: float = lerpf(0.82, 2.55, ease_t)
		var flash: float = lerpf(0.82, 1.0, minf(1.0, t * 1.6))
		var dissolve: float = clampf((t - 0.15) / 0.85, 0.0, 1.0)
		var shadow_a: float = maxf(0.0, 0.65 * (1.0 - t * 2.5))
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2(0.0, lift_y), Vector2(sx, sy), 0.0, dissolve, flash, CIRCLE_COLOR, CIRCLE_CORE, 0.0, 1.0, shadow_a)
		if t >= float(echo_state["next_t"]) and t < 0.85:
			echo_state["next_t"] = float(echo_state["next_t"]) + 0.18
			_spawn_echo_afterimage(vfx_parent, p, CIRCLE_COLOR.lerp(CIRCLE_CORE, 0.35), 0.22, Vector2(0.0, -8.0))
	, 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await launch_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		return

	# Phase 3: Apex star flare
	_spawn_star_flare(fx_root, Vector2(0.0, -34.0), 18.0, 0.16, CIRCLE_CORE, CIRCLE_COLOR)
	await tree.create_timer(0.09).timeout
	if is_instance_valid(circle_node) and circle_node.has_method("set_warp_active"):
		circle_node.call("set_warp_active", false)
	_cleanup_fx_after(fx_root, 0.35)


static func play_portal_departure(player: Node2D, portal_node: Node2D) -> void:
	if not is_instance_valid(portal_node):
		return
	var tree := portal_node.get_tree()
	if tree == null:
		return

	var vfx_parent: Node = portal_node.get_parent() if is_instance_valid(portal_node.get_parent()) else portal_node
	var portal_mouth: Vector2 = portal_node.global_position + Vector2(0.0, -2.0)

	if is_instance_valid(player):
		if player.has_method("set_input_enabled"):
			player.call("set_input_enabled", false)
		if player.has_method("face_direction_for_warp"):
			var look_dir: Vector2 = (portal_mouth - player.global_position).normalized()
			if look_dir.length_squared() < 0.01:
				look_dir = Vector2.UP
			player.call("face_direction_for_warp", look_dir)

	if portal_node.has_method("set_warp_active"):
		portal_node.call("set_warp_active", true)

	_play_sfx(tree, &"teleport_charge")

	var fx_root := Node2D.new()
	fx_root.name = "PortalDepartureFX"
	fx_root.global_position = portal_mouth
	fx_root.z_as_relative = false
	fx_root.z_index = 5
	vfx_parent.add_child(fx_root)

	# Contracting vortex rings & swirling inward burst
	var vortex := _PortalVortexBurst.new()
	vortex.primary_color = PORTAL_COLOR
	vortex.accent_color = PORTAL_ACCENT
	vortex.start_radius = 28.0
	vortex.end_radius = 3.0
	vortex.duration = 0.46
	fx_root.add_child(vortex)

	_spawn_vortex_pull_particles(fx_root, Vector2.ZERO, 22, 0.42, 26.0, PORTAL_COLOR, PORTAL_ACCENT)

	var start_pos: Vector2 = player.global_position if is_instance_valid(player) else portal_mouth + Vector2(0.0, 22.0)
	var mid_pos: Vector2 = start_pos.lerp(portal_mouth, 0.45)
	var player_id: int = player.get_instance_id() if is_instance_valid(player) else 0

	# Phase 1: Lift off ground & charge toward portal mouth
	var prep_tw := fx_root.create_tween()
	prep_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		p.global_position = start_pos.lerp(mid_pos, t)
		var lift_y: float = lerpf(0.0, -4.0, t)
		var sx: float = lerpf(1.0, 0.92, t)
		var sy: float = lerpf(1.0, 1.08, t)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2(0.0, lift_y), Vector2(sx, sy), 0.0, 0.0, t * 0.78, PORTAL_COLOR, PORTAL_CORE, t * 0.7, 0.0, 1.0 - t * 0.5)
	, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await prep_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		return

	# Phase 2: Vortex suction pull into the portal mouth
	_play_sfx(tree, &"teleport_spawn")
	var cam := tree.current_scene.find_child("Camera2D", true, false) if tree.current_scene != null else null
	if cam is Camera2D:
		HitFeedback.shake_camera(tree, cam as Camera2D, 1.6, 0.20)

	var pull_from: Vector2 = player.global_position if is_instance_valid(player) else mid_pos
	var echo_state := {"next_t": 0.10}
	var pull_tw := fx_root.create_tween()
	pull_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		var ease_t: float = t * t
		p.global_position = pull_from.lerp(portal_mouth + Vector2(0.0, 2.0), ease_t)
		var lift_y: float = lerpf(-4.0, -2.0, ease_t)
		var sx: float = lerpf(0.92, 0.14, ease_t)
		var sy: float = lerpf(1.08, 1.38, minf(1.0, t * 1.4)) if t < 0.55 else lerpf(1.38, 0.16, (t - 0.55) / 0.45)
		var rot: float = lerpf(0.0, 0.52, ease_t)
		var flash: float = lerpf(0.78, 1.0, minf(1.0, t * 1.5))
		var dissolve: float = clampf((t - 0.18) / 0.82, 0.0, 1.0)
		var shadow_a: float = maxf(0.0, 0.5 * (1.0 - t * 2.5))
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2(0.0, lift_y), Vector2(sx, sy), rot, dissolve, flash, PORTAL_COLOR, PORTAL_CORE, lerpf(0.7, 2.6, t), 0.0, shadow_a)
		if t >= float(echo_state["next_t"]) and t < 0.82:
			echo_state["next_t"] = float(echo_state["next_t"]) + 0.20
			_spawn_echo_afterimage(vfx_parent, p, PORTAL_ACCENT.lerp(PORTAL_COLOR, 0.45), 0.22, Vector2.ZERO)
	, 0.0, 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await pull_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		return

	# Phase 3: Implosion star flare + outward shockwave ring at portal mouth
	_spawn_star_flare(fx_root, Vector2.ZERO, 17.0, 0.16, PORTAL_CORE, PORTAL_ACCENT)
	_spawn_ground_ring(vfx_parent, portal_mouth, 4.0, 26.0, 0.24, PORTAL_ACCENT, 2.0, 5, 0)
	await tree.create_timer(0.08).timeout
	_cleanup_fx_after(fx_root, 0.35)


static func prepare_arrival(player: Node2D, warp_style: int, portal_node: Node2D, spawn_pos: Vector2) -> void:
	if is_instance_valid(player):
		if player.has_method("set_input_enabled"):
			player.call("set_input_enabled", false)
		var face_dir: Vector2 = Vector2.DOWN
		if warp_style == WarpStyle.PORTAL and is_instance_valid(portal_node):
			var d: Vector2 = spawn_pos - portal_node.global_position
			if d.length_squared() > 4.0:
				face_dir = d.normalized()
		if player.has_method("face_direction_for_warp"):
			player.call("face_direction_for_warp", face_dir)
		var col: Color = get_style_color(warp_style)
		var core: Color = CIRCLE_CORE if warp_style == WarpStyle.CIRCLE else PORTAL_CORE
		var beam_flag: float = 1.0 if warp_style == WarpStyle.CIRCLE else 0.0
		var init_offset: Vector2 = Vector2(0.0, -38.0) if warp_style == WarpStyle.CIRCLE else Vector2.ZERO
		if player.has_method("set_warp_visual_state"):
			player.call("set_warp_visual_state", init_offset, Vector2(0.16, 2.2), 0.0, 1.0, 1.0, col, core, 0.0, beam_flag, 0.0)

	if warp_style == WarpStyle.PORTAL and is_instance_valid(portal_node) and portal_node.has_method("set_warp_active"):
		portal_node.call("set_warp_active", true)


static func play_arrival(player: Node2D, warp_style: int, portal_node: Node2D, spawn_pos: Vector2, vfx_parent: Node) -> void:
	if not is_instance_valid(vfx_parent) or not vfx_parent.is_inside_tree():
		if is_instance_valid(player) and player.has_method("clear_warp_visual_state"):
			player.call("clear_warp_visual_state")
		return
	if warp_style == WarpStyle.CIRCLE:
		await _play_circle_arrival(player, spawn_pos, vfx_parent)
	elif warp_style == WarpStyle.PORTAL:
		await _play_portal_arrival(player, portal_node, spawn_pos, vfx_parent)
	else:
		if is_instance_valid(player) and player.has_method("clear_warp_visual_state"):
			player.call("clear_warp_visual_state")


static func _play_circle_arrival(player: Node2D, spawn_pos: Vector2, vfx_parent: Node) -> void:
	var tree := vfx_parent.get_tree()
	if tree == null:
		return

	# Ethereal arrival sigil projected onto the dungeon floor
	var sigil := _EtherealArrivalCircle.new()
	sigil.global_position = spawn_pos + Vector2(0.0, 2.0)
	vfx_parent.add_child(sigil)

	var fx_root := Node2D.new()
	fx_root.name = "CircleArrivalFX"
	fx_root.global_position = spawn_pos
	fx_root.z_as_relative = false
	fx_root.z_index = 5
	vfx_parent.add_child(fx_root)

	var pillar := _TeleportPillar.new()
	pillar.primary_color = CIRCLE_COLOR
	pillar.accent_color = CIRCLE_ACCENT
	pillar.core_color = CIRCLE_CORE
	pillar.base_width = 22.0
	pillar.pillar_height = 152.0
	pillar.direction = 1.0
	fx_root.add_child(pillar)

	var p_tw := fx_root.create_tween()
	p_tw.tween_property(pillar, "width_scale", 1.12, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	p_tw.tween_property(pillar, "width_scale", 0.85, 0.22)
	p_tw.tween_property(pillar, "width_scale", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_play_sfx(tree, &"teleport_arrive")

	_spawn_rising_halo(fx_root, Vector2(0.0, -34.0), Vector2(0.0, 2.0), 10.0, 18.0, 0.36, CIRCLE_COLOR, CIRCLE_ACCENT, 8)
	_spawn_star_flare(fx_root, Vector2(0.0, -32.0), 15.0, 0.16, CIRCLE_CORE, CIRCLE_COLOR)

	var player_id: int = player.get_instance_id() if is_instance_valid(player) else 0
	var echo_state := {"next_t": 0.16}
	var drop_tw := fx_root.create_tween()
	drop_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
		var lift_y: float = lerpf(-40.0, 0.0, ease_t)
		var sx: float = lerpf(0.18, 1.18, ease_t)
		var sy: float = lerpf(2.35, 0.82, ease_t)
		var dissolve: float = clampf(1.0 - t * 1.45, 0.0, 1.0)
		var flash: float = lerpf(1.0, 0.20, ease_t)
		var shadow_a: float = clampf((t - 0.35) / 0.65, 0.0, 1.0)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2(0.0, lift_y), Vector2(sx, sy), 0.0, dissolve, flash, CIRCLE_COLOR, CIRCLE_CORE, 0.0, 1.0, shadow_a)
		if t >= float(echo_state["next_t"]) and t < 0.78:
			echo_state["next_t"] = float(echo_state["next_t"]) + 0.22
			_spawn_echo_afterimage(vfx_parent, p, CIRCLE_COLOR, 0.20, Vector2(0.0, -6.0))
	, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await drop_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		if is_instance_valid(player) and player.has_method("clear_warp_visual_state"):
			player.call("clear_warp_visual_state")
		return

	# Touchdown shockwave, sparks & elastic bounce settle
	_spawn_ground_ring(vfx_parent, spawn_pos + Vector2(0.0, 2.0), 6.0, 32.0, 0.30, CIRCLE_COLOR, 2.0, -2, 6)
	_spawn_burst_particles(fx_root, Vector2(0.0, -2.0), 16, 0.36, Vector2(0.0, 55.0), 34.0, 74.0, CIRCLE_COLOR, CIRCLE_ACCENT)
	var cam := tree.current_scene.find_child("Camera2D", true, false) if tree.current_scene != null else null
	if cam is Camera2D:
		HitFeedback.shake_camera(tree, cam as Camera2D, 1.1, 0.14)

	var settle_tw := fx_root.create_tween()
	settle_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		var sx: float = lerpf(1.18, 1.0, t)
		var sy: float = lerpf(0.82, 1.0, t)
		var flash: float = lerpf(0.20, 0.0, t)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2.ZERO, Vector2(sx, sy), 0.0, 0.0, flash, CIRCLE_COLOR, CIRCLE_CORE, 0.0, 1.0, 1.0)
	, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await settle_tw.finished

	var p_final := instance_from_id(player_id) as Node2D
	if is_instance_valid(p_final) and p_final.has_method("clear_warp_visual_state"):
		p_final.call("clear_warp_visual_state")
	if is_instance_valid(sigil):
		sigil.fade_out_and_free(0.32)
	_cleanup_fx_after(fx_root, 0.45)


static func _play_portal_arrival(player: Node2D, portal_node: Node2D, spawn_pos: Vector2, vfx_parent: Node) -> void:
	var tree := vfx_parent.get_tree()
	if tree == null:
		return

	var portal_mouth: Vector2 = portal_node.global_position + Vector2(0.0, -2.0) if is_instance_valid(portal_node) else (spawn_pos + Vector2(0.0, -34.0))
	var fx_root := Node2D.new()
	fx_root.name = "PortalArrivalFX"
	fx_root.global_position = portal_mouth
	fx_root.z_as_relative = false
	fx_root.z_index = 5
	vfx_parent.add_child(fx_root)

	_play_sfx(tree, &"teleport_arrive")

	var vortex := _PortalVortexBurst.new()
	vortex.primary_color = PORTAL_COLOR
	vortex.accent_color = PORTAL_ACCENT
	vortex.start_radius = 4.0
	vortex.end_radius = 28.0
	vortex.duration = 0.34
	fx_root.add_child(vortex)

	_spawn_star_flare(fx_root, Vector2.ZERO, 16.0, 0.16, PORTAL_CORE, PORTAL_ACCENT)
	_spawn_streak_comet(vfx_parent, portal_mouth, spawn_pos, 0.24, PORTAL_ACCENT, PORTAL_COLOR)

	var exit_dir: Vector2 = (spawn_pos - portal_mouth).normalized()
	if exit_dir.length_squared() < 0.01:
		exit_dir = Vector2.DOWN
	var emerge_start: Vector2 = portal_mouth.lerp(spawn_pos, 0.35)
	var player_id: int = player.get_instance_id() if is_instance_valid(player) else 0
	var echo_state := {"next_t": 0.14}

	var emerge_tw := fx_root.create_tween()
	emerge_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
		p.global_position = emerge_start.lerp(spawn_pos, ease_t)
		var lift_y: float = -sin(t * PI) * 8.0
		var sx: float = lerpf(0.24, 1.15, ease_t)
		var sy: float = lerpf(1.65, 0.85, ease_t)
		var rot: float = lerpf(-0.28, 0.0, ease_t)
		var dissolve: float = clampf(1.0 - t * 1.55, 0.0, 1.0)
		var flash: float = lerpf(1.0, 0.18, ease_t)
		var shadow_a: float = clampf((t - 0.3) / 0.7, 0.0, 1.0)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2(0.0, lift_y), Vector2(sx, sy), rot, dissolve, flash, PORTAL_COLOR, PORTAL_CORE, lerpf(1.8, 0.0, ease_t), 0.0, shadow_a)
		if t >= float(echo_state["next_t"]) and t < 0.75:
			echo_state["next_t"] = float(echo_state["next_t"]) + 0.22
			_spawn_echo_afterimage(vfx_parent, p, PORTAL_ACCENT, 0.20, Vector2.ZERO)
	, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await emerge_tw.finished
	if not is_instance_valid(fx_root) or not fx_root.is_inside_tree():
		if is_instance_valid(player) and player.has_method("clear_warp_visual_state"):
			player.call("clear_warp_visual_state")
		return

	_spawn_ground_ring(vfx_parent, spawn_pos + Vector2(0.0, 2.0), 6.0, 26.0, 0.26, PORTAL_ACCENT, 1.8, -2, 0)
	_spawn_burst_particles(vfx_parent, spawn_pos, 14, 0.34, Vector2(0.0, 45.0), 30.0, 66.0, PORTAL_COLOR, PORTAL_ACCENT)

	var settle_tw := fx_root.create_tween()
	settle_tw.tween_method(func(t: float) -> void:
		var p := instance_from_id(player_id) as Node2D
		if not is_instance_valid(p):
			return
		p.global_position = spawn_pos
		var sx: float = lerpf(1.15, 1.0, t)
		var sy: float = lerpf(0.85, 1.0, t)
		var flash: float = lerpf(0.18, 0.0, t)
		if p.has_method("set_warp_visual_state"):
			p.call("set_warp_visual_state", Vector2.ZERO, Vector2(sx, sy), 0.0, 0.0, flash, PORTAL_COLOR, PORTAL_CORE, 0.0, 0.0, 1.0)
	, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await settle_tw.finished

	var p_final := instance_from_id(player_id) as Node2D
	if is_instance_valid(p_final):
		p_final.global_position = spawn_pos
		if p_final.has_method("clear_warp_visual_state"):
			p_final.call("clear_warp_visual_state")
	if is_instance_valid(portal_node) and portal_node.has_method("set_warp_active"):
		portal_node.call("set_warp_active", false)
	_cleanup_fx_after(fx_root, 0.40)


static func run_arrival_sequence(
	tree: SceneTree,
	player: Node2D,
	transition_overlay: Node,
	warp_style: int,
	fallback_uv: Vector2,
	vfx_parent: Node,
	location_title: String = "",
	location_subtitle: String = ""
) -> void:
	var dm := _get_dungeon_manager(tree)
	if tree == null or not is_instance_valid(player):
		if is_instance_valid(dm) and dm.has_method("clear_warp_state"):
			dm.call("clear_warp_state")
		return

	var spawn_pos: Vector2 = player.global_position
	var portal_node: Node2D = find_nearest_portal(tree, spawn_pos, 180.0) if warp_style == WarpStyle.PORTAL else null
	var focus_pos: Vector2 = portal_node.global_position if (warp_style == WarpStyle.PORTAL and is_instance_valid(portal_node)) else spawn_pos

	var arrival_uv: Vector2 = fallback_uv
	var main_node := tree.current_scene
	if is_instance_valid(main_node) and main_node.has_method("world_to_hd_uv"):
		arrival_uv = main_node.call("world_to_hd_uv", focus_pos)

	prepare_arrival(player, warp_style, portal_node, spawn_pos)

	var style_color: Color = get_style_color(warp_style)
	if is_instance_valid(transition_overlay) and transition_overlay.has_method("warp_in"):
		transition_overlay.call("warp_in", 0.28, arrival_uv, style_color, location_title, location_subtitle)
	elif is_instance_valid(transition_overlay) and transition_overlay.has_method("fade_in"):
		transition_overlay.call("fade_in", 0.25, location_title, location_subtitle)

	await play_arrival(player, warp_style, portal_node, spawn_pos, vfx_parent)

	while is_instance_valid(transition_overlay) and transition_overlay.has_method("is_transitioning") and bool(transition_overlay.call("is_transitioning")):
		if not is_instance_valid(player) or not player.is_inside_tree():
			break
		await tree.process_frame

	if is_instance_valid(dm) and dm.has_method("clear_warp_state"):
		dm.call("clear_warp_state")

	if is_instance_valid(player) and player.has_method("clear_warp_visual_state"):
		player.call("clear_warp_visual_state")
	if is_instance_valid(main_node) and main_node.has_method("unlock_player_after_warp"):
		main_node.call("unlock_player_after_warp")
	elif is_instance_valid(player) and player.has_method("set_input_enabled"):
		var dead_flag: bool = bool(player.call("is_dead")) if player.has_method("is_dead") else false
		if not dead_flag:
			player.call("set_input_enabled", true)


static func _spawn_ground_ring(
	parent: Node,
	world_pos: Vector2,
	start_r: float,
	end_r: float,
	dur: float,
	col: Color,
	line_w: float,
	z_layer: int,
	ticks: int
) -> void:
	if not is_instance_valid(parent):
		return
	var ring := _PerspectiveRing.new()
	ring.global_position = world_pos
	ring.z_as_relative = false
	ring.z_index = z_layer
	ring.radius = start_r
	ring.line_width = line_w
	ring.color = col
	ring.orbit_ticks = ticks
	parent.add_child(ring)

	var ring_id: int = ring.get_instance_id()
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "radius", end_r, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "alpha", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ring, "rotation_angle", 2.4, dur)
	tw.chain().tween_callback(func() -> void:
		var node := instance_from_id(ring_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


static func _spawn_rising_halo(
	parent: Node,
	start_offset: Vector2,
	end_offset: Vector2,
	start_r: float,
	end_r: float,
	dur: float,
	col: Color,
	tick_col: Color,
	ticks: int,
	delay: float = 0.0
) -> void:
	if not is_instance_valid(parent):
		return
	var ring := _PerspectiveRing.new()
	ring.position = start_offset
	ring.z_as_relative = false
	ring.z_index = 6
	ring.radius = start_r
	ring.line_width = 1.6
	ring.color = col
	ring.tick_color = tick_col
	ring.orbit_ticks = ticks
	ring.alpha = 0.0 if delay > 0.0 else 0.95
	parent.add_child(ring)

	var ring_id: int = ring.get_instance_id()
	var tw := ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_property(ring, "alpha", 0.95, 0.05)
	tw.set_parallel(true)
	tw.tween_property(ring, "position", end_offset, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ring, "radius", end_r, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ring, "rotation_angle", TAU * 0.75, dur)
	tw.tween_property(ring, "alpha", 0.0, dur * 0.4).set_delay(dur * 0.6)
	tw.chain().tween_callback(func() -> void:
		var node := instance_from_id(ring_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


static func _spawn_star_flare(parent: Node, local_pos: Vector2, max_size: float, dur: float, core_col: Color, arm_col: Color) -> void:
	if not is_instance_valid(parent):
		return
	var star := _StarFlare.new()
	star.position = local_pos
	star.z_as_relative = false
	star.z_index = 7
	star.max_size = max_size
	star.core_color = core_col
	star.arm_color = arm_col
	star.duration = dur
	parent.add_child(star)


static func _spawn_streak_comet(parent: Node, from_pos: Vector2, to_pos: Vector2, dur: float, core_col: Color, trail_col: Color) -> void:
	if not is_instance_valid(parent):
		return
	var streak := _WarpCometStreak.new()
	streak.from_pos = from_pos
	streak.to_pos = to_pos
	streak.duration = dur
	streak.core_color = core_col
	streak.trail_color = trail_col
	streak.z_as_relative = false
	streak.z_index = 6
	parent.add_child(streak)


static func _spawn_echo_afterimage(parent: Node, player: Node2D, tint: Color, dur: float, drift: Vector2) -> void:
	if not is_instance_valid(parent) or not is_instance_valid(player):
		return
	if not player.has_method("get_warp_sprite_snapshot"):
		return
	var snap: Dictionary = player.call("get_warp_sprite_snapshot")
	var tex: Texture2D = snap.get("texture", null) as Texture2D
	if tex == null:
		return

	var echo := Sprite2D.new()
	echo.texture = tex
	echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	echo.global_position = snap.get("global_position", player.global_position) as Vector2
	echo.scale = snap.get("scale", Vector2.ONE) as Vector2
	echo.rotation = float(snap.get("rotation", 0.0))
	echo.flip_h = bool(snap.get("flip_h", false))
	echo.z_as_relative = false
	echo.z_index = 4
	echo.modulate = Color(tint.r, tint.g, tint.b, 0.72)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	echo.material = mat
	parent.add_child(echo)

	var echo_id: int = echo.get_instance_id()
	var tw := echo.create_tween()
	tw.set_parallel(true)
	tw.tween_property(echo, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if drift != Vector2.ZERO:
		tw.tween_property(echo, "global_position", echo.global_position + drift, dur)
	tw.chain().tween_callback(func() -> void:
		var node := instance_from_id(echo_id) as Node
		if is_instance_valid(node):
			node.queue_free()
	)


static func _spawn_burst_particles(
	parent: Node,
	local_pos: Vector2,
	base_amount: int,
	lifetime: float,
	gravity_vec: Vector2,
	vel_min: float,
	vel_max: float,
	col_a: Color,
	col_b: Color
) -> void:
	if not is_instance_valid(parent):
		return
	var tree := parent.get_tree()
	var mult: float = _get_vfx_density_mult(tree)
	var particles := CPUParticles2D.new()
	particles.texture = _get_pixel_texture()
	particles.position = local_pos
	particles.z_as_relative = false
	particles.z_index = 6
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.amount = maxi(4, roundi(float(base_amount) * mult))
	particles.lifetime = lifetime
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 8.0
	particles.spread = 180.0
	particles.initial_velocity_min = vel_min
	particles.initial_velocity_max = vel_max
	particles.gravity = gravity_vec
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = mat
	var grad := Gradient.new()
	grad.set_color(0, Color(col_b.r, col_b.g, col_b.b, 1.0))
	grad.set_color(1, Color(col_a.r, col_a.g, col_a.b, 0.0))
	particles.color_ramp = grad
	parent.add_child(particles)
	particles.emitting = true

	_cleanup_fx_after(particles, lifetime + 0.15)


static func _spawn_vortex_pull_particles(
	parent: Node,
	local_pos: Vector2,
	base_amount: int,
	lifetime: float,
	radius: float,
	col_a: Color,
	col_b: Color
) -> void:
	if not is_instance_valid(parent):
		return
	var mult: float = _get_vfx_density_mult(parent.get_tree())
	var particles := CPUParticles2D.new()
	particles.texture = _get_pixel_texture()
	particles.position = local_pos
	particles.z_as_relative = false
	particles.z_index = 6
	particles.one_shot = true
	particles.explosiveness = 0.65
	particles.amount = maxi(4, roundi(float(base_amount) * mult))
	particles.lifetime = lifetime
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius
	particles.gravity = Vector2.ZERO
	particles.radial_accel_min = -180.0
	particles.radial_accel_max = -120.0
	particles.orbit_velocity_min = 0.45
	particles.orbit_velocity_max = 0.85
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = mat
	var grad := Gradient.new()
	grad.set_color(0, Color(col_b.r, col_b.g, col_b.b, 0.95))
	grad.set_color(1, Color(col_a.r, col_a.g, col_a.b, 0.0))
	particles.color_ramp = grad
	parent.add_child(particles)
	particles.emitting = true

	_cleanup_fx_after(particles, lifetime + 0.15)


static func _cleanup_fx_after(node: Node, delay: float) -> void:
	if not is_instance_valid(node) or node.get_tree() == null:
		return
	var node_id: int = node.get_instance_id()
	node.get_tree().create_timer(delay).timeout.connect(func() -> void:
		var inst := instance_from_id(node_id) as Node
		if is_instance_valid(inst):
			inst.queue_free()
	)


class _PerspectiveRing extends Node2D:
	var radius: float = 12.0
	var y_ratio: float = 0.62
	var line_width: float = 2.0
	var color: Color = Color.CYAN
	var tick_color: Color = Color(1.0, 0.95, 0.72, 1.0)
	var orbit_ticks: int = 0
	var rotation_angle: float = 0.0
	var alpha: float = 1.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if alpha <= 0.01 or radius <= 0.5:
			return
		var pts := PackedVector2Array()
		const SEGMENTS: int = 28
		pts.resize(SEGMENTS + 1)
		for i in range(SEGMENTS + 1):
			var ang: float = TAU * float(i) / float(SEGMENTS)
			pts[i] = Vector2(cos(ang) * radius, sin(ang) * radius * y_ratio)
		draw_polyline(pts, Color(color.r, color.g, color.b, 0.32 * alpha), line_width * 2.2, false)
		draw_polyline(pts, Color(color.r, color.g, color.b, 0.92 * alpha), line_width, false)
		if orbit_ticks > 0:
			for k in range(orbit_ticks):
				var ang: float = rotation_angle + TAU * float(k) / float(orbit_ticks)
				var p := Vector2(cos(ang) * radius, sin(ang) * radius * y_ratio)
				draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(tick_col_r(), tick_col_g(), tick_col_b(), alpha))

	func tick_col_r() -> float:
		return tick_color.r

	func tick_col_g() -> float:
		return tick_color.g

	func tick_col_b() -> float:
		return tick_color.b


class _TeleportPillar extends Node2D:
	var primary_color: Color = Color.CYAN
	var accent_color: Color = Color.GOLD
	var core_color: Color = Color.WHITE
	var base_width: float = 22.0
	var pillar_height: float = 152.0
	var width_scale: float = 0.05
	var direction: float = -1.0
	var _time: float = 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if width_scale <= 0.02:
			return
		var w_outer: float = base_width * width_scale
		var w_mid: float = base_width * 0.54 * width_scale
		var w_core: float = maxf(1.5, base_width * 0.18 * width_scale)

		# Ground ellipse pool
		var pool_pts := PackedVector2Array()
		pool_pts.resize(20)
		for i in 20:
			var ang: float = TAU * float(i) / 20.0
			pool_pts[i] = Vector2(cos(ang) * w_outer * 0.9, sin(ang) * w_outer * 0.56)
		draw_colored_polygon(pool_pts, Color(primary_color.r, primary_color.g, primary_color.b, 0.30 * minf(1.0, width_scale)))

		# Layered vertical energy beam
		draw_rect(Rect2(-w_outer * 0.5, -pillar_height, w_outer, pillar_height), Color(primary_color.r, primary_color.g, primary_color.b, 0.24))
		draw_rect(Rect2(-w_mid * 0.5, -pillar_height, w_mid, pillar_height), Color(primary_color.r, primary_color.g, primary_color.b, 0.48))
		draw_rect(Rect2(-w_core * 0.5, -pillar_height, w_core, pillar_height), Color(core_color.r, core_color.g, core_color.b, 0.85))

		# Animated pixel energy ribbons inside the beam
		for i in range(4):
			var lane_x: float = lerpf(-w_mid * 0.42, w_mid * 0.42, float(i) / 3.0)
			var speed: float = 120.0 + float(i % 2) * 45.0
			var phase: float = fposmod(_time * speed * (-direction) + float(i) * 34.0, pillar_height)
			var seg_h: float = 14.0 + float(i % 2) * 8.0
			var y_top: float = maxf(-pillar_height, -phase - seg_h)
			var y_bot: float = minf(0.0, -phase)
			var draw_h: float = maxf(0.0, y_bot - y_top)
			if draw_h > 0.5:
				var ribbon_col: Color = accent_color if (i % 2 == 1) else core_color
				draw_rect(Rect2(lane_x - 1.0, y_top, 2.0, draw_h), Color(ribbon_col.r, ribbon_col.g, ribbon_col.b, 0.72))


class _PortalVortexBurst extends Node2D:
	var primary_color: Color = Color.MAGENTA
	var accent_color: Color = Color.CYAN
	var start_radius: float = 28.0
	var end_radius: float = 3.0
	var duration: float = 0.45
	var _elapsed: float = 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_elapsed += delta
		queue_redraw()
		if _elapsed >= duration:
			queue_free()

	func _draw() -> void:
		var t: float = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
		var r1: float = lerpf(start_radius, end_radius, t)
		var r2: float = lerpf(start_radius * 0.65, end_radius, clampf(t * 1.15, 0.0, 1.0))
		var alpha: float = sin(t * PI)
		var base_ang: float = _elapsed * 14.0
		for seg in range(3):
			var a0: float = base_ang + float(seg) * (TAU / 3.0)
			draw_arc(Vector2.ZERO, maxf(1.5, r1), a0, a0 + 1.25, 12, Color(primary_color.r, primary_color.g, primary_color.b, 0.85 * alpha), 2.0, false)
			draw_arc(Vector2.ZERO, maxf(1.0, r2), -a0, -a0 + 1.1, 10, Color(accent_color.r, accent_color.g, accent_color.b, 0.90 * alpha), 1.5, false)


class _StarFlare extends Node2D:
	var max_size: float = 16.0
	var duration: float = 0.16
	var core_color: Color = Color.WHITE
	var arm_color: Color = Color.CYAN
	var _elapsed: float = 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_elapsed += delta
		queue_redraw()
		if _elapsed >= duration:
			queue_free()

	func _draw() -> void:
		var t: float = clampf(_elapsed / maxf(0.04, duration), 0.0, 1.0)
		var pulse: float = sin(t * PI)
		var s: float = max_size * pulse
		var w: float = maxf(1.2, 3.0 * pulse)
		if s <= 0.5:
			return
		var h_pts := PackedVector2Array([Vector2(-s, 0.0), Vector2(0.0, -w), Vector2(s, 0.0), Vector2(0.0, w)])
		var v_pts := PackedVector2Array([Vector2(0.0, -s * 1.15), Vector2(w, 0.0), Vector2(0.0, s * 1.15), Vector2(-w, 0.0)])
		draw_colored_polygon(h_pts, Color(arm_color.r, arm_color.g, arm_color.b, 0.92 * pulse))
		draw_colored_polygon(v_pts, Color(core_color.r, core_color.g, core_color.b, 0.95 * pulse))
		draw_circle(Vector2.ZERO, maxf(1.5, w * 1.1), Color(core_color.r, core_color.g, core_color.b, pulse))


class _WarpCometStreak extends Node2D:
	var from_pos: Vector2 = Vector2.ZERO
	var to_pos: Vector2 = Vector2.ZERO
	var duration: float = 0.24
	var core_color: Color = Color.CYAN
	var trail_color: Color = Color.MAGENTA
	var _elapsed: float = 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_elapsed += delta
		queue_redraw()
		if _elapsed >= duration:
			queue_free()

	func _draw() -> void:
		var t: float = clampf(_elapsed / maxf(0.04, duration), 0.0, 1.0)
		var head: Vector2 = from_pos.lerp(to_pos, minf(1.0, t * 1.25))
		var tail: Vector2 = from_pos.lerp(to_pos, clampf((t - 0.22) * 1.3, 0.0, 1.0))
		var alpha: float = 1.0 - smoothstep(0.55, 1.0, t)
		draw_line(tail, head, Color(trail_color.r, trail_color.g, trail_color.b, 0.55 * alpha), 6.0, false)
		draw_line(tail, head, Color(core_color.r, core_color.g, core_color.b, 0.95 * alpha), 2.5, false)
		draw_circle(head, 3.5, Color(1.0, 1.0, 1.0, alpha))


class _EtherealArrivalCircle extends Node2D:
	var _circle: Sprite2D = null
	var _glow: Sprite2D = null
	var _time: float = 0.0
	var _fading: bool = false

	func _ready() -> void:
		z_as_relative = false
		z_index = -3

		_glow = Sprite2D.new()
		_glow.texture = GlowWarmTexture
		_glow.scale = Vector2(1.05, 0.72)
		_glow.modulate = Color(0.42, 0.90, 1.0, 0.55)
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow.material = add_mat
		add_child(_glow)

		_circle = Sprite2D.new()
		_circle.texture = TeleportCircleTexture
		_circle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_circle.modulate = Color(0.85, 0.98, 1.0, 0.0)
		_circle.scale = Vector2(0.4, 0.4)
		add_child(_circle)

		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_circle, "modulate:a", 0.92, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_circle, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		if _fading:
			return
		_time += delta
		var wave: float = 0.5 + 0.5 * sin(_time * 8.0)
		if is_instance_valid(_glow):
			_glow.modulate.a = 0.42 + 0.25 * wave

	func fade_out_and_free(dur: float) -> void:
		_fading = true
		var self_id: int = get_instance_id()
		var tw := create_tween()
		tw.set_parallel(true)
		if is_instance_valid(_circle):
			tw.tween_property(_circle, "modulate:a", 0.0, dur)
			tw.tween_property(_circle, "scale", Vector2(1.15, 1.15), dur)
		if is_instance_valid(_glow):
			tw.tween_property(_glow, "modulate:a", 0.0, dur)
		tw.chain().tween_callback(func() -> void:
			var inst := instance_from_id(self_id) as Node
			if is_instance_valid(inst):
				inst.queue_free()
		)
