extends Node

## 开局解锁全部技能，按 B 调配。关闭后按原有初始技能和升级选技规则开局。
@export var start_with_all_skills := false
@export var enable_verbose_logs := false
@export_enum("debug", "info", "warning", "error") var verbose_log_level := "debug"

@onready var player = $"../Player"
@onready var skills = $"../Player/SkillManager"
@onready var world = $"../WorldManager"
@onready var panel: Control = $"../UI/RunPanel"
@onready var content := panel.get_node("Center/Panel/Content")
@onready var choices: VBoxContainer = content.get_node("Choices")
@onready var actions: HBoxContainer = content.get_node("Actions")

var run: RunState
var total_damage_dealt: int:
	get: return run.damage
var pending_choices: int:
	get: return run.pending_choices
var victory: bool:
	get: return run.phase == RunState.Phase.WON
## Only MainMenu and floor transitions supply a session. F6 stays isolated.
var session: RunSession

func _enter_tree() -> void:
	DebugLog.configure(enable_verbose_logs, DebugLog.level_from_name(verbose_log_level))
	run = session.state if session else RunState.new()
	run.floor_state = $"../WorldManager".world_state
	# Set the starting list before SkillManager and the HUD run their _ready methods.
	if start_with_all_skills and run.player_data.is_empty():
		$"../Player/SkillManager".initial_skills = SkillRegistry.get_skill_ids()

func _ready() -> void:
	panel.theme = UIStyleFactory.meadow_theme()
	var style := UIStyleFactory.frame()
	style.set_content_margin_all(24)
	content.get_parent().add_theme_stylebox_override("panel", style)
	UIStyleFactory.primary(actions.get_node("Continue"))
	content.get_node("ControlMode").pressed.connect(_switch_controls)
	player.player_leveled_up.connect(_on_level_up)
	player.damage_dealt.connect(_on_player_damage_dealt)
	player.character_died.connect(_on_player_died)
	world.final_objective_cleared.connect(_on_victory)
	if session:
		session.attach(player, world)
		world.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	else:
		set_process(false)

func _on_world_ready() -> void:
	if pending_choices > 0:
		_offer_skills()
	elif run.phase == RunState.Phase.FLOOR_CLEARED:
		_show_floor_clear()
	else:
		session.checkpoint()

func _process(_delta: float) -> void:
	if session.dirty:
		session.checkpoint()

func _on_player_damage_dealt(result: DamageResult) -> void:
	if result.target.character_type == CharacterBase.CharacterType.ENEMY:
		run.damage += result.actual_damage

func _show_panel(title: String, message: String, choosing := false) -> void:
	get_tree().paused = true
	content.get_node("Title").text = title
	content.get_node("Message").text = message
	actions.visible = not choosing
	actions.get_node("Continue").visible = not victory
	actions.get_node("Continue").text = "继续游戏"
	actions.get_node("Menu").text = "返回主菜单"
	content.get_node("ControlMode").hide()
	choices.visible = choosing
	panel.show()

func pause_game() -> void:
	if not get_tree().paused:
		var message := "等级 %d    击杀 %d" % [player.level, world.enemies_killed]
		if session:
			message = run.floor_title() + "    " + message
			if not session.can_save():
				message += "\n脱战并等待临时状态结束后可保存"
			elif session.save_error != OK:
				message += "\n自动保存失败，可重试保存"
		_show_panel("游戏暂停", message)
		if session and session.can_save():
			actions.get_node("Menu").text = "保存并返回"
		content.get_node("ControlMode").show()
		_update_controls_label()

func _switch_controls() -> void:
	var next := PlayerInput.Mode.WASD if player.controls.mode == PlayerInput.Mode.MOBA else PlayerInput.Mode.MOBA
	player.controls.set_mode(next, true)
	_update_controls_label()

func _update_controls_label() -> void:
	var moba: bool = player.controls.mode == PlayerInput.Mode.MOBA
	content.get_node("ControlMode").text = "当前  鼠标 + QWER     切换为 WASD" if moba else "当前  WASD + 1234     切换为鼠标操作"

func _on_player_died(_player: CharacterBase) -> void:
	if victory:
		return
	if not session:
		_show_panel("你已倒下", "继续游戏后从安全营地复活")
	elif run.phase == RunState.Phase.PLAYING:
		if run.resolve_death(false, false) == RunState.DeathOutcome.DEFEAT:
			_finish_adventure("冒险失败")

func _on_victory() -> void:
	if session:
		if run.phase != RunState.Phase.PLAYING:
			return
		run.complete_floor()
		if run.phase == RunState.Phase.FLOOR_CLEARED:
			_offer_skills()
		else:
			_finish_adventure("冒险胜利")
		return
	run.phase = RunState.Phase.WON
	run.pending_choices = 0
	_show_panel("胜利", "等级 %d    击杀 %d    造成伤害 %d" % [player.level, world.enemies_killed, total_damage_dealt])

