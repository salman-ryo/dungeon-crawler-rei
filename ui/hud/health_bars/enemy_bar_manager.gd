extends Control
class_name EnemyBarManager
## Manages pooled EnemyOverheadBar widgets inside HDWorldOverlay, projecting world positions
## to 4x pixel-snapped screen coordinates and cleaning up freed enemies safely.

const EnemyOverheadBar = preload("res://ui/hud/health_bars/enemy_overhead_bar.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")

const INITIAL_POOL_SIZE: int = 16
const SCREEN_CULL_RECT := Rect2(-120.0, -120.0, 2160.0, 1320.0)

var _pool: Array[EnemyOverheadBar] = []
var _active: Dictionary = {} # int (enemy instance_id) -> { "enemy": WeakRef, "bar": EnemyOverheadBar }
var _main_node: Node = null


func _ready() -> void:
	add_to_group("enemy_bar_manager")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_node = get_tree().current_scene if get_tree() != null else null
	for _i in range(INITIAL_POOL_SIZE):
		var bar := EnemyOverheadBar.new()
		add_child(bar)
		_pool.append(bar)


static func get_manager(node: Node) -> EnemyBarManager:
	if not is_instance_valid(node) or node.get_tree() == null:
		return null
	return node.get_tree().get_first_node_in_group("enemy_bar_manager") as EnemyBarManager


func register_enemy(enemy: Node) -> EnemyOverheadBar:
	if not is_instance_valid(enemy) or enemy.is_in_group("bosses") or enemy.is_in_group("boss_splits"):
		return null
	var eid: int = enemy.get_instance_id()
	if _active.has(eid):
		var existing: EnemyOverheadBar = _active[eid]["bar"] as EnemyOverheadBar
		if is_instance_valid(existing):
			return existing

	var bar: EnemyOverheadBar = _acquire_bar()
	bar.configure_for_enemy(enemy)
	bar.set_hp(int(enemy.get("hp")), int(enemy.get("max_hp")))
	bar.set_armor(int(enemy.get("armor")), int(enemy.get("max_armor")))
	_active[eid] = {
		"enemy": weakref(enemy),
		"bar": bar,
	}
	return bar


func refresh_enemy(enemy: Node) -> void:
	if not is_instance_valid(enemy):
		return
	var eid: int = enemy.get_instance_id()
	if enemy.is_in_group("bosses") or enemy.is_in_group("boss_splits"):
		unregister_enemy_id(eid)
		return
	if not _active.has(eid):
		register_enemy(enemy)
		return
	var bar: EnemyOverheadBar = _active[eid]["bar"] as EnemyOverheadBar
	if is_instance_valid(bar):
		bar.configure_for_enemy(enemy)
		bar.set_hp(int(enemy.get("hp")), int(enemy.get("max_hp")))
		bar.set_armor(int(enemy.get("armor")), int(enemy.get("max_armor")))


func unregister_enemy_id(eid: int) -> void:
	if not _active.has(eid):
		return
	var entry: Dictionary = _active[eid] as Dictionary
	var bar: EnemyOverheadBar = entry.get("bar") as EnemyOverheadBar
	_active.erase(eid)
	if is_instance_valid(bar):
		bar.reset_for_pool()
		_pool.append(bar)


func get_bar_for_enemy(enemy: Node) -> EnemyOverheadBar:
	if not is_instance_valid(enemy):
		return null
	var eid: int = enemy.get_instance_id()
	if _active.has(eid):
		return _active[eid]["bar"] as EnemyOverheadBar
	return null


func _acquire_bar() -> EnemyOverheadBar:
	while not _pool.is_empty():
		var b: EnemyOverheadBar = _pool.pop_back()
		if is_instance_valid(b):
			return b
	var fresh := EnemyOverheadBar.new()
	add_child(fresh)
	return fresh


func _process(_delta: float) -> void:
	if _active.is_empty():
		return
	if not is_instance_valid(_main_node) and get_tree() != null:
		_main_node = get_tree().current_scene
	if not is_instance_valid(_main_node) or not _main_node.has_method("world_to_hd_screen"):
		return

	var stale_ids: Array[int] = []
	for eid_var in _active.keys():
		var eid: int = int(eid_var)
		var entry: Dictionary = _active[eid] as Dictionary
		var wref: WeakRef = entry["enemy"] as WeakRef
		var enemy := wref.get_ref() as Node2D
		var bar: EnemyOverheadBar = entry["bar"] as EnemyOverheadBar
		if not is_instance_valid(enemy) or not is_instance_valid(bar) or bool(enemy.get("_is_dead")):
			stale_ids.append(eid)
			continue
		if not bar.visible:
			continue
		var offset: Vector2 = enemy.get("hp_bar_offset") as Vector2
		var elev_z: float = float(enemy.call("get_elevation_z")) if enemy.has_method("get_elevation_z") else 0.0
		var world_pos: Vector2 = enemy.global_position + Vector2(0.0, offset.y - elev_z)
		var hd_pos: Vector2 = _main_node.call("world_to_hd_screen", world_pos) as Vector2
		if not SCREEN_CULL_RECT.has_point(hd_pos):
			bar.position = Vector2(-500.0, -500.0)
			continue
		# Snap to 4px grid so bars align cleanly with the 4x scaled 480x270 pixel world.
		bar.position = Vector2(roundf(hd_pos.x * 0.25) * 4.0, roundf(hd_pos.y * 0.25) * 4.0)

	for sid in stale_ids:
		unregister_enemy_id(sid)
