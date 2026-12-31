extends Node
class_name PlayerConsumables
## Manages potion & consumable usage, drink cooldowns, tiered instant + over-time HP/MP regen,
## status curing, and timed stat buffs for the Player.

const ItemDataScript = preload("res://items/item_data.gd")
const StatModifierScript = preload("res://components/stat_modifier.gd")
const TeleportWarpVFX = preload("res://combat/vfx/teleport_warp_vfx.gd")
const TeleportCircleScene = preload("res://world/props/teleport_circle.tscn")

signal cooldown_updated(remaining: float, total: float)
signal buffs_changed
signal item_consumed(item: ItemDataScript)

var _player: Node = null
var _inventory: Node = null
var _stats: Node = null
var _status_effects: Node = null

var _cooldown_remaining: float = 0.0
var _cooldown_total: float = 1.5
var _regens: Array[Dictionary] = []
var _buffs: Dictionary = {} # StringName -> Dictionary


func setup(p_player: Node, p_inventory: Node, p_stats: Node, p_status_effects: Node) -> void:
	_player = p_player
	_inventory = p_inventory
	_stats = p_stats
	_status_effects = p_status_effects


func update(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
		cooldown_updated.emit(_cooldown_remaining, _cooldown_total)

	_tick_regens(delta)
	_tick_buffs(delta)


func clear_all() -> void:
	var had_any: bool = not _regens.is_empty() or not _buffs.is_empty()
	_cooldown_remaining = 0.0
	_regens.clear()
	if is_instance_valid(_stats):
		for buff_id in _buffs.keys():
			var entry: Dictionary = _buffs[buff_id]
			_stats.call("clear_modifiers", entry["source"])
	_buffs.clear()
	cooldown_updated.emit(0.0, _cooldown_total)
	if had_any:
		buffs_changed.emit()


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func get_cooldown_total() -> float:
	return _cooldown_total


func has_active_regen() -> bool:
	return not _regens.is_empty()


func get_active_buffs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in _buffs.keys():
		var b: Dictionary = _buffs[key]
		out.append({
			"id": key,
			"label": String(b.get("label", String(key).to_upper())),
			"remaining": float(b.get("remaining", 0.0)),
			"color": b.get("color", Color(0.55, 0.92, 0.65)) as Color,
		})
	return out


func try_use_quick_slot(quick_index: int) -> bool:
	if not is_instance_valid(_inventory):
		return false
	var item_id: StringName = _inventory.call("get_quick_potion_id", quick_index)
	if item_id == &"":
		return false
	var slot_idx: int = int(_inventory.call("find_first_slot_by_id", item_id))
	if slot_idx < 0:
		_spawn_feedback("Out of %s!" % String(item_id).replace("_", " ").capitalize(), Color(0.95, 0.55, 0.45))
		_play_sfx(&"altar_error")
		return false
	return consume_bag_slot(slot_idx)


func consume_bag_slot(slot_index: int) -> bool:
	if not is_instance_valid(_inventory) or not is_instance_valid(_player):
		return false
	if _player.has_method("is_dead") and bool(_player.call("is_dead")):
		return false

	var slot_data: Dictionary = _inventory.call("get_slot", slot_index)
	var item: ItemDataScript = slot_data.get("item", null) as ItemDataScript
	if item == null or not item.is_usable_consumable():
		return false

	if _cooldown_remaining > 0.01:
		_spawn_feedback("Wait %.1fs" % _cooldown_remaining, Color(0.92, 0.84, 0.55))
		return false

	if item.teleports_to_town:
		return _try_use_town_teleport_scroll(slot_index, item)

	var cur_hp: int = int(_player.get("hp"))
	var max_hp: int = int(_player.call("get_max_hp"))
	var cur_mp: int = int(_player.get("mp"))
	var max_mp: int = int(_player.call("get_max_mp"))

	var wants_hp: bool = (item.restore_hp > 0 or item.restore_hp_over_time > 0)
	var wants_mp: bool = (item.restore_mp > 0 or item.restore_mp_over_time > 0)
	var needs_hp: bool = wants_hp and cur_hp < max_hp
	var needs_mp: bool = wants_mp and cur_mp < max_mp
	var has_ailments: bool = false
	if item.cure_statuses and is_instance_valid(_status_effects) and _status_effects.has_method("get_active_types"):
		has_ailments = not (_status_effects.call("get_active_types") as Array).is_empty()
	var has_buff: bool = (item.buff_id != &"" and item.buff_duration > 0.0 and not item.buff_modifiers.is_empty())

	if not needs_hp and not needs_mp and not has_ailments and not has_buff:
		var msg: String = "MP Full!" if (wants_mp and not wants_hp) else ("HP & MP Full!" if (wants_hp and wants_mp) else "HP Full!")
		_spawn_feedback(msg, Color(0.85, 0.88, 0.96))
		return false

	# Apply instant effects
	var feedback_parts: Array[String] = []
	if item.restore_hp > 0 and cur_hp < max_hp:
		var healed: int = mini(item.restore_hp, max_hp - cur_hp)
		_player.call("restore_hp", item.restore_hp)
		if healed > 0:
			feedback_parts.append("+%d HP" % healed)

	if item.restore_mp > 0 and cur_mp < max_mp:
		var restored_mp: int = mini(item.restore_mp, max_mp - cur_mp)
		_player.call("restore_mp", item.restore_mp)
		if restored_mp > 0:
			feedback_parts.append("+%d MP" % restored_mp)

	# Queue Heal / Mana Over Time tail
	if item.restore_hp_over_time > 0 or item.restore_mp_over_time > 0:
		var dur: float = maxf(0.5, item.regen_duration)
		_regens.append({
			"hp_left": maxi(0, item.restore_hp_over_time),
			"hp_rate": float(maxi(0, item.restore_hp_over_time)) / dur,
			"hp_accum": 0.0,
			"mp_left": maxi(0, item.restore_mp_over_time),
			"mp_rate": float(maxi(0, item.restore_mp_over_time)) / dur,
			"mp_accum": 0.0,
			"remaining": dur,
		})
		buffs_changed.emit()

	# Cure negative statuses
	if item.cure_statuses and is_instance_valid(_status_effects) and _status_effects.has_method("clear_all"):
		if has_ailments:
			_status_effects.call("clear_all")
			feedback_parts.append("Cured!")
		elif feedback_parts.is_empty():
			feedback_parts.append("Purified")

	# Apply / refresh timed buff
	if has_buff and is_instance_valid(_stats):
		var source_key := StringName("potion_buff_" + String(item.buff_id))
		var mods: Array[StatModifierScript] = []
		for m in item.buff_modifiers:
			if m != null:
				mods.append(m)
		_stats.call("set_modifiers", source_key, mods)
		var label_str: String = _format_buff_badge_label(item.buff_id)
		_buffs[item.buff_id] = {
			"label": label_str,
			"remaining": item.buff_duration,
			"duration": item.buff_duration,
			"color": item.consume_tint if item.consume_tint != Color.WHITE else Color(0.95, 0.78, 0.35),
			"source": source_key,
		}
		feedback_parts.append("%s %.0fs" % [label_str, item.buff_duration])
		buffs_changed.emit()

	_inventory.call("remove_item", slot_index, 1)

	var cd: float = maxf(0.2, item.consume_cooldown)
	_cooldown_total = cd
	_cooldown_remaining = cd
	cooldown_updated.emit(_cooldown_remaining, _cooldown_total)

	_play_sfx(&"potion_drink")
	var tint: Color = item.consume_tint if item.consume_tint != Color.WHITE else item.get_display_color()
	if not feedback_parts.is_empty():
		_spawn_feedback("  ".join(feedback_parts), tint)
	_flash_player_tint(tint)

	item_consumed.emit(item)
	return true


func _try_use_town_teleport_scroll(slot_index: int, item: ItemDataScript) -> bool:
	var dm := get_node_or_null("/root/DungeonManager")
	if not is_instance_valid(dm) or not bool(dm.get("is_in_dungeon")):
		_spawn_feedback("Only usable in dungeons!", Color(0.95, 0.65, 0.45))
		_play_sfx(&"altar_error")
		return false
	if bool(dm.get("boss_fight_active")):
		_spawn_feedback("Blocked during boss fight!", Color(0.95, 0.45, 0.45))
		_play_sfx(&"altar_error")
		return false
	if bool(dm.get("is_warping")):
		return false

	_inventory.call("remove_item", slot_index, 1)
	var cd: float = maxf(0.2, item.consume_cooldown)
	_cooldown_total = cd
	_cooldown_remaining = cd
	cooldown_updated.emit(_cooldown_remaining, _cooldown_total)
	item_consumed.emit(item)

	_begin_town_scroll_warp()
	return true


func _begin_town_scroll_warp() -> void:
	var dm := get_node_or_null("/root/DungeonManager")
	if not is_instance_valid(dm):
		return
	dm.set("is_warping", true)

	var player_2d := _player as Node2D
	if not is_instance_valid(player_2d):
		dm.call("clear_warp_state")
		return
	if player_2d.has_method("set_input_enabled"):
		player_2d.call("set_input_enabled", false)

	var tree := get_tree()
	var main_node: Node = tree.current_scene if tree != null else null
	var vfx_parent: Node = dm.get("current_room") as Node
	if not is_instance_valid(vfx_parent) and is_instance_valid(main_node):
		vfx_parent = main_node.get_node_or_null("WorldViewport/WorldYSort/CurrentZone")
	if not is_instance_valid(vfx_parent):
		vfx_parent = player_2d.get_parent() if is_instance_valid(player_2d.get_parent()) else main_node
	var circle_pos: Vector2 = player_2d.global_position

	var temp_circle := TeleportCircleScene.instantiate() as Node2D
	if is_instance_valid(temp_circle) and is_instance_valid(vfx_parent):
		temp_circle.set("required_flag", &"")
		temp_circle.global_position = circle_pos
		vfx_parent.add_child(temp_circle)
		var prompt := temp_circle.get_node_or_null("InteractPromptComponent")
		if is_instance_valid(prompt):
			prompt.set("enabled", false)
		await TeleportWarpVFX.play_circle_departure(player_2d, temp_circle)
		if is_instance_valid(temp_circle):
			temp_circle.queue_free()
	else:
		_play_sfx(&"teleport_spawn")

	if not is_inside_tree() or not is_instance_valid(dm):
		if is_instance_valid(dm):
			dm.call("clear_warp_state")
		return

	var center_uv := Vector2(0.5, 0.5)
	if is_instance_valid(main_node) and main_node.has_method("world_to_hd_uv"):
		center_uv = main_node.call("world_to_hd_uv", circle_pos)
	dm.set("pending_warp_style", TeleportWarpVFX.WarpStyle.CIRCLE)
	dm.set("pending_warp_screen_uv", center_uv)
	dm.call("escape_to_town_at_circle")


func _tick_regens(delta: float) -> void:
	if _regens.is_empty() or not is_instance_valid(_player):
		return
	var next_regens: Array[Dictionary] = []
	var changed: bool = false
	for r in _regens:
		r["remaining"] = float(r["remaining"]) - delta
		var hp_left: int = int(r["hp_left"])
		if hp_left > 0:
			var hp_acc: float = float(r["hp_accum"]) + float(r["hp_rate"]) * delta
			var gain_hp: int = mini(hp_left, int(hp_acc))
			if r["remaining"] <= 0.0:
				gain_hp = hp_left
			if gain_hp > 0:
				_player.call("restore_hp", gain_hp)
				r["hp_left"] = hp_left - gain_hp
				hp_acc -= float(gain_hp)
			r["hp_accum"] = hp_acc

		var mp_left: int = int(r["mp_left"])
		if mp_left > 0:
			var mp_acc: float = float(r["mp_accum"]) + float(r["mp_rate"]) * delta
			var gain_mp: int = mini(mp_left, int(mp_acc))
			if r["remaining"] <= 0.0:
				gain_mp = mp_left
			if gain_mp > 0:
				_player.call("restore_mp", gain_mp)
				r["mp_left"] = mp_left - gain_mp
				mp_acc -= float(gain_mp)
			r["mp_accum"] = mp_acc

		if float(r["remaining"]) > 0.0 and (int(r["hp_left"]) > 0 or int(r["mp_left"]) > 0):
			next_regens.append(r)
		else:
			changed = true

	_regens = next_regens
	if changed:
		buffs_changed.emit()


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var expired: Array[StringName] = []
	for key in _buffs.keys():
		var b: Dictionary = _buffs[key]
		b["remaining"] = float(b["remaining"]) - delta
		if float(b["remaining"]) <= 0.0:
			expired.append(key)

	if expired.is_empty():
		return

	for key in expired:
		var b: Dictionary = _buffs[key]
		if is_instance_valid(_stats):
			_stats.call("clear_modifiers", b["source"])
		_buffs.erase(key)
	buffs_changed.emit()


func _flash_player_tint(tint: Color) -> void:
	if not is_instance_valid(_player):
		return
	var sp := _player.get_node_or_null("CharacterSprite") as CanvasItem
	if not is_instance_valid(sp):
		return
	var sp_id: int = sp.get_instance_id()
	sp.modulate = tint.lerp(Color.WHITE, 0.35) * 1.2
	var tw := sp.create_tween()
	tw.tween_property(sp, "modulate", Color.WHITE, 0.24)
	tw.finished.connect(func() -> void:
		var node := instance_from_id(sp_id) as CanvasItem
		if is_instance_valid(node):
			node.modulate = Color.WHITE
	)


func _spawn_feedback(msg: String, color: Color) -> void:
	if not is_instance_valid(_player):
		return
	var parent_node: Node = _player.get_parent()
	if not is_instance_valid(parent_node):
		return
	var lbl := Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.1, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.global_position = (_player as Node2D).global_position + Vector2(-24.0, -28.0)
	lbl.z_index = 22
	parent_node.add_child(lbl)

	var lbl_id: int = lbl.get_instance_id()
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(func() -> void:
		var n := instance_from_id(lbl_id) as Node
		if is_instance_valid(n):
			n.queue_free()
	)


func _play_sfx(sfx_id: StringName) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_id)


static func _format_buff_badge_label(buff_id: StringName) -> String:
	match buff_id:
		&"fury":
			return "ATK+"
		&"ironbark":
			return "DEF+"
		&"swiftness":
			return "SPD+"
	return String(buff_id).to_upper().substr(0, 4)