func _finish_adventure(title: String) -> void:
	run.pending_choices = 0
	run.offer.clear()
	session.finish()
	var message := "%s\n等级 %d    总击杀 %d    造成伤害 %d" % [
		run.floor_title(), player.level, run.total_kills(), total_damage_dealt,
	]
	if session.save_error != OK:
		message += "\n存档清理失败，请检查目录权限"
	_show_panel(title, message)
	actions.get_node("Continue").hide()

func _show_floor_clear() -> void:
	var message := "%s  已完成\n等级 %d    本层击杀 %d" % [run.floor_title(), player.level, world.enemies_killed]
	if not session.checkpoint():
		message += "\n自动保存失败，点击下方按钮重试"
	_show_panel("王庭已攻克", message)
	actions.get_node("Continue").text = "进入下一层"
	actions.get_node("Menu").text = "保存并返回"

func _on_level_up(_level: int) -> void:
	if run.phase != RunState.Phase.PLAYING:
		return
	run.pending_choices += 1
	# Resolve all kills and the final objective before showing this frame's choices.
	if pending_choices == 1:
		_offer_skills.call_deferred()

func _offer_skills() -> void:
	if panel.visible:
		return
	var options: Array[SkillBase] = []
	if not run.offer.is_empty():
		for id in run.offer:
			options.append(SkillRegistry.create_skill(id, player, skills))
	elif pending_choices > 0:
		options = skills.roll_choices()
	if options.is_empty():
		run.pending_choices = 0
		if run.phase == RunState.Phase.FLOOR_CLEARED:
			_show_floor_clear()
		return
	if session:
		run.offer.clear()
		for option in options:
			run.offer.append(option.skill_id)
		session.checkpoint()
	var level: int = player.level - pending_choices + 1
	_show_panel("等级 %d" % level, "选择一个新技能", true)
	for skill in options:
		var button := Button.new()
		button.custom_minimum_size = Vector2(460, 72)
		button.text = "%s    %d MP    %.1f 秒冷却\n%s" % [skill.skill_name, skill.mana_cost, skill.cooldown, skill.description]
		button.icon = UIStyleFactory.skill_icon(skill.skill_id)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_theme_constant_override("icon_max_width", 45)
		button.add_theme_constant_override("h_separation", 18)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal", "hover", "pressed"]:
			var style := panel.theme.get_stylebox(state, "Button").duplicate() as StyleBoxFlat
			if state == "normal":
				style.bg_color = Color("fffdf2")
				style.border_color = Color("dbbd86")
			style.content_margin_left = 16
			button.add_theme_stylebox_override(state, style)
		button.pressed.connect(_learn_skill.bind(skill))
		choices.add_child(button)

func _learn_skill(skill: SkillBase) -> void:
	if not choices.is_visible_in_tree():
		return
	for button in choices.get_children():
		choices.remove_child(button)
		button.queue_free()
	skills.learn_skill(skill)
	run.pending_choices -= 1
	run.offer.clear()
	continue_game()

func continue_game() -> void:
	if victory:
		return
	if session:
		if player.is_dead or run.phase == RunState.Phase.LOST:
			return
		if run.phase == RunState.Phase.FLOOR_CLEARED and actions.is_visible_in_tree():
			if session.enter_next_floor() != OK:
				content.get_node("Message").text = "未能保存或载入下一层，请检查存储空间后重试"
			return
	if player.is_dead:
		player.respawn()
	panel.hide()
	get_tree().paused = false
	_offer_skills()

func request_restart() -> void:
	if session and run.phase in [RunState.Phase.PLAYING, RunState.Phase.FLOOR_CLEARED]:
		UIStyleFactory.confirm(panel, "重新开始会覆盖本局存档。确定回到第一层吗？", restart_game)
	else:
		restart_game()

func restart_game() -> void:
	if session:
		if RunSession.launch(get_tree()) != OK:
			content.get_node("Message").text = "无法重新载入地图"
		return
	get_tree().paused = false
	get_tree().reload_current_scene()

func return_to_main_menu() -> void:
	if session and run.phase in [RunState.Phase.PLAYING, RunState.Phase.FLOOR_CLEARED]:
		if not session.can_save():
			UIStyleFactory.confirm(panel, "现在无法保存。返回主菜单将丢失上次存档后的进度。", _leave)
			return
		if not session.checkpoint():
			content.get_node("Message").text = "保存失败，当前冒险仍保留。请检查存储空间后重试"
			return
	_leave()

func _leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/MainScene.tscn")
