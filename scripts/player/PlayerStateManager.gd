class_name PlayerStateManager
extends Node

## Routes keyboard and HUD inputs. Skills own target resolution and spending.
enum PlayerState { IDLE, SKILL_SELECTED, SKILL_TARGETING, SKILL_CASTING }

signal state_changed(old_state: PlayerState, new_state: PlayerState)
signal skill_committed(displaced: bool)
signal skill_selected(skill: SkillBase, slot: int)
signal skill_deselected(skill: SkillBase)
signal skill_cast_requested(skill: SkillBase, target_position: Vector2, target_node: Node)

var current_state := PlayerState.IDLE
var selected_skill: SkillBase
var selected_skill_slot := -1
var player: CharacterBase
var skill_manager: Node
var skill_indicator: Node
var _release := Timer.new()

func _init(caster: CharacterBase) -> void:
	player = caster
	skill_manager = player.get_node(GameConstants.NODE_SKILL_MANAGER)

func _ready() -> void:
	skill_indicator = player.get_parent().get_node_or_null(GameConstants.NODE_SKILL_INDICATOR)
	_release.one_shot = true
	_release.timeout.connect(_finish_release)
	add_child(_release)
	player.state_changed.connect(_on_character_state)
	player.silenced.connect(cancel_skill_selection)
	skill_manager.skills_changed.connect(_on_skills_changed)

func _on_skills_changed() -> void:
	if selected_skill and skill_manager.get_skill_instance(selected_skill_slot) != selected_skill:
		cancel_skill_selection()

func _on_character_state(_old: CharacterBase.CharacterState, next: CharacterBase.CharacterState) -> void:
	if next in [CharacterBase.CharacterState.STUNNED, CharacterBase.CharacterState.DEAD]:
		_release.stop()
		cancel_skill_selection()

func start_recovery() -> void:
	_release.start(0.30)

func cancel_attack_pose() -> void:
	_release.stop()
	_finish_release()

func _finish_release() -> void:
	if player.current_state == CharacterBase.CharacterState.ATTACKING:
		var moving := not player.velocity.is_zero_approx()
		player.change_state(CharacterBase.CharacterState.MOVING if moving else CharacterBase.CharacterState.IDLE)

func transition_to_state(next: PlayerState) -> void:
	var previous := current_state
	current_state = next
	state_changed.emit(previous, next)

func handle_skill_key_input(slot: int) -> bool:
	if is_casting_skill():
		return false
	var skill: SkillBase = skill_manager.get_skill_instance(slot)
	if not skill or not skill.can_cast():
		return false
	cancel_skill_selection()
	selected_skill = skill
	selected_skill_slot = slot
	if skill.data.is_auto_cast():
		return _cast(player.global_position)
	transition_to_state(PlayerState.SKILL_SELECTED)
	skill_selected.emit(skill, slot)
	if skill_indicator:
		skill_indicator.show_indicator(skill)
	transition_to_state(PlayerState.SKILL_TARGETING)
	return true

func handle_left_click(position: Vector2) -> bool:
	return try_cast_skill(position)

func try_cast_skill(position: Vector2, target: Node = null) -> bool:
	if current_state != PlayerState.SKILL_TARGETING:
		return false
	return _cast(position, target)

func _cast(position: Vector2, target: Node = null) -> bool:
	var skill := selected_skill
	transition_to_state(PlayerState.SKILL_CASTING)
	skill_cast_requested.emit(skill, position, target)
	var origin := player.global_position
	var success := skill.cast_skill(position, target)
	if success:
		skill_committed.emit(not origin.is_equal_approx(player.global_position))
		_finish_if_current.call_deferred(skill)
	else:
		cancel_skill_selection()
	return success

func _finish_if_current(skill: SkillBase) -> void:
	if selected_skill == skill and is_casting_skill():
		cancel_skill_selection()

func cancel_skill_selection() -> void:
	if not selected_skill:
		return
	var previous := selected_skill
	if skill_indicator:
		skill_indicator.hide_indicator()
	selected_skill = null
	selected_skill_slot = -1
	transition_to_state(PlayerState.IDLE)
	skill_deselected.emit(previous)

func handle_right_click(_position: Vector2) -> bool:
	if is_selecting_skill():
		cancel_skill_selection()
		return true
	# Only an idle right click should start a basic attack.
	return is_casting_skill()

func handle_escape_key() -> bool:
	if is_idle():
		return false
	cancel_skill_selection()
	return true

func is_idle() -> bool:
	return current_state == PlayerState.IDLE

func is_selecting_skill() -> bool:
	return current_state in [PlayerState.SKILL_SELECTED, PlayerState.SKILL_TARGETING]

func is_casting_skill() -> bool:
	return current_state == PlayerState.SKILL_CASTING

func get_selected_skill_slot() -> int:
	return selected_skill_slot
