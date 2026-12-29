class_name DrainLifeSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	var result := cast.target.take_damage(attack_damage(), player)
	player.heal(int(result.actual_damage * data.lifesteal))
	SpellLink.play(cast.target, player, &"drain_life")
