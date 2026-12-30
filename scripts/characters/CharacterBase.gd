class_name CharacterBase
extends CharacterBody2D

enum CharacterType { PLAYER, ENEMY, NPC }
enum CharacterState { IDLE, MOVING, ATTACKING, CASTING_SKILL, STUNNED, DEAD }

signal health_changed(old_value: int, new_value: int)
signal mana_changed(old_value: int, new_value: int)
signal character_died(character: CharacterBase)
signal character_respawned(character: CharacterBase)
signal state_changed(old_state: CharacterState, new_state: CharacterState)
signal silenced
signal damage_taken(amount: int, source: Node)
signal damage_dealt(result: DamageResult)

@export var character_type := CharacterType.PLAYER
@export var character_name := "角色"
@export var max_health := 100
@export var health := 100
@export var health_regen_rate := 0.0
@export var max_mana := 100
@export var mana := 100
@export var mana_regen_rate := 5.0
@export var base_speed := 200.0
@export var base_attack_damage := 25
@export var base_defense := 0
@export var attack_range := 400.0
@export var attack_cooldown := 1.0

var stats := CharacterStats.new()
var current_speed: float:
	get: return stats.speed(base_speed)
var current_attack_damage: int:
	get: return stats.attack_damage(base_attack_damage)
var current_defense: int:
	get: return base_defense

var current_state := CharacterState.IDLE
var is_stunned := false
var is_silenced := false
var is_dead := false
var attack_ready := true
var buff_system: BuffSystem
var feedback: CharacterFeedback
var _cooldown: Timer
var _manual_stun := false
var _manual_silence := false
@onready var sprite := get_node_or_null("Sprite2D") as Sprite2D

func _ready() -> void:
	feedback = CharacterFeedback.new(self)
	buff_system = BuffSystem.new(self)
	buff_system.name = "BuffSystem"
	add_child(buff_system)
	buff_system.buff_applied.connect(_on_buff_changed)
	buff_system.buff_updated.connect(_on_buff_changed)
	buff_system.buff_removed.connect(_on_buff_changed)
	buff_system.buff_applied.connect(feedback.buff_label)

	_cooldown = Timer.new()
	_cooldown.one_shot = true
	_cooldown.timeout.connect(func(): attack_ready = true)
	add_child(_cooldown)
	var regen := Timer.new()
	regen.wait_time = 1.0
	regen.autostart = true
	regen.timeout.connect(_on_regen_tick)
	add_child(regen)

func _on_buff_changed(buff: BuffInstance) -> void:
	if buff.buff_type in [BuffData.Type.STUN, BuffData.Type.SILENCE]:
		_refresh_control()
	else:
		stats.recalculate(buff_system)

func can_receive_damage() -> bool:
	return not is_dead and health > 0 and not is_queued_for_deletion()

func take_damage(amount: int, source: Node = null, periodic := false) -> DamageResult:
	var result := DamageSystem.resolve(self, DamageInfo.new(amount, source, periodic))
	if result.actual_damage <= 0:
		return result
	var old_health := health
	health -= result.actual_damage
	# Credit the final hit before death can synchronously complete an encounter.
	if source is CharacterBase:
		source.damage_dealt.emit(result)
	DamageSystem.apply_counter(result)
	health_changed.emit(old_health, health)
	damage_taken.emit(result.actual_damage, source)
	show_damage_effect(result)
	feedback.damage_label(result.actual_damage)
	if result.lethal:
		die()
	return result

func show_damage_effect(result: DamageResult) -> void:
	feedback.flash(Color(1.0, 0.5, 0.5), 0.08, 0.12)
	if not result.info.periodic:
		feedback.shake()

func heal(amount: int) -> void:
	if is_dead or amount <= 0 or health >= max_health:
		return
	var old_health := health
	health = mini(max_health, health + amount)
	health_changed.emit(old_health, health)
	feedback.heal(health - old_health)

