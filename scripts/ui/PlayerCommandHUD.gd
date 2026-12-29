class_name PlayerCommandHUD
extends Control

## Compact order hints sit beside the four skill slots. Left-click inspection
## has its own selection and never redirects the current attack.
const Order := PlayerCommandController.Order
var controls: PlayerInput
var commands: PlayerCommandController
var _hint := Label.new()
var _attack_move := Button.new()
var _inspection := Panel.new()
var _title := Label.new()
var _details := Label.new()
var _notice := ""
var _remaining := 0.0

func _init(player: PlayerCharacter) -> void:
	name = "CommandHUD"
	controls = player.controls
	commands = player.commands

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(_hint, Vector2(338, 40), Vector2(-358, -120))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_stylebox_override("normal", UIStyleFactory.frame())
	_attack_move.name = "AttackMove"
	_attack_move.text = "攻击移动  A"
	_attack_move.tooltip_text = "左键选择目的地，沿途攻击射程内最近的敌人"
	_attack_move.toggle_mode = true
	_attack_move.pressed.connect(controls.arm_attack_move)
	_attack_move.add_theme_stylebox_override("pressed", UIStyleFactory.frame(UIStyleFactory.JADE, Color("ffda76")))
	_attack_move.add_theme_color_override("font_pressed_color", UIStyleFactory.PAPER)
	_place(_attack_move, Vector2(105, 48), Vector2(-358, -68))
	var stop := Button.new()
	stop.text = "停止  S"
	stop.name = "Stop"
	stop.pressed.connect(controls.reset)
	_place(stop, Vector2(68, 48), Vector2(-242, -68))

	_inspection.name = "Inspection"
	add_child(_inspection)
	_inspection.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_inspection.size = Vector2(338, 68)
	_inspection.position = Vector2((size.x - _inspection.size.x) / 2, 18)
	for label in [_title, _details]:
		_inspection.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(_inspection.size.x, 24)
	_title.position.y = 8
	_title.add_theme_font_size_override("font_size", 17)
	_details.position.y = 35
	_details.add_theme_font_size_override("font_size", 14)
	_inspection.hide()
	controls.mode_changed.connect(_refresh_mode)
	commands.notice.connect(_notify)
	_refresh_mode()

func _place(control: Control, dimensions: Vector2, offset: Vector2) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	control.size = dimensions
	control.position = size + offset

func _refresh_mode() -> void:
	visible = controls.mode == PlayerInput.Mode.MOBA
	_remaining = 0
	_inspection.hide()

func _notify(message: String) -> void:
	_notice = message
	_remaining = 0.85

func _process(delta: float) -> void:
	if not visible:
		return
	_remaining -= delta
	_attack_move.set_pressed_no_signal(controls.attack_move_armed)
	_attack_move.disabled = not controls.can_act()
	_hint.text = _hint_text()
	var unit := controls.inspected
	if not PlayerCommandController.available(unit):
		controls.inspected = null
		_inspection.hide()
		return
	_inspection.show()
	_title.text = "%s     HP  %d / %d" % [unit.character_name, unit.health, unit.max_health]
	_details.text = "攻击 %d     射程 %d     移速 %d" % [unit.current_attack_damage, unit.attack_range, unit.current_speed]

func _hint_text() -> String:
	if controls.library_open:
		return "B  关闭技能调配"
	if commands.player.is_stunned:
		return "眩晕中"
	if controls.attack_move_armed:
		return "左键指定攻击移动位置    Esc 取消"
	if commands.player.state_manager.is_selecting_skill():
		return "左键施放    右键移动或攻击    Esc 取消"
	if _remaining > 0:
		return _notice
	if PlayerCommandController.available(commands.target):
		var action := "接近" if commands.order == Order.ATTACK and not commands.navigation.path.is_empty() else "连续攻击"
		return "%s  ·  %s" % [action, commands.target.character_name]
	match commands.order:
		Order.ATTACK_MOVE: return "攻击移动中    S 停止"
		Order.MOVE: return "按住右键连续移动    S 停止"
		_: return "右键移动或攻击    左键查看敌人"
