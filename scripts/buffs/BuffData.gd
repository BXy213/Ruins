class_name BuffData
extends Resource

## Serialized in projectile resources. Append new values without renumbering.
enum Type {
	SLOW = 0, STUN = 1, POISON = 2, SILENCE = 3,
	STRENGTHEN = 4, SHIELD = 5, REGENERATION = 6, MANA_REGEN = 7,
	SPEED_BOOST = 8, DAMAGE_BOOST = 9, DAMAGE_REDUCTION = 10, FROST_ARMOR = 11,
}
enum Category { DEBUFF, BUFF, NEUTRAL }
enum Stacking { REPLACE, STRONGEST, EXTEND, ADD }

@export var buff_type: Type
@export var display_name: String
@export var category: Category
@export var stacking: Stacking
@export var tick_amount := 0
@export var separate_sources := false
