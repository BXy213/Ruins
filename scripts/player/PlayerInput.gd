class_name PlayerInput
extends Node

## GUI controls consume their own events first. HUD slots use the same gate as keys.
var player: PlayerCharacter
var library_open := false:
	set(value):
		library_open = value
		if library_open:
			player.state_manager.cancel_skill_selection()

func _ready() -> void:
	player = get_parent() as PlayerCharacter

func direction() -> Vector2:
	if not player.input_enabled:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()

func _can_act() -> bool:
	return player.input_enabled and not library_open and not player.is_dead and not player.is_stunned

func select_skill(slot: int) -> bool:
	return _can_act() and player.state_manager.handle_skill_key_input(slot)

func _unhandled_input(event: InputEvent) -> void:
	if not _can_act() or not event.is_pressed() or event.is_echo():
		return
	var state := player.state_manager
	if event is InputEventMouseButton:
		var point: Vector2 = player.get_canvas_transform().affine_inverse() * event.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if not state.is_selecting_skill():
					return
				state.handle_left_click(point)
			MOUSE_BUTTON_RIGHT:
				if not state.handle_right_click(point):
					player.perform_attack(point)
			_:
				return
		get_viewport().set_input_as_handled()
		return
	for slot in range(4):
		if event.is_action_pressed("skill_%d" % (slot + 1)):
			select_skill(slot)
			get_viewport().set_input_as_handled()
			return