func use_mana(amount: int) -> bool:
	if amount < 0 or mana < amount:
		return false
	var old_mana := mana
	mana -= amount
	mana_changed.emit(old_mana, mana)
	return true

func restore_mana(amount: int) -> void:
	if is_dead or amount <= 0 or mana >= max_mana:
		return
	var old_mana := mana
	mana = mini(max_mana, mana + amount)
	mana_changed.emit(old_mana, mana)

func _on_regen_tick() -> void:
	if not is_dead:
		heal(int(health_regen_rate))
		restore_mana(int(mana_regen_rate))

func can_attack() -> bool:
	return attack_ready and not is_stunned and not is_dead

func perform_attack(target_position: Vector2, target: Node = null) -> bool:
	if not can_attack() or global_position.distance_to(target_position) > attack_range:
		return false
	start_attack_cooldown()
	change_state(CharacterState.ATTACKING)
	execute_attack(target_position, target)
	return true

func execute_attack(_target_position: Vector2, _target: Node = null) -> void:
	pass

func attack_cooldown_left() -> float:
	return 0.0 if attack_ready else _cooldown.time_left

func start_attack_cooldown(remaining := -1.0) -> void:
	var duration := attack_cooldown if remaining < 0 else remaining
	if duration > 0:
		attack_ready = false
		_cooldown.start(duration)

func can_cast_skill() -> bool:
	return not is_silenced and not is_stunned and not is_dead

func change_state(next: CharacterState) -> void:
	if current_state == next or (is_dead and next != CharacterState.DEAD):
		return
	if is_stunned and next not in [CharacterState.DEAD, CharacterState.STUNNED]:
		return
	var previous := current_state
	current_state = next
	state_changed.emit(previous, next)

func set_stunned(stunned: bool) -> void:
	_manual_stun = stunned
	_refresh_control()

func set_silenced(value: bool) -> void:
	_manual_silence = value
	_refresh_control()

func _refresh_control() -> void:
	var was_silenced := is_silenced
	is_silenced = _manual_silence or (buff_system and buff_system.has_buff(BuffData.Type.SILENCE))
	if is_silenced and not was_silenced:
		silenced.emit()
	var stunned := _manual_stun or (buff_system and buff_system.has_buff(BuffData.Type.STUN))
	if stunned == is_stunned:
		return
	is_stunned = stunned
	if stunned:
		velocity = Vector2.ZERO
		change_state(CharacterState.STUNNED)
	elif current_state == CharacterState.STUNNED:
		change_state(CharacterState.IDLE)

func die() -> void:
	if is_dead:
		return
	is_dead = true
	change_state(CharacterState.DEAD)
	_cooldown.stop()
	on_death()
	buff_system.clear_all_buffs()
	_manual_stun = false
	_manual_silence = false
	_refresh_control()
	velocity = Vector2.ZERO
	set_physics_process(false)
	feedback.reset()
	play_death_effect()
	character_died.emit(self)

# Once per death, after setting is_dead and before observers count the kill.
func on_death() -> void:
	pass

func play_death_effect() -> void:
	feedback.fade_out()

func respawn() -> void:
	if not is_dead:
		return
	is_dead = false
	health = max_health
	mana = max_mana
	attack_ready = true
	modulate = Color.WHITE
	set_physics_process(true)
	change_state(CharacterState.IDLE)
	character_respawned.emit(self)

func get_distance_to(target: Node2D) -> float:
	return global_position.distance_to(target.global_position)

func get_health_percentage() -> float:
	return float(health) / float(max_health) if max_health > 0 else 0.0

func get_debug_info() -> Dictionary:
	return {
		"character_name": character_name,
		"character_type": str(character_type),
		"health": str(health) + "/" + str(max_health),
		"mana": str(mana) + "/" + str(max_mana),
		"position": global_position,
		"state": CharacterState.keys()[current_state],
		"is_dead": is_dead,
		"is_stunned": is_stunned,
	}
