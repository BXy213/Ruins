class_name PlayerInput
extends Node

## The two layouts share skills and GUI routing, but never share movement keys.
enum Mode { MOBA, WASD }
const MOBA_KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R]
static var preferred_mode := Mode.MOBA

signal mode_changed
var mode := preferred_mode
var player: PlayerCharacter
var attack_move_armed := false
var inspected: EnemyCharacter
var library_open := false:
	set(value):
		library_open = value
		if library_open:
			reset()

func _ready() -> void:
	player = get_parent() as PlayerCharacter

func set_mode(value: Mode, remember := false) -> void:
	reset()
	mode = value
	if remember:
		preferred_mode = value
	mode_changed.emit()

func reset() -> void:
	attack_move_armed = false
	inspected = null
	player.state_manager.cancel_skill_selection()
	player.commands.stop()

func slot_name(slot: int) -> String:
	return "QWER"[slot] if mode == Mode.MOBA else str(slot + 1)

func direction(delta: float) -> Vector2:
	if not player.input_enabled or player.is_stunned or player.is_dead:
		return Vector2.ZERO
	if mode == Mode.MOBA:
		return player.commands.step(delta)
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()

func can_act() -> bool:
	return player.input_enabled and not library_open and not player.is_dead and not player.is_stunned and player.can_process()

func select_skill(slot: int) -> bool:
	if not can_act():
		return false
	attack_move_armed = false
	var accepted := player.state_manager.handle_skill_key_input(slot)
	if not accepted and mode == Mode.MOBA:
		var skill: SkillBase = player.state_manager.skill_manager.get_skill_instance(slot)
		var reason := "升级后可学习技能"
		if skill:
			if player.is_silenced:
				reason = "沉默中"
			elif player.mana < skill.mana_cost:
				reason = "魔力不足"
			else:
				reason = "技能尚未就绪"
		player.commands.notice.emit(reason)
	return accepted

func arm_attack_move() -> void:
	if can_act() and mode == Mode.MOBA:
		player.state_manager.cancel_skill_selection()
		attack_move_armed = not attack_move_armed

func cancel_preview() -> bool:
	if attack_move_armed:
		attack_move_armed = false
		return true
	return player.state_manager.handle_escape_key()

func _unhandled_input(event: InputEvent) -> void:
	if not can_act() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		var point: Vector2 = player.get_canvas_transform().affine_inverse() * event.position
		if _mouse(event.button_index, point):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and _key(event):
		get_viewport().set_input_as_handled()

func _key(event: InputEventKey) -> bool:
	if mode == Mode.WASD:
		for slot in range(4):
			if event.is_action_pressed("skill_%d" % (slot + 1)):
				select_skill(slot)
				return true
		return false
	var code := event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	match code:
		KEY_A: arm_attack_move()
		KEY_S: reset()
		_:
			var slot := MOBA_KEYS.find(code)
			if slot < 0:
				return false
			select_skill(slot)
	return true

func _mouse(button: MouseButton, point: Vector2) -> bool:
	var state := player.state_manager
	if mode == Mode.WASD:
		if button == MOUSE_BUTTON_LEFT and state.is_selecting_skill():
			state.handle_left_click(point)
		elif button == MOUSE_BUTTON_RIGHT:
			if not state.handle_right_click(point):
				player.perform_attack(point)
		else:
			return false
		return true

	match button:
		MOUSE_BUTTON_RIGHT:
			cancel_preview()
			var enemy := player.commands.enemy_at(point)
			if enemy:
				player.commands.attack(enemy)
			else:
				player.commands.move_to(point)
		MOUSE_BUTTON_LEFT:
			if state.is_selecting_skill():
				if not state.handle_left_click(point):
					player.commands.notice.emit("无效目标或超出射程")
			elif attack_move_armed:
				attack_move_armed = false
				player.commands.move_to(point, true)
			elif not state.is_casting_skill():
				inspected = player.commands.enemy_at(point)
		_:
			return false
	return true
