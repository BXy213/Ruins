extends "res://tests/CombatArena.gd"

const Order := PlayerCommandController.Order
var unit: PlayerCharacter
var orders: PlayerCommandController
var controls: PlayerInput
var manager: Node
var ui: Control
var game: Node
var shots: Array[int] = []

func _run() -> void:
	capture_dir = "res://.godot/world-qa/orders/"
	await setup_arena(1.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	unit = player as PlayerCharacter
	orders = unit.commands
	controls = unit.controls
	manager = player.get_node("SkillManager")
	game = scene.get_node("GameManager")
	ui = scene.get_node("UI/UIManager")
	scene.get_node("UI").show()
	player.position = CENTER
	unit.input_enabled = true
	unit.set_physics_process(true)
	player.mana_regen_rate = 0
	effects.child_entered_tree.connect(_record)
	for id in ["fireball", "ice_spike", "heal", "meteor", "blink"]:
		manager.learn_skill(SkillRegistry.create_skill(id, player, manager))
	await _step(6)
	await _movement()
	await _hold_movement()
	await _attacking()
	await _pursuit()
	await _attack_move()
	await _casting()
	await _lifecycle()
	await _layout()
	await _live_camp()
	var deadline := Time.get_ticks_msec() + 3000
	while scene.get_node("CombatFeedback").get_child_count() > 0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await _step(1)
	print("ORDER_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(4)
	quit(1 if failures else 0)

func _record(node: Node) -> void:
	if node is Projectile and node.visual_id == &"basic" and node.source == unit:
		shots.append(frame)

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func _motion(at: Vector2, holding := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT if holding else 0
	root.push_input(motion, true)

func _button(at: Vector2, button: MouseButton, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.position = at
	click.pressed = down
	root.push_input(click, true)

func _press(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_motion(at)
	for down in [true, false]:
		_button(at, button, down)

func _hold(point: Vector2) -> void:
	var at := player.get_canvas_transform() * point
	_motion(at)
	_button(at, MOUSE_BUTTON_RIGHT, true)

func _steer(point: Vector2) -> void:
	_motion(player.get_canvas_transform() * point, true)

func _right(point: Vector2) -> void:
	_press(player.get_canvas_transform() * point, MOUSE_BUTTON_RIGHT)

func _left(point: Vector2) -> void:
	_press(player.get_canvas_transform() * point)

func _click(button: Button) -> void:
	_press(button.get_global_rect().get_center())

func _dummy(point: Vector2, id := "melee_soldier") -> EnemyCharacter:
	var enemy := EnemyFactory.create_enemy(id)
	enemy.position = point
	enemy.collision_layer = GameConstants.LAYER_ENEMY
	enemy.collision_mask = GameConstants.MASK_WORLD_AND_PLAYERS
	scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.get_node("TargetScan").stop()
	return enemy

func _movement() -> void:
	for index in range(1, PlayerCursor.ICONS.size()):
		var texture := PlayerCursor.ICONS[index]
		var bounds := Rect2(Vector2.ZERO, texture.get_size())
		check(bounds.size == Vector2(32, 32) and bounds.has_point(PlayerCursor.HOTSPOTS[index]), "cursor texture and hotspot %d" % index)
	check(controls.mode == PlayerInput.Mode.MOBA and ui.skill_buttons[0].shortcut_label == "Q", "mouse layout is the default")
	Input.action_press("move_right")
	await _step(4)
	Input.action_release("move_right")
	check(unit.position == CENTER, "WASD movement isolated")
	var point := CENTER + Vector2(221, -47)
	_right(point)
	await _step(12, "move")
	check(orders.order == Order.MOVE and player.position.x > CENTER.x and shots.is_empty(), "right click ground begins moving without shooting")
	_press(Vector2(100, 100), MOUSE_BUTTON_RIGHT)
	check(orders.destination == point, "minimap consumes right clicks")
	await _step(70)
	check(player.position.distance_to(point) < 1.5 and orders.order == Order.IDLE, "arrives at exact off-grid destination")
	_right(CENTER)
	await _step(10)
	_key(KEY_S)
	var stop := player.position
	await _step(9)
	check(player.position == stop and orders.order == Order.IDLE, "S cancels the path")
	_right(Vector2(1130, 2280))
	await _step(4, "blocked")
	check(orders.order == Order.IDLE and player.position == stop, "rock destination rejected")
	player.position = Vector2(1120, 2080)
	var end := Vector2(1120, 2380)
	_right(end)
	check(orders.navigation.path.size() > 1, "route bends around a rock shelf")
	await _step(30)
	var before := player.position
	game.pause_game()
	await _step(15)
	check(player.position == before and orders.order == Order.MOVE, "pause freezes a route")
	game.continue_game()
	await _step(260)
	check(player.position.distance_to(end) < 1.5 and orders.order == Order.IDLE, "physical route reaches the far side")
	player.position = CENTER

func _hold_movement() -> void:
	var east := CENTER + Vector2(280, 0)
	var north := CENTER + Vector2(40, -180)
	var west := CENTER - Vector2(190, 0)
	var hud := Vector2(90, 90)
	var enemy := _dummy(CENTER + Vector2(165, -60))
	var states: Array[int] = []
	var marks: Array[Vector2] = []
	var record_state := func(_old, next): states.append(next)
	var record_mark := func(at, _valid, _aggressive): marks.append(at)
	unit.state_changed.connect(record_state)
	orders.destination_marked.connect(record_mark)
	_hold(east)
	_steer(north)
	await _step(3)
	check(orders.destination == east and unit.velocity.x > 0, "first click is immediate and tap ignores early pointer drift")
	await _step(4)
	check(orders.destination == north and unit.velocity.y < 0, "held right turns after a short delay")
	_steer(west)
	await _step(2)
	check(orders.destination == west and unit.velocity.x < 0, "turn within two physics ticks")
	_steer(enemy.position)
	await _step(4, "steer")
	check(orders.order == Order.MOVE and orders.target == null and orders.destination == enemy.position, "steering across an enemy never switches to attack")
	check(states == [CharacterBase.CharacterState.MOVING] and marks == [east], "steering preserves walk state and click animation")
	unit.state_changed.disconnect(record_state)
	orders.destination_marked.disconnect(record_mark)
	_steer(Vector2(1130, 2280))
	await _step(5)
	check(orders.destination == enemy.position and unit.velocity.x > 0, "crossing a rock keeps the last walkable route")
	_steer(west)
	await _step(4)
	check(orders.destination == west and unit.velocity.x < 0, "steering recovers after a rock")
	_motion(hud, true)
	await _step(5)
	check(orders.destination == west, "HUD is not a ground destination")
	_button(hud, MOUSE_BUTTON_RIGHT, false)
	_motion(player.get_canvas_transform() * north)
	await _step(90)
	check(orders.order == Order.IDLE and unit.position.distance_to(west) < 1.5, "release over HUD finishes only the last valid route")
	_hold(west + Vector2(10, 0))
	await _step(10)
	_steer(north)
	await _step(3)
	check(orders.order == Order.MOVE and orders.destination == north, "hold can restart after reaching a nearby point")
	_key(KEY_S)
	_steer(east)
	await _step(9)
	check(orders.order == Order.IDLE and unit.velocity.is_zero_approx(), "S stops repeats until a fresh press")
	_button(player.get_canvas_transform() * east, MOUSE_BUTTON_RIGHT, false)
	player.position = CENTER
	_hold(enemy.position)
	_steer(north)
	await _step(7)
	check(orders.order == Order.ATTACK and orders.target == enemy, "holding on an enemy preserves the initial attack")
	_key(KEY_S)
	_button(player.get_canvas_transform() * north, MOUSE_BUTTON_RIGHT, false)
	enemy.queue_free()
	_hold(east)
	_key(KEY_Q)
	_steer(north)
	await _step(9)
	check(unit.state_manager.is_selecting_skill() and orders.destination == east, "aiming takes the cursor without aborting the route")
	_key(KEY_ESCAPE)
	_button(player.get_canvas_transform() * north, MOUSE_BUTTON_RIGHT, false)
	_hold(west)
	game.pause_game()
	_button(hud, MOUSE_BUTTON_RIGHT, false)
	game.continue_game()
	_motion(player.get_canvas_transform() * north)
	await _step(9)
	check(orders.destination == west, "release during pause cannot restart steering")
	_hold(east)
	root.focus_exited.emit()
	_motion(player.get_canvas_transform() * west)
	await _step(9)
	check(orders.destination == east, "focus loss ends steering")
	_button(hud, MOUSE_BUTTON_RIGHT, false)
	_key(KEY_S)
	_hold(east)
	_key(KEY_A)
	_steer(west)
	await _step(8)
	check(controls.attack_move_armed and orders.destination == east, "attack move preview takes over steering")
	_button(hud, MOUSE_BUTTON_RIGHT, false)
	_key(KEY_S)
	player.position = Vector2(1120, 2080)
	_hold(Vector2(1120, 2390))
	_steer(Vector2(1190, 2410))
	await _step(9)
	check(orders.destination == Vector2(1190, 2410) and orders.navigation.path.size() > 1, "held destination can replan around a rock shelf")
	_button(hud, MOUSE_BUTTON_RIGHT, false)
	_key(KEY_S)
	player.position = CENTER

func _attacking() -> void:
	var enemy := _dummy(CENTER + Vector2(230, -70))
	var archer := _dummy(CENTER + Vector2(280, 92), "ranged_soldier")
	await _step(3)
	_left(enemy.position)
	await _step(2)
	check(controls.inspected == enemy and ui.get_node("CommandHUD/Inspection").visible and orders.order == Order.IDLE, "inspect without attacking")
	_key(KEY_Q)
	_right(archer.position)
	check(unit.state_manager.is_idle() and player.mana == 100, "right click enemy cancels aiming without spending")
	await _step(4, "target")
	check(orders.target == archer and controls.inspected == enemy and orders.windup > 0 and shots.is_empty(), "inspection and windup are independent")
	_right(CENTER + Vector2.LEFT * 100)
	await _step(4)
	check(shots.is_empty() and player.attack_ready and player.position.x < CENTER.x, "walk cancels before release without cooldown")
	_right(archer.position)
	await _step(2)
	_right(enemy.position)
	await _step(4)
	_right(enemy.position)
	await _step(8, "release")
	check(shots.size() == 1 and orders.target == enemy, "switch target and re-click without restarting windup")
	var launch := player.position
	_right(launch + Vector2.DOWN * 150)
	await _step(4)
	check(player.position.y > launch.y and not player.attack_ready and orders.order == Order.MOVE, "walking cancels recovery and preserves cooldown")
	_key(KEY_S)
	await _step(28)
	check(enemy.health == 75 and archer.health == archer.max_health, "launched projectile survives movement")
	_right(enemy.position)
	await _step(120)
	check(shots.size() == 4 and shots[1] - shots[0] >= 47 and shots[2] - shots[1] >= 47, "continuous attacks respect attack period")
	await _step(50)
	check(enemy.is_dead and orders.order == Order.IDLE and archer.health == archer.max_health, "single-target kill stops without retargeting")
	check(not controls.inspected and not ui.get_node("CommandHUD/Inspection").visible, "inspection clears on death")
	_right(archer.position)
	await _step(4)
	archer.begin_encounter_return()
	await _step(8)
	check(orders.order == Order.IDLE and shots.size() == 4, "return interrupts a pending shot")
	archer.queue_free()
	await _step(3)

func _pursuit() -> void:
	player.position = CENTER
	var enemy := _dummy(CENTER + Vector2(514, 0))
	await _step(2)
	_right(enemy.position)
	await _step(13, "chase")
	check(orders.target == enemy and player.position.x > CENTER.x and shots.size() == 4, "out-of-range click closes distance")
	await _step(40)
	check(shots.size() == 5 and player.get_distance_to(enemy) <= 400 and player.velocity.is_zero_approx(), "stop and release in range")
	_left(enemy.position)
	enemy.queue_free()
	await _step(4)
	check(orders.order == Order.IDLE and not controls.inspected, "freed target cancels direct attack and inspection")
	player.position = Vector2(1120, 2080)
	enemy = _dummy(Vector2(1120, 2380))
	await _step(3)
	_right(enemy.position)
	await _step(60)
	check(shots.size() == 5 and orders.navigation.path.size() > 0, "wall blocks direct fire and causes a detour")
	await _step(155)
	check(shots.size() > 5 and enemy.health < 100, "open line of fire after rounding corner")
	_key(KEY_S)
	enemy.queue_free()
	await _step(60)
	player.position = CENTER
	var runner := _dummy(CENTER + Vector2.RIGHT * 520)
	await _step(2)
	_right(runner.position)
	for i in range(213):
		runner.position = player.position + Vector2.RIGHT * 520
		await _step(1)
	check(orders.order == Order.IDLE and player.position.x - CENTER.x < 645 and player.position.x - CENTER.x >= 640, "pursuit travel is bounded")
	runner.queue_free()
	await _step(3)

func _attack_move() -> void:
	player.position = CENTER
	var near := _dummy(CENTER + Vector2(103, -35))
	var far := _dummy(CENTER + Vector2(190, 52))
	near.health = 25
	far.health = 25
	await _step(4)
	_key(KEY_A)
	await _step(3, "range")
	check(controls.attack_move_armed and orders.order == Order.IDLE, "A previews range without committing")
	_key(KEY_ESCAPE)
	check(not controls.attack_move_armed and not paused, "escape disarms A before pause")
	_click(ui.get_node("CommandHUD/AttackMove"))
	_key(KEY_SPACE)
	check(controls.attack_move_armed, "Space cannot activate the last focused HUD button")
	var goal := CENTER + Vector2(-133, 12)
	_left(goal)
	await _step(3)
	check(orders.order == Order.ATTACK_MOVE and orders.target == near, "attack-move selects nearest candidate")
	await _step(29)
	check(near.is_dead and orders.target == far, "attack-move reacquires after first kill")
	await _step(117)
	check((not is_instance_valid(far) or far.is_dead) and orders.order == Order.IDLE and player.position.distance_to(goal) < 1.5, "attack-move resumes travel and finishes")

func _casting() -> void:
	player.position = CENTER
	player.mana = 100
	_key(KEY_W)
	check(unit.state_manager.get_selected_skill_slot() == 1, "W selects ice without moving")
	_right(CENTER + Vector2(-190, 0))
	await _step(4)
	check(unit.state_manager.is_idle() and player.mana == 100 and player.position.x < CENTER.x, "right click cancels aim and retreats immediately")
	_key(KEY_R)
	_key(KEY_ESCAPE)
	check(not paused and orders.order == Order.MOVE, "escape keeps previous movement")
	_key(KEY_Q)
	_left(CENTER + Vector2(130, 65))
	await _step(4)
	check(orders.order == Order.MOVE and player.mana == 85 and _projectile(&"fireball") != null, "directional spell keeps movement")
	_key(KEY_E)
	await _step(2)
	check(player.mana == 55 and unit.state_manager.is_idle(), "E casts a self skill once")
	await _step(5)
	_key(KEY_R)
	_left(CENTER + Vector2(150, 110))
	await _step(3)
	check(player.mana == 15 and orders.order == Order.MOVE, "ground-targeted skill keeps travel")
	manager.swap_skill(0, manager.owned_skills["blink"])
	player.mana = 100
	_key(KEY_Q)
	var landing := CENTER + Vector2.DOWN * 120
	_left(landing)
	await _step(5)
	check(orders.order == Order.IDLE and player.position.distance_to(landing) < 1.0, "blink discards the previous path")
	_key(KEY_A)
	_key(KEY_B)
	_right(CENTER + Vector2(430, 0))
	_key(KEY_Q)
	check(ui.skill_swap_panel.visible and orders.order == Order.IDLE and not controls.attack_move_armed, "library cancels previews and blocks orders")
	_key(KEY_ESCAPE)
	await _step(12)

func _lifecycle() -> void:
	player.position = CENTER
	var enemy := _dummy(CENTER + Vector2(160, 10))
	await _step(2)
	_right(enemy.position)
	await _step(4)
	var elapsed := orders.windup
	game.pause_game()
	await _step(20)
	check(elapsed > 0 and orders.windup == elapsed, "pause keeps attack windup frozen")
	game.continue_game()
	var count := shots.size()
	player.set_stunned(true)
	await _step(20)
	player.set_stunned(false)
	check(orders.order == Order.IDLE and shots.size() == count, "stun breaks the order and pending shot")
	_right(enemy.position)
	await _step(4)
	player.die()
	game.continue_game()
	await _step(15)
	check(orders.order == Order.IDLE and player.position == WorldLayout.SPAWN and shots.size() == count, "respawn starts clean")
	enemy.queue_free()

func _layout() -> void:
	player.position = CENTER
	_right(CENTER + Vector2(200, 0))
	await _step(4)
	game.pause_game()
	await _step(3)
	var toggle: Button = game.content.get_node("ControlMode")
	_click(toggle)
	check(controls.mode == PlayerInput.Mode.WASD and orders.order == Order.IDLE and ui.skill_buttons[0].shortcut_label == "1", "pause menu switches layout and cancels orders")
	game.continue_game()
	await _step(4)
	var before := unit.position
	_hold(CENTER + Vector2(160, 0))
	check(not player.attack_ready and orders.order == Order.IDLE, "legacy right click shoots immediately")
	_steer(CENTER + Vector2(205, 60))
	await _step(9)
	check(not controls.holding_move and unit.position == before, "holding the legacy shot never starts walking")
	_button(unit.get_canvas_transform() * (CENTER + Vector2(205, 60)), MOUSE_BUTTON_RIGHT, false)
	_key(KEY_2)
	check(unit.state_manager.is_selecting_skill(), "legacy number key selects a skill")
	_right(CENTER + Vector2.LEFT * 160)
	check(unit.state_manager.is_idle() and orders.order == Order.IDLE, "legacy right click only cancels targeting")
	game.pause_game()
	await _step(3)
	_click(toggle)
	game.continue_game()
	await _step(5)
	check(controls.mode == PlayerInput.Mode.MOBA and ui.skill_buttons[1].shortcut_label == "W", "switch back to mouse layout")

# Use a fresh normal run, the following camera, full AI and native mouse/key
# events. No teleports, stat edits, granted skills or direct damage.
func _live_camp() -> void:
	await _step(65)
	scene.queue_free()
	await _step(4)
	scene = load("res://Scenes/WorldTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(12)
	unit = scene.get_node("Player")
	player = unit
	game = scene.get_node("GameManager")
	var world := scene.get_node("WorldManager")
	var camp: EncounterPoint = world.encounters[0]
	check(player.position == WorldLayout.SPAWN and unit.level == 1, "live run starts at camp")
	_right(Vector2(1100, 2600))
	await _step(236)
	check(camp.state == EncounterPoint.State.ACTIVE and player.position.distance_to(Vector2(1100, 2600)) < 1.5, "right click activates a live encounter")
	_key(KEY_A)
	_left(Vector2(1600, 2600))
	await _step(93, "camp")
	check(unit.commands.order == Order.ATTACK_MOVE and unit.commands.target != null, "acquire a moving soldier in the live camp")
	for i in range(770):
		if paused:
			break
		await _step(1)
	await _step(4)
	check(world.enemies_killed == 3 and camp.state == EncounterPoint.State.CLEARED, "live attack move clears all three guards")
	check(unit.level == 2 and paused and game.choices.is_visible_in_tree(), "live XP still pauses for first choice")
	if game.choices.get_child_count() > 0:
		_click(game.choices.get_child(0))
		await _step(6)
		check(not paused and unit.state_manager.skill_manager.get_skill_instance(0) != null, "first choice equips Q and resumes the run")
		_key(KEY_S)
		check(unit.commands.order == Order.IDLE, "stop after a level choice")
		# Do not send motion events. The camera alone changes the ground point.
		await _step(75)
		var cursor := Vector2(900, 360)
		_motion(cursor)
		_button(cursor, MOUSE_BUTTON_RIGHT, true)
		var initial := unit.commands.destination
		await _step(110)
		check(unit.position.x > initial.x + 40 and unit.commands.destination.x > initial.x + 180, "fixed screen cursor keeps moving past first click as camera follows")
		_button(cursor, MOUSE_BUTTON_RIGHT, false)
		var final := unit.commands.destination
		await _step(12)
		check(unit.commands.destination == final, "release fixes world destination even as camera moves")
		_key(KEY_S)
