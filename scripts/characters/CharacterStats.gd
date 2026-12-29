class_name CharacterStats
extends RefCounted

const Buff := BuffData.Type

var damage_reduction := 0.0
var frost_slow := 0.0
var _speed_multiplier := 1.0
var _attack_multiplier := 1.0

## Cache only modifiers. A base stat change takes effect even during a buff.
func recalculate(buffs: BuffSystem) -> void:
	var slow := buffs.get_buff_strength(Buff.SLOW)
	var haste := buffs.get_buff_strength(Buff.SPEED_BOOST)
	_speed_multiplier = maxf(0.0, 1.0 - slow) * (1.0 + haste)
	var bonus := buffs.get_buff_strength(Buff.STRENGTHEN) + buffs.get_buff_strength(Buff.DAMAGE_BOOST)
	_attack_multiplier = 1.0 + bonus
	var frost := buffs.get_buff_strength(Buff.FROST_ARMOR)
	damage_reduction = clampf(maxf(frost, buffs.get_buff_strength(Buff.DAMAGE_REDUCTION)), 0.0, 1.0)
	frost_slow = frost * 0.8

func speed(base_speed: float) -> float:
	return base_speed * _speed_multiplier

func attack_damage(base_damage: int) -> int:
	return int(base_damage * _attack_multiplier)
