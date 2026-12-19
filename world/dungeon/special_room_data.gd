@tool
extends Resource
class_name SpecialRoomData
## Data-driven configuration for a handcrafted special room that can appear
## randomly on a floor inside a ZoneBiomeData run.

@export var room_id: StringName = &""
@export var display_name: String = ""
## Handcrafted scene (should extend/attach special_room_base.gd or provide Doors/SpawnPoints).
@export var room_scene: PackedScene = null
## If true, this room can appear at most once per zone run.
@export var once_per_run: bool = true
## Probability (0.0 - 1.0) that this room is eligible to spawn in a zone run.
@export_range(0.0, 1.0, 0.05) var spawn_chance: float = 1.0
## Optional floor range constraints (1-indexed). Set max_floor = 0 for no upper limit.
@export_range(1, 10, 1) var min_floor: int = 1
@export_range(0, 10, 1) var max_floor: int = 0
## If true, this room is peaceful (no random combat enemies spawned).
@export var peaceful: bool = true
