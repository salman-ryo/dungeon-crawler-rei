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
	FIRE_DAMAGE,
	ICE_DAMAGE,
	LIGHTNING_DAMAGE,
	POISON_DAMAGE,
	ARCANE_DAMAGE,
	FIRE_RESIST,
	ICE_RESIST,
	LIGHTNING_RESIST,
	POISON_RESIST,
	ARCANE_RESIST,
	ALL_RESIST,
	MAX_WEIGHT,
	ARMOR_PEN,
}

enum Op {
	FLAT,
	PERCENT,
}

@export var stat: Stat = Stat.MAX_HP
@export var op: Op = Op.FLAT
@export var value: float = 0.0
