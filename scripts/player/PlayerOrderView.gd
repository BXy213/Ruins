class_name PlayerOrderView
extends Node2D

## World-space order feedback. No hit tests or extra colliders are added to enemies.
const Order := PlayerCommandController.Order
const Cursor := PlayerCursor.Shape
const INK := Color("244344")
const MINT := Color("77fff0")
const GOLD := Color("ffdf54")
const CORAL := Color("ff775c")
var player: PlayerCharacter
var commands: PlayerCommandController
var controls: PlayerInput
var cursor := PlayerCursor.new()
var hovered: EnemyCharacter
var _mark := Vector2.ZERO
var _valid := false
var _aggressive := false
var _age := 10.0
var _clock := 0.0

func _ready() -> void:
	name = "OrderView"
	z_index = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as PlayerCharacter
	controls = player.controls
	commands = player.commands
	commands.destination_marked.connect(_mark_ground)

func _exit_tree() -> void:
	cursor.show(Cursor.SYSTEM)

func _mark_ground(point: Vector2, valid: bool, aggressive: bool) -> void:
	_mark = point
	_valid = valid
	_aggressive = aggressive
	_age = 0.0

func _process(delta: float) -> void:
	if get_tree().paused:
		cursor.show(Cursor.SYSTEM)
		return
	visible = controls.mode == PlayerInput.Mode.MOBA and controls.can_act()
	hovered = null
	if not visible:
		_age = 10.0
		cursor.show(Cursor.SYSTEM)
		return
	_clock += delta
	_age += delta
	var point := get_global_mouse_position()
	if get_viewport().gui_get_hovered_control() or not get_viewport_rect().has_point(get_viewport().get_mouse_position()):
		cursor.show(Cursor.SYSTEM)
	elif player.state_manager.is_selecting_skill():
		var indicator := player.state_manager.skill_indicator
		cursor.show(Cursor.AIM if not indicator or indicator.valid else Cursor.BLOCKED)
	elif controls.attack_move_armed:
		cursor.show(Cursor.AIM if commands.navigation.valid_ground(point) else Cursor.BLOCKED)
	else:
		if not controls.holding_move:
			hovered = commands.enemy_at(point)
		if hovered:
			cursor.show(Cursor.SWORD)
		else:
			cursor.show(Cursor.HAND if commands.navigation.valid_ground(point) else Cursor.BLOCKED)
	queue_redraw()

func _draw() -> void:
	var preview := player.state_manager.skill_indicator
	if controls.attack_move_armed:
		draw_dashed_line(Vector2.ZERO, to_local(get_global_mouse_position()), Color("945a33a0"), 2, 7)
		_range_circle(GOLD)
	elif hovered and not player.state_manager.is_selecting_skill():
		_range_circle(MINT)
	_draw_route()
	_draw_mark()
	if PlayerCommandController.available(controls.inspected) and controls.inspected != commands.target:
		_brackets(controls.inspected, MINT)
	if PlayerCommandController.available(hovered) and hovered != commands.target:
		_brackets(hovered, Color.WHITE)
	if PlayerCommandController.available(commands.target):
		_brackets(commands.target, GOLD, true)
	if preview and preview.visible and PlayerCommandController.available(preview.highlighted_enemy):
		_brackets(preview.highlighted_enemy, preview.skill.data.color, false, 6.0)
	_draw_attack_clock()

func _range_circle(color: Color) -> void:
	draw_arc(Vector2.ZERO, player.attack_range, 0, TAU, 144, Color(INK, 0.55), 3, true)
	draw_arc(Vector2.ZERO, player.attack_range, 0, TAU, 144, Color(color, 0.85), 1.5, true)

func _draw_route() -> void:
	var chasing := commands.order == Order.ATTACK
	if commands.order == Order.IDLE or (not chasing and _age > 1.15):
		return
	var alpha := 0.8 if chasing else clampf(1.15 - _age, 0.0, 0.85)
	var color := MINT if commands.order == Order.MOVE else GOLD
	var previous := Vector2(0, 21)
	for point in commands.navigation.path:
		var end := to_local(point)
		if chasing and point == commands.destination and PlayerCommandController.available(commands.target):
			end = to_local(commands.target.foot_ring.global_position)
		if previous.distance_to(end) > 4:
			draw_dashed_line(previous, end, Color(INK, alpha * 0.8), 3.0, 6)
			draw_dashed_line(previous, end, Color(color, alpha), 1.5, 6)
		previous = end

func _draw_mark() -> void:
	var at := to_local(commands.destination if _valid else _mark)
	if not _valid:
		if _age < 0.5:
			for sign_x in [-1, 1]:
				var axis := Vector2(8 * sign_x, 8)
				draw_line(at - axis, at + axis, INK, 6, true)
				draw_line(at - axis, at + axis, CORAL, 3, true)
		return
	if commands.order not in [Order.MOVE, Order.ATTACK_MOVE]:
		return
	var color := GOLD if _aggressive else MINT
	var pulse := maxf(0.0, 1.0 - _age * 3.0)
	draw_set_transform(at, 0, Vector2(1, 0.52))
	for width in [5, 2]:
		draw_arc(Vector2.ZERO, 12 + 12 * pulse, 0, TAU, 32, INK if width == 5 else color, width, true)
	draw_set_transform(Vector2.ZERO)
	var tip := at - Vector2(0, 7 + 6 * pulse)
	var arrow := PackedVector2Array([tip + Vector2(-7, -6), tip, tip + Vector2(7, -6)])
	draw_polyline(arrow, INK, 5, true)
	draw_polyline(arrow, color, 2.5, true)

func _brackets(unit: EnemyCharacter, color: Color, locked := false, extra := 0.0) -> void:
	var ring := unit.foot_ring
	var at := to_local(ring.global_position)
	draw_set_transform(at, 0, Vector2(1, 0.48))
	# Leave a gap on the front edge for poison, stun and other glyphs.
	for side in [0.0, PI]:
		for width in [5, 2]:
			draw_arc(Vector2.ZERO, ring.radius + 7 + extra, side - 0.72, side + 0.72, 20, INK if width == 5 else color, width, true)
	draw_set_transform(Vector2.ZERO)
	if locked:
		var tip := to_local(unit.global_position) - Vector2(0, unit._sprite_height() * 0.5 + 15 + sin(_clock * 6) * 2)
		var triangle := PackedVector2Array([tip + Vector2(-8, -8), tip, tip + Vector2(8, -8)])
		draw_colored_polygon(triangle, GOLD)
		triangle.append(triangle[0])
		draw_polyline(triangle, INK, 2.0, true)

func _draw_attack_clock() -> void:
	var progress := 0.0
	var color := MINT
	if commands.windup > 0:
		progress = minf(1, commands.windup / commands.WINDUP)
		color = GOLD
		if PlayerCommandController.available(commands.target):
			var at := to_local(commands.target.global_position).normalized() * 18
			draw_circle(at, 9 * progress, Color("37e0c485"))
			CombatFX.glint(self, at, progress * 6, Color("fff7c4"))
	elif not player.attack_ready and player.attack_cooldown > 0:
		progress = 1.0 - player.attack_cooldown_left() / player.attack_cooldown
	if progress <= 0.001:
		return
	draw_set_transform(Vector2(0, 21), 0, Vector2(1, 0.4))
	draw_arc(Vector2.ZERO, 30, 0.15, PI - 0.15, 44, INK, 5, true)
	draw_arc(Vector2.ZERO, 30, 0.15, 0.15 + (PI - 0.3) * progress, 44, color, 3, true)
	draw_set_transform(Vector2.ZERO)
