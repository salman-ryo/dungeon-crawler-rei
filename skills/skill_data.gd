extends Resource
class_name SkillData
## Data definition for an active or passive skill in the skill tree.

const ElementType = preload("res://combat/element_type.gd")
const StatusProcData = preload("res://combat/status_proc_data.gd")

enum SkillKind {
	ACTIVE,
	PASSIVE,
	SET_BONUS,
}

enum Branch {
	MOBILITY,
	COMBAT,
	WEAPONRY,
	ARCANE,
	MYTHIC,
	SET_BONUS,
}

enum WeaponReq {
	ANY,
	SWORD,
	AXE,
	FALCHION,
	DUAL_WIELD,
	SHIELD,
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
@export var required_weapon_type: WeaponReq = WeaponReq.ANY
@export var chain_skill_id: StringName = &""
@export var mp_cost: int = 0
@export var cooldown_by_rank: Array[float] = [1.0]
@export var sp_cost_by_rank: Array[int] = [1]
@export var rank_descriptions: Array[String] = []
@export var element: ElementType.Element = ElementType.Element.PHYSICAL
@export var status_procs: Array[StatusProcData] = []
@export_group("Ground Targeting")
@export var is_ground_targeted: bool = false
@export var target_radius: float = 0.0
@export var max_cast_range: float = 0.0
@export_group("Vertical Reach (2.5D Z)")
@export var hit_z_min: float = 0.0
@export var hit_z_max: float = 64.0
@export var relative_to_caster_z: bool = false


func get_sp_cost(target_rank: int) -> int:
	if sp_cost_by_rank.is_empty():
		return 1
	var idx: int = clampi(target_rank - 1, 0, sp_cost_by_rank.size() - 1)
	return maxi(1, sp_cost_by_rank[idx])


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
		Branch.COMBAT:
			return "Combat"
		Branch.WEAPONRY:
			return "Weaponry"
		Branch.ARCANE:
			return "Arcane"
		Branch.MYTHIC:
			return "Mythic"
		Branch.SET_BONUS:
			return "Set Skills"
	return ""


static func get_weapon_req_label(req: WeaponReq) -> String:
	match req:
		WeaponReq.ANY:
			return "ANY"
		WeaponReq.SWORD:
			return "SWORD"
		WeaponReq.AXE:
			return "AXE"
		WeaponReq.FALCHION:
			return "FALCHION"
		WeaponReq.DUAL_WIELD:
			return "DUAL WIELD"
		WeaponReq.SHIELD:
			return "SHIELD"
	return "ANY"
