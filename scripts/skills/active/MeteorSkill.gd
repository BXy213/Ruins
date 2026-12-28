class_name MeteorSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	# Snapshot damage on release, then sample occupants at landing.
	var damage := attack_damage()
	FieldArt.play(player, cast.point, &"meteor", data.radius, data.delay)
	await player.get_tree().create_timer(data.delay, false).timeout
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	FieldArt.play(player, cast.point, &"impact", data.radius, 0.55)
	for enemy in SkillTargeting.in_area(player, cast.point, data.radius):
		enemy.take_damage(damage, player)
