class_name PlayerCharacter
extends CharacterBase

const EXPERIENCE_PER_LEVEL := PlayerProgression.EXPERIENCE_PER_LEVEL
signal player_leveled_up(new_level: int)

var progression := PlayerProgression.new()
var movement := PlayerMovement.new()
var visual := PlayerVisual.new()
var commands: PlayerCommandController
var controls: PlayerInput
var state_manager: PlayerStateManager
var input_enabled := true:
	set(value):
		input_enabled = value
		if not value and controls:
			controls.reset()

@export var experience: int:
	get: return progression.experience
	set(value): progression.experience = value
@export var level: int = 1:
	get: return progression.level
	set(value): progression.level = value
@onready var player_sprite: Sprite2D = $Sprite2D

func _init() -> void:
	character_type = CharacterType.PLAYER
	character_name = "玩家"
	max_health = 150
	health = max_health
	attack_cooldown = 0.8

func _ready() -> void:
	super._ready()
	add_to_group(GameConstants.GROUP_CHARACTERS)
	add_to_group(GameConstants.GROUP_PLAYERS)
	visual.setup(self)
	progression.leveled_up.connect(_on_level_up)
	state_manager = PlayerStateManager.new(self)
	state_manager.name = GameConstants.NODE_STATE_MANAGER
	add_child(state_manager)
	commands = PlayerCommandController.new(self)
	controls = PlayerInput.new()
	controls.name = "PlayerInput"
	add_child(controls)
	add_child(PlayerOrderView.new())
	state_changed.connect(_on_control_state)

func _on_control_state(_old: CharacterState, next: CharacterState) -> void:
	if next in [CharacterState.DEAD, CharacterState.STUNNED]:
		controls.reset()
		visual.update_walk_animation(0, Vector2.ZERO)

func _physics_process(delta: float) -> void:
	movement.step(self, controls.direction(delta), delta)
	if commands.windup > 0:
		visual.attack_pose(global_position.direction_to(commands.target.global_position), commands.windup / commands.WINDUP)
	elif player_sprite.rotation != 0.0:
		visual.attack_pose(Vector2.ZERO, 0.0)

func _draw() -> void:
	visual.draw_ring()

func update_walk_animation(delta: float, direction: Vector2) -> void:
	visual.update_walk_animation(delta, direction)

func update_facing_direction(direction: Vector2) -> void:
	visual.update_facing_direction(direction)

func execute_attack(target_position: Vector2, _target: Node = null) -> void:
	state_manager.start_recovery()
	create_basic_attack_projectile(target_position)

func create_basic_attack_projectile(target_pos: Vector2) -> void:
	var direction := global_position.direction_to(target_pos)
	ProjectileSpawner.launch(self, preload("res://resources/projectiles/basic.tres"), direction, current_attack_damage)

func show_release(direction: Vector2) -> void:
	visual.show_release(direction)

func gain_experience(amount: int) -> void:
	progression.gain_experience(self, amount)

func _on_level_up(new_level: int) -> void:
	if not is_dead:
		visual.show_level_up()
	player_leveled_up.emit(new_level)

func play_death_effect() -> void:
	visual.show_death()

func respawn() -> void:
	if is_dead:
		input_enabled = true
		super.respawn()

func get_debug_info() -> Dictionary:
	var info := super.get_debug_info()
	info.merge({
		"level": level,
		"experience": experience,
		"buffs_count": buff_system.active_buffs.size() if buff_system else 0,
		"velocity": velocity
	})
	return info
