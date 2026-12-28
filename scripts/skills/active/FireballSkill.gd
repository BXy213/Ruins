class_name FireballSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	player.buff_system.apply_buff(BuffSystem.BuffType.DAMAGE_BOOST, data.duration, data.attack_boost, player)
	# This fireball benefits from the boost as well.
	launch_projectile(cast.point)
