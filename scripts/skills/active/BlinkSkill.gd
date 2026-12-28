class_name BlinkSkill
extends SkillBase

func resolve_target(position: Vector2, target: Node = null) -> SkillCastContext:
	var cast := super.resolve_target(position, target)
	var world := player.get_tree().current_scene.get_node_or_null(GameConstants.NODE_WORLD_MANAGER)
	if world:
		cast.point = world.find_blink_position(player.global_position, cast.point)
	cast.valid = not cast.point.is_equal_approx(player.global_position)
	return cast

func execute_skill_effect(cast: SkillCastContext) -> void:
	FieldArt.play(player, player.global_position, &"blink", 42, 0.32)
	player.global_position = cast.point
	FieldArt.play(player, cast.point, &"blink", 42, 0.38)
