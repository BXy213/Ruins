class_name MeleeStrike
extends RefCounted

const Constants = preload("res://scripts/core/GameConstants.gd")
const SLICES := 24

static func pursue(unit: EnemyCharacter, distance: float, prediction := 0.0, pace := 1.0) -> void:
	var target := unit.current_target
	var axis := unit.global_position.direction_to(target.global_position)
	if distance <= unit.attack_range and EnemyMovement.clear_distance(unit, axis, distance) >= distance:
		if unit.can_attack():
			unit.perform_attack(target.global_position, target)
	else:
		unit.move_towards(target.global_position + target.velocity * prediction, pace)

# Warning and damage sample the same local polygon.
static func sector(unit: EnemyCharacter) -> PackedVector2Array:
	var half_angle := deg_to_rad(unit.data.sector_degrees) * 0.5
	var points := PackedVector2Array([Vector2.ZERO])
	for i in range(SLICES + 1):
		var angle := lerpf(-half_angle, half_angle, float(i) / SLICES)
		points.append(unit.attack.aim.rotated(angle) * unit.attack_range)
	return points

static func connects(unit: EnemyCharacter) -> bool:
	var target := unit.attack.target
	var offset := target.global_position - unit.global_position
	if EnemyMovement.clear_distance(unit, offset.normalized(), offset.length()) < offset.length():
		return false
	var shape := ConvexPolygonShape2D.new()
	shape.points = sector(unit)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = unit.global_transform
	query.collision_mask = Constants.LAYER_PLAYER
	for contact in unit.get_world_2d().direct_space_state.intersect_shape(query):
		if contact.collider == target:
			return true
	return false
