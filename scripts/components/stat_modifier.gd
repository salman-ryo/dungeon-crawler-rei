@tool
extends Resource
class_name StatModifier
## Reusable attribute modifier resource used by weapons, gear, and buffs.

enum Stat {
	MAX_HP,
	ATTACK_DAMAGE,
	MOVE_SPEED,
	DEFENSE,
	ATTACK_SPEED,
	CRIT_CHANCE,
	MAX_MP,
}

enum Op {
	FLAT,
	PERCENT,
}

@export var stat: Stat = Stat.MAX_HP
@export var op: Op = Op.FLAT
@export var value: float = 0.0
