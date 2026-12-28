class_name BomberEnemy
extends EnemyCharacter

var explosion_radius := 100.0
var explosion_damage_multiplier := 2.0
var chase_speed_boost := 1.3

func _init() -> void:
	super._init(preload("res://resources/enemies/bomber.tres"))

func decide(distance: float, _delta: float) -> void:
	if distance <= attack_range:
		perform_attack(current_target.global_position, current_target)
	else:
		move_towards(current_target.global_position, chase_speed_boost)

func configure_attack() -> void:
	visual.field_style = &"fuse"
	attack.radius = explosion_radius
	attack.follows_caster = true

func release_attack() -> void:
	die()

# A completed fuse and lethal damage converge on the same guarded death.
func on_death() -> void:
	visual.field_effect(&"impact", explosion_radius, 0.5)
	var player := get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if player and not player.is_dead and get_distance_to(player) <= explosion_radius:
		player.take_damage(int(current_attack_damage * explosion_damage_multiplier), self)
	queue_free()

func get_ai_description() -> String:
	return "自爆兵AI - 冲向玩家并引爆"
