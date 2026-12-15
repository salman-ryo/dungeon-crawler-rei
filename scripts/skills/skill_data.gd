extends Resource
class_name SkillData
## Data definition for an active or passive skill in the skill tree.

const ElementType = preload("res://scripts/combat/element_type.gd")
const StatusProcData = preload("res://scripts/combat/status_proc_data.gd")

enum SkillKind {
	ACTIVE,
	PASSIVE,
}

enum Branch {
	MOBILITY,
	BLADE_ARTS,
	ARCANE_GRIT,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var short_code: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D = null
@export var accent_color: Color = Color(0.45, 0.72, 0.96, 1.0)
@export var kind: SkillKind = SkillKind.ACTIVE
@export var branch: Branch = Branch.MOBILITY
@export var tier: int = 1
@export var max_rank: int = 3
@export var required_level: int = 1
@export var prerequisite_id: StringName = &""
@export var prerequisite_rank: int = 1
@export var mp_cost: int = 0
@export var cooldown_by_rank: Array[float] = [1.0]
@export var rank_descriptions: Array[String] = []
@export var element: ElementType.Element = ElementType.Element.PHYSICAL
@export var status_procs: Array[StatusProcData] = []


func get_cooldown(rank: int) -> float:
	if kind == SkillKind.PASSIVE or cooldown_by_rank.is_empty():
		return 0.0
	var idx: int = clampi(rank - 1, 0, cooldown_by_rank.size() - 1)
	return maxf(0.0, cooldown_by_rank[idx])


func get_rank_summary(rank: int) -> String:
	if rank <= 0 or rank_descriptions.is_empty():
		return description
	var idx: int = clampi(rank - 1, 0, rank_descriptions.size() - 1)
	return rank_descriptions[idx]


static func get_branch_label(branch_value: Branch) -> String:
	match branch_value:
		Branch.MOBILITY:
			return "Mobility"
		Branch.BLADE_ARTS:
			return "Blade Arts"
		Branch.ARCANE_GRIT:
			return "Arcane"
	return ""
