class_name PlayerInput
extends Node

## The two layouts share skills and GUI routing, but never share movement keys.
enum Mode { MOBA, WASD }
const MOBA_KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R]
const HOLD_DELAY := 0.10
const HOLD_INTERVAL := 1.0 / 30.0
const HOLD_MIN_DISTANCE := 3.0
static var preferred_mode := Mode.MOBA

signal mode_changed
var mode := preferred_mode
var player: PlayerCharacter
var attack_move_armed := false
var holding_move := false
var inspected: EnemyCharacter
var _hold_pointer: Vector2
var _last_sample: Vector2
var _repeat_in := 0.0
var library_open := false:
	set(value):
		library_open = value
		if library_open:
			reset()

func _ready() -> void:
	player = get_parent() as PlayerCharacter
	get_window().focus_exited.connect(_end_hold)
	get_window().mouse_exited.connect(_end_hold)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_end_hold()

func _end_hold() -> void:
	holding_move = false

func set_mode(value: Mode, remember := false) -> void:
	reset()
	mode = value
	if remember:
		preferred_mode = value
	mode_changed.emit()

func reset() -> void:
	_end_hold()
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
		if holding_move:
			_update_hold(delta)
		return player.commands.step(delta)
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()

func _update_hold(delta: float) -> void:
	_repeat_in -= delta
	if _repeat_in > 0.00001:
		return
	_repeat_in += HOLD_INTERVAL
	if get_viewport().gui_get_hovered_control():
		return
	# A stationary screen cursor still points at new ground as the camera moves.
	var point := player.get_canvas_transform().affine_inverse() * _hold_pointer
	if point.distance_to(_last_sample) < HOLD_MIN_DISTANCE:
		return
	_last_sample = point
	player.commands.steer_to(point)

func can_act() -> bool:
	return player.input_enabled and not library_open and not player.is_dead and not player.is_stunned and player.can_process()

func select_skill(slot: int) -> bool:
	if not can_act():
		return false
	attack_move_armed = false
	var accepted := player.state_manager.handle_skill_key_input(slot)
	if accepted and player.state_manager.is_selecting_skill():
		_end_hold()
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
		_end_hold()
		player.state_manager.cancel_skill_selection()
		attack_move_armed = not attack_move_armed

func cancel_preview() -> bool:
	if attack_move_armed:
		attack_move_armed = false
		return true
	return player.state_manager.handle_escape_key()

# Only terrain presses that pass the GUI start steering. Observe releases here
# so releasing over a panel cannot leave a movement gesture active.
func _input(event: InputEvent) -> void:
	if not holding_move:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_end_hold()
	elif event is InputEventMouseMotion:
		_hold_pointer = event.position

func _unhandled_input(event: InputEvent) -> void:
	if not can_act() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		if _mouse(event):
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

func _mouse(event: InputEventMouseButton) -> bool:
	var button := event.button_index
	var point := player.get_canvas_transform().affine_inverse() * event.position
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
				holding_move = true
				_hold_pointer = event.position
				_last_sample = point
				_repeat_in = HOLD_DELAY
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
