class_name PlayerNavigation
extends RefCounted

## The world's grid supplies waypoints. Test the actual body for shortcuts and
## for the final, unsnapped point (including legal points beside a rock wall).
var path := PackedVector2Array()
var _player: PlayerCharacter
var _world: Node
var _body := PhysicsShapeQueryParameters2D.new()
var _shot := PhysicsShapeQueryParameters2D.new()
var _offset: Vector2
var _previous_distance := INF
var _stalled := 0.0

func _init(player: PlayerCharacter) -> void:
	_player = player
	_world = player.get_parent().get_node_or_null(GameConstants.NODE_WORLD_MANAGER)
	var collider := player.get_node("CollisionShape2D") as CollisionShape2D
	_body.shape = collider.shape
	_body.collision_mask = GameConstants.LAYER_WORLD
	_offset = collider.position
	var circle := CircleShape2D.new()
	circle.radius = 15.1 # Basic projectile collision radius in Projectile.tscn.
	_shot.shape = circle
	_shot.collision_mask = GameConstants.LAYER_WORLD

func reset() -> void:
	path.clear()
	_previous_distance = INF
	_stalled = 0.0

func valid_ground(point: Vector2) -> bool:
	if not point.is_finite() or not Rect2(Vector2.ZERO, WorldLayout.MAP_SIZE).has_point(point):
		return false
	_body.transform = Transform2D(0, point + _offset)
	_body.motion = Vector2.ZERO
	return _player.get_world_2d().direct_space_state.intersect_shape(_body, 1).is_empty()

func can_shoot(point: Vector2) -> bool:
	var origin := _player.global_position
	_shot.transform = Transform2D(0, origin)
	_shot.motion = point - origin
	return _player.get_world_2d().direct_space_state.cast_motion(_shot)[0] >= 1.0

func _clear(origin: Vector2, point: Vector2) -> bool:
	_body.transform = Transform2D(0, origin + _offset)
	_body.motion = point - origin
	return _player.get_world_2d().direct_space_state.cast_motion(_body)[0] >= 1.0

func plan(point: Vector2, chasing := false) -> bool:
	# Keep the last good path when a held pointer crosses a rock or map border.
	var route := _build_route(point, chasing)
	if route.is_empty():
		return false
	reset()
	path = route
	return true

func _build_route(point: Vector2, chasing: bool) -> PackedVector2Array:
	var origin := _player.global_position
	var exact := valid_ground(point)
	if not exact and not chasing:
		return PackedVector2Array()
	if exact and _clear(origin, point):
		return PackedVector2Array([point])
	if not _world or not _world.initialized:
		return PackedVector2Array()
	var grid: PackedVector2Array = _world.find_navigation_path(origin, point)
	if grid.is_empty():
		return PackedVector2Array()
	if exact:
		grid.append(point)
	# Skip grid centers whenever the full character fits through the shortcut.
	var route := PackedVector2Array()
	var first := 0
	while first < grid.size():
		var last := grid.size() - 1
		while last >= first and not _clear(origin, grid[last]):
			last -= 1
		if last < first:
			return PackedVector2Array()
		origin = grid[last]
		route.append(origin)
		first = last + 1
	return route

## Return a speed fraction on the last step so fast units do not overshoot.
func direction(delta: float) -> Vector2:
	var origin := _player.global_position
	while not path.is_empty() and origin.distance_to(path[0]) <= 1.0:
		path.remove_at(0)
		_previous_distance = INF
		_stalled = 0.0
	if path.is_empty() or _player.current_speed <= 0.0:
		return Vector2.ZERO
	var offset := path[0] - origin
	var distance := offset.length()
	_stalled = 0.0 if distance < _previous_distance - 0.01 else _stalled + delta
	_previous_distance = distance
	if _stalled > 0.55:
		reset()
		return Vector2.ZERO
	return offset.limit_length(_player.current_speed * delta) / (_player.current_speed * delta)
