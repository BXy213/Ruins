extends "res://tests/CombatArena.gd"

const MID := Vector2(640, 360)
var camera: PlayerCamera
var game: Node
var hud: Control
var unit: PlayerCharacter

func _run() -> void:
	capture_dir = "res://.godot/world-qa/camera/"
	rendered = DisplayServer.get_name() != "headless"
	if rendered:
		DirAccess.make_dir_recursive_absolute(capture_dir)
	scene = load("res://Scenes/WorldTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(10)
	unit = scene.get_node("Player")
	camera = unit.get_node("Camera2D")
	game = scene.get_node("GameManager")
	hud = scene.get_node("UI/UIManager/WorldHUD")
	await _drag_and_order()
	await _edges()
	await _interruptions()
	await _practice()
	print("CAMERA_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(4)
	quit(1 if failures else 0)

func _motion(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_MIDDLE if held else 0
	root.push_input(event, true)

func _button(at: Vector2, down: bool, button := MOUSE_BUTTON_MIDDLE) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = down
	root.push_input(event, true)

func _key_event(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	root.push_input(event, true)

func _key(code: Key) -> void:
	_key_event(code, true)
	_key_event(code, false)

func _drag(to: Vector2) -> void:
	_motion(MID)
	_button(MID, true)
	_motion(to, true)
	_button(to, false)

func _center() -> Vector2:
	return camera.get_screen_center_position()

func _drag_and_order() -> void:
	var start := _center()
	check(not camera.top_level and start.is_equal_approx(Vector2(MID.x, WorldLayout.SPAWN.y)), "spawn follows with west map limit")
	_button(MID, true)
	_button(MID, false)
	check(not camera.top_level, "middle click without drag keeps follow")
	_drag(MID - Vector2(230, -120))
	await _step(4, "drag")
	var parked := start + Vector2(230, -120)
	check(camera.top_level and _center().is_equal_approx(parked), "grab from clamped screen center without jumping")
	check(unit.position == WorldLayout.SPAWN and unit.commands.order == PlayerCommandController.Order.IDLE, "drag does not issue orders")
	check(hud.view_rect.get_center().is_equal_approx(hud.map_position(parked)), "minimap frame follows the viewport")
	var goal := Vector2(780, 2600)
	var cursor := unit.get_canvas_transform() * goal
	_motion(cursor)
	_button(cursor, true, MOUSE_BUTTON_RIGHT)
	_button(cursor, false, MOUSE_BUTTON_RIGHT)
	await _step(10)
	check(unit.commands.destination.is_equal_approx(goal) and unit.position.x > WorldLayout.SPAWN.x, "free view click uses current world coordinates")
	check(_center().is_equal_approx(parked), "character runs without dragging free camera")
	_key(KEY_SPACE)
	check(not camera.top_level and absf(_center().y - unit.position.y) < 1, "Space immediately restores follow")
	check(unit.commands.order == PlayerCommandController.Order.MOVE, "Space preserves move order")
	await _step(101)
	check(_center().x > start.x and not hud.view_rect.has_area(), "follow resumes and minimap frame clears")
	_key(KEY_S)
	var skills := unit.get_node("SkillManager")
	skills.learn_skill(SkillRegistry.create_skill("fireball", unit, skills))
	_key(KEY_Q)
	_drag(MID - Vector2(160, -50))
	check(camera.top_level and unit.state_manager.is_selecting_skill(), "aim survives middle drag")
	_key(KEY_SPACE)
	check(unit.state_manager.is_selecting_skill() and _center().distance_to(unit.position) < 1, "Space during aiming returns without casting")
	_key(KEY_ESCAPE)

func _edges() -> void:
	var start := _center()
	_motion(MID)
	_motion(Vector2(1279, 360))
	await _step(9)
	check(camera.top_level and _center().x > start.x + 80, "right edge continuously scrolls")
	_motion(Vector2(1279, 1))
	var previous := _center()
	await _step(8)
	var travelled := _center() - previous
	check(travelled.x > 0 and absf(travelled.x + travelled.y) < 1, "corner scrolls diagonally")
	check(travelled.length() <= camera.edge_speed * 8.1 / 60.0, "diagonal speed is capped")
	_motion(MID)
	previous = _center()
	await _step(6)
	check(_center().is_equal_approx(previous), "moving inward parks camera")
	_motion(Vector2(640, 0))
	await _step(65, "scout")
	check(_center().y < previous.y - 900, "top edge scouts beyond the player")
	check(scene.get_node("WorldManager").world_state.discovered_chunks.size() == 1, "camera alone does not explore new chunks")
	_key(KEY_SPACE)
	_motion(Vector2(640, 1))
	await _step(6)
	check(not camera.top_level and _center().distance_to(unit.position) < 1, "Space wins while pointer remains at edge")
	_motion(MID)
	_motion(Vector2(1, 719))
	await _step(20)
	check(_center().is_equal_approx(Vector2(MID.x, WorldLayout.MAP_SIZE.y - MID.y)), "left and bottom clamp")
	_drag(Vector2(-5000, 6000))
	check(_center().is_equal_approx(Vector2(WorldLayout.MAP_SIZE.x - MID.x, MID.y)), "right and top clamp")
	_drag(MID + Vector2(20, -20))
	check(_center().is_equal_approx(Vector2(WorldLayout.MAP_SIZE.x - MID.x - 20, MID.y + 20)), "reverse immediately after overscroll")
	# Window exit switches to desktop sampling. Compare against the actual
	# pointer without warping the user's mouse. Headless reports the top left.
	_drag(MID + Vector2(980, -840))
	previous = _center()
	_motion(MID)
	_motion(Vector2(1400, 360))
	var expected := camera._edge_vector(root.get_mouse_position()) * camera.edge_speed / 60.0
	await _step(3)
	check((_center() - previous).distance_to(expected * 3) < 1, "outside scroll uses desktop position instead of last motion")
	_motion(MID)
	_key(KEY_SPACE)
	_key_event(KEY_SPACE, true)
	_motion(Vector2(1279, 360))
	await _step(6)
	check(not camera.top_level, "holding Space keeps follow even when the cursor moves to an edge")
	_key_event(KEY_SPACE, false)
	await _step(5)
	check(not camera.top_level, "releasing Space at an edge keeps follow")

func _interruptions() -> void:
	_motion(MID)
	_motion(Vector2(1279, 360))
	await _step(4)
	var parked := _center()
	root.focus_exited.emit()
	await _step(5)
	check(_center().is_equal_approx(parked), "focus loss stops edge scroll")
	_motion(MID)
	_button(MID, true)
	game.pause_game()
	_motion(MID + Vector2(200, 0), true)
	_button(MID, false)
	game.continue_game()
	_motion(MID + Vector2(-60, 10))
	await _step(5)
	check(_center().is_equal_approx(parked), "pause cancels a drag even if released over the menu")
	_key(KEY_B)
	_drag(MID - Vector2(300, 0))
	_motion(Vector2(1279, 360))
	await _step(6)
	check(_center().is_equal_approx(parked), "skill library blocks drag and edge scroll")
	_key(KEY_B)
	_key(KEY_SPACE)
	var panel := Vector2(90, 90)
	_button(panel, true)
	_motion(MID, true)
	_button(MID, false)
	check(not camera.top_level, "HUD press does not start dragging the world")
	unit.controls.set_mode(PlayerInput.Mode.WASD)
	_drag(panel)
	parked = _center()
	_motion(MID)
	check(camera.top_level and _center().is_equal_approx(parked), "WASD drag ends even over the HUD")
	_key(KEY_SPACE)
	check(not camera.top_level, "Space also returns in WASD layout")
	_drag(MID - Vector2(200, 0))
	unit.die()
	game.continue_game()
	await _step(5)
	check(not camera.top_level and _center().is_equal_approx(Vector2(MID.x, WorldLayout.SPAWN.y)), "respawn restores follow at camp")

func _practice() -> void:
	scene.queue_free()
	await _step(3)
	scene = load("res://Scenes/CombatTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	unit = scene.get_node("Player")
	camera = unit.get_node("Camera2D")
	_drag(MID + Vector2(300, 0))
	check(camera.top_level, "practice supports free view")
	_key(KEY_F2)
	await _step(3)
	var expected := unit.position.clamp(MID, WorldLayout.MAP_SIZE - MID)
	check(scene.camp_index == 1 and not camera.top_level and _center().distance_to(expected) < 1, "practice travel restores follow within map bounds")
