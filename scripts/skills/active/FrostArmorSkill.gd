class_name FrostArmorSkill
extends SkillBase

func execute_skill_effect(_cast: SkillCastContext) -> void:
	player.buff_system.apply_buff(BuffSystem.BuffType.FROST_ARMOR, data.duration, data.buff_strength, player)
