extends Resource
class_name DialogueChoice
## Selectable player response inside a DialogueNode.

@export var label: String = ""
@export var next_node_id: StringName = &""
@export var action_id: StringName = &""
@export var disabled: bool = false
