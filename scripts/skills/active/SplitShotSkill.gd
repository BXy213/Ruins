class_name SplitShotSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	for i in range(cast.targets.size()):
		launch_projectile(cast.targets[i].global_position, i == 0)
