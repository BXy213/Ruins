class_name IceSpikeSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	launch_projectile(cast.point)
