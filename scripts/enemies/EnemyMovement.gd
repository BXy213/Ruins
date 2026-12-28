class_name EnemyMovement
extends RefCounted

const Constants = preload("res://scripts/core/GameConstants.gd")
var path := PackedVector2Array()
var refresh := 0.0

func reset() -> void:
	path.clear()
	refresh = 0.0

func direction(enemy: EnemyCharacter, target: Vector2) -> Vector2:
	var origin := enemy.global_position
	if not is_instance_valid(enemy.encounter_owner):
		return origin.direction_to(target)
	var collider := enemy.get_node("CollisionShape2D") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.motion = target - origin
	query.collision_mask = Constants.LAYER_WORLD
	if enemy.get_world_2d().direct_space_state.cast_motion(query)[0] >= 1.0:
		return origin.direction_to(target)
	if refresh <= 0:
		var world: Node = enemy.encounter_owner.world
		path = world.find_navigation_path(origin, target)
		refresh = 0.35
		if path.size() > 1 and world.is_walkable(origin):
			path.remove_at(0)
	while not path.is_empty() and origin.distance_to(path[0]) < 12:
		path.remove_at(0)
	return Vector2.ZERO if path.is_empty() else origin.direction_to(path[0])

static func clear_distance(enemy: EnemyCharacter, axis: Vector2, distance: float) -> float:
	var origin := enemy.global_position
	var ray := PhysicsRayQueryParameters2D.create(origin, origin + axis * distance, Constants.LAYER_WORLD)
	var hit := enemy.get_world_2d().direct_space_state.intersect_ray(ray)
	return distance if hit.is_empty() else origin.distance_to(hit.position)
