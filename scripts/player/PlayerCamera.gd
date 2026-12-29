class_name PlayerCamera
extends Camera2D

## Follow as a child of Player. In free view the camera keeps a world position,
## leaving Camera2D.offset available for combat shake in both modes.
@export_range(1, 64) var edge_width := 14.0
@export_range(0, 2400, 10) var edge_speed := 960.0

@onready var player: PlayerCharacter = get_parent()
@onready var _pointer := get_viewport_rect().get_center()
var _dragging := false
var _outside := false
var _edge_armed := false
var _space_held := false
var _resume_smoothing := true

func _ready() -> void:
	get_window().mouse_exited.connect(func(): _outside = true)
	get_window().mouse_entered.connect(func(): _outside = false)
	get_window().focus_exited.connect(_stop_gesture)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_stop_gesture()

func _stop_gesture() -> void:
	_dragging = false
	_space_held = false
	_edge_armed = false

func follow_player() -> void:
	_stop_gesture()
	_resume_edges()
	if top_level:
		top_level = false
		position = Vector2.ZERO
		position_smoothing_enabled = _resume_smoothing
	reset_smoothing()
	force_update_scroll()

func _resume_edges() -> void:
	# Recenter wins over a cursor parked at the edge until it moves inward.
	_edge_armed = not _outside and _edge_vector(_pointer).is_zero_approx()

func _can_control() -> bool:
	return player.input_enabled and not player.is_dead and not player.controls.library_open and get_window().has_focus()

func _input(event: InputEvent) -> void:
	if not _can_control():
		_stop_gesture()
		return
	# Space is also UI accept. Consume both edges before a focused skill button.
	if event is InputEventKey and event.keycode == KEY_SPACE:
		if event.pressed and not event.echo:
			follow_player()
		_space_held = event.pressed
		if not _space_held:
			_resume_edges()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		# A drag can end over a HUD panel that consumes the release.
		if not event.pressed and _dragging:
			_dragging = false
			_pointer = event.position
			_resume_edges()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and is_current():
		if _dragging:
			_pan(_pointer - event.position)
		_pointer = event.position
		if not _dragging and not _edge_armed:
			_resume_edges()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
		if is_current() and _can_control() and not _space_held:
			_dragging = true
			_edge_armed = false
			_pointer = event.position
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_current() or not _can_control():
		_stop_gesture()
		return
	if not _edge_armed or _space_held:
		return
	var point := _pointer
	if _outside:
		# Native windows can stop delivering motion events outside the client.
		# Convert desktop pixels through the window's stretch and letterboxing.
		var window := get_window()
		var pixels := DisplayServer.mouse_get_position() - window.position
		point = window.get_final_transform().affine_inverse() * Vector2(pixels)
	_pan(_edge_vector(point) * edge_speed * delta)

func _edge_vector(point: Vector2) -> Vector2:
	var margin := Vector2.ONE * edge_width
	var inner := point.clamp(margin, get_viewport_rect().size - margin)
	return ((point - inner) / edge_width).clamp(-Vector2.ONE, Vector2.ONE).limit_length()

func _pan(screen_delta: Vector2) -> void:
	if screen_delta.is_zero_approx():
		return
	# Detach from the actually visible center, including any follow lag or map
	# limits. Clamp the anchor too so reversing direction never has a dead zone.
	var center := global_position if top_level else get_screen_center_position() - offset
	var half_view := get_viewport_rect().size * 0.5 / zoom
	var start := Vector2(limit_left, limit_top)
	var end := Vector2(limit_right, limit_bottom)
	var inset := half_view.min((end - start) * 0.5)
	var target := (center + screen_delta / zoom).clamp(start + inset, end - inset)
	if center.is_equal_approx(target):
		return
	if not top_level:
		_resume_smoothing = position_smoothing_enabled
		position_smoothing_enabled = false
		top_level = true
	global_position = target
	force_update_scroll()
