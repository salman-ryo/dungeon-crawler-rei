extends Resource
class_name NPCIntroData
## Optional first-time Final Fantasy-style cinematic introduction for an NPC.

@export var enabled: bool = true
@export var seen_flag: StringName = &""
@export var title: String = ""
@export var subtitle: String = ""
@export var center_sprite: Texture2D
@export var intro_bgm_id: StringName = &""
@export var talk_sfx_id: StringName = &""
@export_multiline var monologue_lines: Array[String] = []
