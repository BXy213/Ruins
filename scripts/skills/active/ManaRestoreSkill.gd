class_name ManaRestoreSkill
extends SkillBase

func execute_skill_effect(_cast: SkillCastContext) -> void:
	player.buff_system.apply_buff(BuffSystem.BuffType.MANA_REGEN, data.duration, data.buff_strength, player)
