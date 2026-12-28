class_name SnipeSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	cast.target.take_damage(attack_damage(), player)
	SpellLink.play(player, cast.target, &"snipe")
