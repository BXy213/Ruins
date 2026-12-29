class_name PlayerCommandController
extends RefCounted

## One persistent order. Skill aiming and inspection do not replace the order.
enum Order { IDLE, MOVE, ATTACK, ATTACK_MOVE }

signal destination_marked(point: Vector2, valid: bool, aggressive: bool)
signal notice(message: String)

const WINDUP := 0.16
const MAX_PURSUIT := 640.0
const REPATH_INTERVAL := 0.22

var order := Order.IDLE
var target: EnemyCharacter
var destination: Vector2
var navigation: PlayerNavigation
var windup := 0.0
var player: PlayerCharacter
var _pursuit := 0.0
var _last_position: Vector2
var _refresh := 0.0
var _scan := 0.0

func _init(unit: PlayerCharacter) -> void:
	player = unit
	navigation = PlayerNavigation.new(unit)
	unit.state_manager.skill_committed.connect(_on_skill_committed)

# A disappearing camp can free its members between physics and drawing.
# Validate before typed argument conversion, which rejects freed Godot objects.
static func available(unit: Variant) -> bool:
	return is_instance_valid(unit) and unit is EnemyCharacter and not unit.is_queued_for_deletion() and unit.is_targetable()

## Selection includes the visible pose and foot ring, even for small colliders.
func enemy_at(point: Vector2) -> EnemyCharacter:
	var pick: EnemyCharacter
	var best := INF
	for enemy: EnemyCharacter in player.get_tree().get_nodes_in_group(GameConstants.GROUP_ENEMIES):
		if not available(enemy):
			continue
		var radius := enemy.foot_ring.radius
		var offset := point - enemy.global_position
		var distance := offset.length_squared()
		if distance < best and absf(offset.x) <= radius + 3 and absf(offset.y) <= radius * 1.25:
			best = distance
			pick = enemy
	return pick

func stop() -> void:
	order = Order.IDLE
	target = null
	navigation.reset()
	_cancel_attack()
	player.velocity = Vector2.ZERO
	if player.current_state == CharacterBase.CharacterState.MOVING:
		player.change_state(CharacterBase.CharacterState.IDLE)

func _cancel_attack() -> void:
	windup = 0.0
	player.state_manager.cancel_attack_pose()

func move_to(point: Vector2, aggressive := false) -> void:
	stop()
	destination = point
	_scan = 0
	var valid := navigation.plan(point)
	destination_marked.emit(point, valid, aggressive)
	if not valid:
		notice.emit("无法到达")
		return
	order = Order.ATTACK_MOVE if aggressive else Order.MOVE

## Refresh a ground order without cancelling the walk or replaying click feedback.
## A held button can steer again after reaching its previous destination.
func steer_to(point: Vector2) -> void:
	if order not in [Order.MOVE, Order.IDLE] or not navigation.plan(point):
		return
	destination = point
	if order == Order.IDLE:
		order = Order.MOVE
		destination_marked.emit(point, true, false)

func attack(unit: EnemyCharacter) -> void:
	if not available(unit) or (order == Order.ATTACK and target == unit):
		return
	stop()
	order = Order.ATTACK
	target = unit
	_pursuit = 0
	_last_position = player.global_position
	_refresh = 0

func _on_skill_committed(displaced: bool) -> void:
	# A blink must never be undone by the path that led to it.
	if displaced:
		stop()
	elif order != Order.IDLE:
		_cancel_attack()

func _in_range(unit: EnemyCharacter) -> bool:
	var distance := player.get_distance_to(unit)
	return distance > 0.001 and distance <= player.attack_range and navigation.can_shoot(unit.global_position)

func _find_nearest() -> EnemyCharacter:
	var best: EnemyCharacter
	var nearest := INF
	for unit: EnemyCharacter in player.get_tree().get_nodes_in_group(GameConstants.GROUP_ENEMIES):
		if not available(unit):
			continue
		var distance := player.get_distance_to(unit)
		if distance < nearest and _in_range(unit):
			nearest = distance
			best = unit
	return best

func _attack_step(delta: float) -> void:
	if player.state_manager.is_casting_skill() or player.attack_cooldown_left() > WINDUP:
		return
	player.velocity = Vector2.ZERO
	player.change_state(CharacterBase.CharacterState.ATTACKING)
	windup += delta
	if windup >= WINDUP and player.can_attack():
		# Sample again on release. The resulting projectile is a normal straight shot.
		windup = 0.0
		player.update_facing_direction(target.global_position - player.global_position)
		player.perform_attack(target.global_position, target)

func _pursue(delta: float) -> Vector2:
	_pursuit += player.global_position.distance_to(_last_position)
	_last_position = player.global_position
	if _pursuit >= MAX_PURSUIT:
		stop()
		notice.emit("已到追击上限")
		return Vector2.ZERO
	if _in_range(target):
		navigation.reset()
		_attack_step(delta)
		return Vector2.ZERO
	_cancel_attack()
	_refresh -= delta
	var at := target.global_position
	if navigation.path.is_empty() or (_refresh <= 0 and destination.distance_to(at) > 15):
		_refresh = REPATH_INTERVAL
		destination = at
		if not navigation.plan(at, true):
			stop()
			notice.emit("目标不可达")
			return Vector2.ZERO
	return _follow(delta)

func _follow(delta: float) -> Vector2:
	var motion := navigation.direction(delta)
	if navigation.path.is_empty():
		var blocked := player.global_position.distance_to(destination) > 3
		stop()
		if blocked:
			destination_marked.emit(destination, false, false)
			notice.emit("无法到达")
	return motion

func step(delta: float) -> Vector2:
	match order:
		Order.MOVE:
			return _follow(delta)
		Order.ATTACK:
			if available(target):
				return _pursue(delta)
			stop()
		Order.ATTACK_MOVE:
			if not available(target) or not _in_range(target):
				if windup > 0:
					_cancel_attack()
				target = null
				_scan -= delta
				if _scan <= 0:
					_scan = 0.1
					target = _find_nearest()
			if target:
				_attack_step(delta)
			else:
				return _follow(delta)
	return Vector2.ZERO
