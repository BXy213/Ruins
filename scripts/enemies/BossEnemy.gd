class_name BossEnemy
extends EnemyCharacter

const BLAST_RADIUS := 110.0
const BLAST_DELAY := 0.90
var preferred_distance := 150.0
var min_distance := 120.0
var max_distance := 200.0
var summon_cooldown := 15.0
var summon_remaining := 0.0
var encounter_summon_index := 0
var second_phase := false
var next_blast := false
var casting_blast := false
var move_timer := 0.0
var move_direction := Vector2.ZERO

func _init() -> void:
	super._init(preload("res://resources/enemies/boss.tres"))

func update_passive(delta: float) -> void:
	if not is_instance_valid(current_target) or current_target.is_dead:
		return
	summon_remaining -= delta
	if summon_remaining <= 0 and not attack.active:
		summon_remaining = summon_cooldown
		visual.field_effect(&"summon", 105, 0.8)
		summon_minions()

func decide(distance: float, delta: float) -> void:
	if not second_phase and health * 2 <= max_health:
		second_phase = true
		next_blast = true
		visual.burst(global_position, &"boss_orb", Vector2.UP)
		visual.field_effect(&"summon", 76, 0.52)
	var axis := global_position.direction_to(current_target.global_position)
	if distance < min_distance:
		move_towards(global_position - axis * 60, 0.7)
	elif distance > max_distance:
		move_towards(current_target.global_position - axis * preferred_distance, 0.5)
	else:
		if can_attack():
			perform_attack(current_target.global_position, current_target)
		if not attack.active:
			_strafe(axis, delta)

func _strafe(axis: Vector2, delta: float) -> void:
	move_timer -= delta
	if move_timer <= 0:
		move_direction = axis.orthogonal() if randf() < 0.7 else axis
		if randf() < 0.5:
			move_direction *= -1
		move_timer = randf_range(2.0, 4.0)
	var spot := global_position + move_direction * 50
	if spot.distance_to(current_target.global_position) < max_distance * 1.2:
		move_towards(spot, 0.4)

func configure_attack() -> void:
	casting_blast = second_phase and next_blast
	next_blast = second_phase and not casting_blast
	if casting_blast:
		visual.field_style = &"boss_warning"
		attack.radius = BLAST_RADIUS
		attack.release_time = BLAST_DELAY

func release_attack() -> void:
	if not casting_blast:
		super.release_attack()
		return
	var center := attack.center(global_position)
	visual.field_effect(&"boss_blast", attack.radius, 0.5, center)
	if center.distance_to(attack.target.global_position) <= attack.radius:
		attack.target.take_damage(current_attack_damage, self)

func summon_minions() -> void:
	if not is_instance_valid(encounter_owner) or not can_process_enemy_ai():
		return
	encounter_summon_index += 1
	var types: Array[String] = ["elite_melee", "ranged_soldier", "ranged_soldier", "splitter"]
	encounter_owner.request_reinforcements(self, types, "summon_%d" % encounter_summon_index)

func get_ai_description() -> String:
	return "BOSS AI - 召唤小兵，半血后交替释放暗球和定点爆破"
