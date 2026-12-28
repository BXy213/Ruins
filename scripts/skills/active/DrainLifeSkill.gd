class_name DrainLifeSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	var damage := attack_damage()
	cast.target.take_damage(damage, player)
	player.heal(int(damage * data.lifesteal))
	SpellLink.play(cast.target, player, &"drain_life")
