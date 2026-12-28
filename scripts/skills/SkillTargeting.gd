class_name SkillTargeting
extends RefCounted

## Preview and cast both resolve from current world state and the raw cursor.
static func resolve(caster: CharacterBase, data: SkillData, cursor: Vector2,
		requested: Node = null) -> SkillCastContext:
	var origin := caster.global_position
	var cast := SkillCastContext.new(cursor)
	if data.max_range > 0:
		cast.point = origin + (cursor - origin).limit_length(data.max_range)
	match data.aim:
		SkillData.Aim.SELF:
			cast.point = origin
		SkillData.Aim.NEARBY:
			cast.point = origin
			cast.targets = in_area(caster, origin, data.radius)
			if cast.targets.size() > data.max_targets:
				cast.targets.resize(data.max_targets)
			cast.valid = not cast.targets.is_empty()
		SkillData.Aim.DIRECTION:
			cast.valid = not cursor.is_equal_approx(origin)
		SkillData.Aim.ENEMY:
			# Clamping the search center can redirect a distant click to a different unit.
			var enemy: EnemyCharacter
			if requested == null:
				var tolerance := data.radius if data.radius > 0 else data.selection_radius
				enemy = closest(caster, cursor, tolerance)
			elif is_instance_valid(requested):
				enemy = requested as EnemyCharacter
			cast.valid = _available(enemy) and (data.max_range <= 0 or caster.get_distance_to(enemy) <= data.max_range)
			if cast.valid:
				cast.targets.append(enemy)
		SkillData.Aim.POINT, SkillData.Aim.AREA:
			# Empty ground is a valid destination, even if nothing will be hit.
			pass
	return cast

static func _available(enemy: EnemyCharacter) -> bool:
	return is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.is_queued_for_deletion() \
			and enemy.is_targetable()

static func in_area(caster: CharacterBase, center: Vector2, radius: float) -> Array[EnemyCharacter]:
	var result: Array[EnemyCharacter] = []
	for node in caster.get_tree().get_nodes_in_group(GameConstants.GROUP_ENEMIES):
		var enemy := node as EnemyCharacter
		if _available(enemy) and center.distance_squared_to(enemy.global_position) <= radius * radius:
			result.append(enemy)
	return result

static func closest(caster: CharacterBase, center: Vector2, radius: float, exclude: Array = []) -> EnemyCharacter:
	var best: EnemyCharacter
	var distance := radius * radius
	for node in caster.get_tree().get_nodes_in_group(GameConstants.GROUP_ENEMIES):
		var enemy := node as EnemyCharacter
		if not _available(enemy) or enemy in exclude:
			continue
		var d := center.distance_squared_to(enemy.global_position)
		if d <= distance and (not best or d < distance):
			best = enemy
			distance = d
	return best
