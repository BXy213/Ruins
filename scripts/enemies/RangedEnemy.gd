class_name RangedEnemy
extends EnemyCharacter

var preferred_distance := 250.0
var min_distance := 100.0
var max_distance := 350.0
var strafe_timer := 0.0
var strafe_direction := Vector2.ZERO

func _init() -> void:
	super._init(preload("res://resources/enemies/ranged_soldier.tres"))

func update_passive(delta: float) -> void:
	if attack.active:
		return
	strafe_timer -= delta
	if strafe_timer <= 0:
		strafe_timer = randf_range(1.0, 3.0)
		strafe_direction = Vector2.from_angle(randf() * TAU)

func decide(distance: float, _delta: float) -> void:
	var direction := global_position.direction_to(current_target.global_position)
	if distance < min_distance:
		move_towards(global_position - direction * 50)
	elif distance > max_distance:
		move_towards(current_target.global_position - direction * preferred_distance, 0.8)
	elif can_attack():
		perform_attack(current_target.global_position, current_target)
	else:
		var step := direction.orthogonal() * strafe_direction.x + direction * strafe_direction.y
		move_towards(global_position + step * 50, 0.7)

func release_attack() -> void:
	# Spawn at the drawn bow, without jumping past an intervening wall.
	var offset := 18.0 if EnemyMovement.clear_distance(self, attack.aim, 34.0) >= 34.0 else 0.0
	create_attack_projectile(offset)

func get_ai_description() -> String:
	return "远程小兵AI - 侧移游走、拉弓瞄准、锁定放箭"
