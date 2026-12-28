class_name HealSkill
extends SkillBase

func execute_skill_effect(_cast: SkillCastContext) -> void:
	player.buff_system.apply_buff(BuffSystem.BuffType.REGENERATION, data.duration, data.buff_strength, player)
