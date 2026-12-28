class_name SonicWaveSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	launch_projectile(cast.point)
