class_name VoidPrisonSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	FieldArt.play(player, cast.point, &"void_prison", data.radius, data.delay)
	await player.get_tree().create_timer(data.delay, false).timeout
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	FieldArt.play(player, cast.point, &"prison_snap", data.radius, 0.38)
	var damage := attack_damage()
	for enemy in SkillTargeting.in_area(player, cast.point, data.radius):
		enemy.take_damage(damage, player)
		if not enemy.is_dead:
			enemy.buff_system.apply_buff(BuffSystem.BuffType.STUN, data.duration, 1.0, player)
