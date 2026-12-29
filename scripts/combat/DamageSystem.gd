class_name DamageSystem
extends RefCounted

## Calculation has no side effects. The character commits HP and sends events once.
static func resolve(target: CharacterBase, hit: DamageInfo) -> DamageResult:
	var result := DamageResult.new(hit, target)
	if hit.amount <= 0 or not target.can_receive_damage():
		return result
	result.after_defense = maxi(1, hit.amount - target.current_defense)
	result.after_reduction = int(result.after_defense * (1.0 - target.stats.damage_reduction))
	result.actual_damage = mini(target.health, result.after_reduction)
	result.lethal = result.actual_damage == target.health
	return result

static func apply_counter(result: DamageResult) -> void:
	var slow := result.target.stats.frost_slow
	if result.info.periodic or slow <= 0 or result.actual_damage <= 0:
		return
	var attacker := result.info.source as CharacterBase
	if not is_instance_valid(attacker) or attacker == result.target or not attacker.can_receive_damage():
		return
	if attacker.buff_system:
		attacker.buff_system.apply_buff(BuffData.Type.SLOW, 2.0, slow, result.target)
