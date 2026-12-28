class_name SwiftStrikeSkill
extends SkillBase

func execute_skill_effect(_cast: SkillCastContext) -> void:
	player.buff_system.apply_buff(BuffSystem.BuffType.SPEED_BOOST, data.duration, data.buff_strength, player)
	player.buff_system.apply_buff(BuffSystem.BuffType.STRENGTHEN, data.duration, data.attack_boost, player)
