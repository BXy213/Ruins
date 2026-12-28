@abstract
class_name SkillBase
extends RefCounted

var data: SkillData
var player: CharacterBase
var skill_manager: Node
var cooldown_timer: SceneTreeTimer
var _committing := false

var skill_id: String:
	get: return data.skill_id
var skill_name: String:
	get: return data.display_name
var mana_cost: int:
	get: return data.mana_cost
var cooldown: float:
	get: return data.cooldown
var description: String:
	get: return data.description

func _init(caster: CharacterBase, manager: Node, profile: SkillData) -> void:
	player = caster
	skill_manager = manager
	data = profile

func get_cooldown_remaining() -> float:
	return maxf(0.0, cooldown_timer.time_left) if cooldown_timer else 0.0

func can_cast() -> bool:
	return not _committing and is_instance_valid(player) and player.is_inside_tree() \
			and player.can_process() and player.can_cast_skill() and player.mana >= mana_cost \
			and get_cooldown_remaining() <= 0.0

func resolve_target(position: Vector2, target: Node = null) -> SkillCastContext:
	return SkillTargeting.resolve(player, data, position, target)

func cast_skill(position: Vector2 = Vector2.ZERO, target: Node = null) -> bool:
	if not can_cast():
		return false
	var cast := resolve_target(position, target)
	if not cast.valid:
		return false
	# use_mana emits a synchronous signal. A listener must not spend twice.
	_committing = true
	if not player.use_mana(mana_cost):
		_committing = false
		return false
	if cooldown > 0:
		cooldown_timer = player.get_tree().create_timer(cooldown, false)
	execute_skill_effect(cast)
	_committing = false
	return true

@abstract func execute_skill_effect(cast: SkillCastContext) -> void

func attack_damage() -> int:
	return int(player.current_attack_damage * data.damage_multiplier)

func launch_projectile(point: Vector2, primary := true) -> void:
	ProjectileSpawner.launch(player, data.projectile, player.global_position.direction_to(point), attack_damage(), primary)
