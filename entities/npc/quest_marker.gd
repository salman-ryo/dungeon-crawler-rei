extends Node2D
class_name QuestMarker
## Arcuz 2-style overhead quest indicator (! / ?) with gentle vertical bobbing
## and color-coded quest state feedback driven by QuestManager signals.

@export var npc_id: StringName = &""
@export var bob_amplitude: float = 1.6
@export var bob_speed: float = 4.0

@onready var marker_label: Label = $MarkerLabel

var _base_y: float = 0.0
var _time: float = 0.0
var _marker_state: int = 0 # QuestManager.MarkerState.NONE
var _suppressed: bool = false


func _ready() -> void:
	if is_instance_valid(marker_label):
		_base_y = marker_label.position.y
	var qm := get_node_or_null("/root/QuestManager")
	if is_instance_valid(qm) and qm.has_signal("npc_marker_updated"):
		if not qm.npc_marker_updated.is_connected(_on_npc_marker_updated):
			qm.npc_marker_updated.connect(_on_npc_marker_updated)
	refresh()


func set_npc_id(id: StringName) -> void:
	npc_id = id
	refresh()


func set_suppressed(suppressed: bool) -> void:
	if _suppressed == suppressed:
		return
	_suppressed = suppressed
	refresh()


func refresh() -> void:
	if not is_instance_valid(marker_label):
		return
	var qm := get_node_or_null("/root/QuestManager")
	if not is_instance_valid(qm) or npc_id == &"" or not qm.has_method("get_npc_marker_state"):
		visible = false
		_marker_state = 0
		return

	_marker_state = int(qm.get_npc_marker_state(npc_id))
	match _marker_state:
		1: # MAIN_AVAILABLE
			visible = not _suppressed
			marker_label.text = "!"
			marker_label.modulate = Color(1.0, 0.86, 0.22, 1.0)
		2: # SIDE_AVAILABLE
			visible = not _suppressed
			marker_label.text = "!"
			marker_label.modulate = Color(0.90, 0.58, 0.22, 1.0)
		3: # IN_PROGRESS
			visible = not _suppressed
			marker_label.text = "?"
			marker_label.modulate = Color(0.72, 0.76, 0.84, 0.92)
		4: # READY_TO_TURN_IN
			visible = not _suppressed
			marker_label.text = "?"
			marker_label.modulate = Color(1.0, 0.94, 0.36, 1.0)
		_:
			visible = false


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(marker_label):
		return
	_time += delta * bob_speed
	marker_label.position.y = _base_y + sin(_time) * bob_amplitude
	if _marker_state == 4:
		var glow: float = 1.0 + 0.22 * (0.5 + 0.5 * sin(_time * 1.8))
		marker_label.modulate = Color(1.0 * glow, 0.92 * glow, 0.35 * glow, 1.0)


func _on_npc_marker_updated(updated_npc_id: StringName) -> void:
	if updated_npc_id == npc_id:
		refresh()
