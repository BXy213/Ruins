extends Node2D

var skill: SkillBase
var highlighted_enemy: EnemyCharacter
var highlight_mask: ColorRect
var valid := false

func _ready() -> void:
	hide_indicator()

func show_indicator(value: SkillBase) -> void:
	skill = value
	visible = true
	set_process(true)
	update_preview(get_global_mouse_position())

func hide_indicator() -> void:
	set_process(false)
	visible = false
	skill = null
	_clear_highlight()

func _process(_delta: float) -> void:
	update_preview(get_global_mouse_position())

func update_preview(cursor: Vector2) -> void:
	if not skill or not is_instance_valid(skill.player):
		hide_indicator()
		return
	var cast := skill.resolve_target(cursor)
	global_position = cast.point
	valid = cast.valid and skill.can_cast()
	var enemy := cast.target if valid else null
	if highlighted_enemy != enemy:
		_clear_highlight()
		if enemy:
			_highlight(enemy)
	queue_redraw()

func _highlight(enemy: EnemyCharacter) -> void:
	highlighted_enemy = enemy
	var sprite := enemy.sprite as Sprite2D
	if not sprite or not sprite.texture:
		return
	highlight_mask = ColorRect.new()
	highlight_mask.name = "HighlightMask"
	highlight_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight_mask.size = sprite.get_rect().size * sprite.scale
	highlight_mask.position = -highlight_mask.size * 0.5
	highlight_mask.color = Color(1, 1, 1, 0.4)
	highlight_mask.z_index = 1
	enemy.add_child(highlight_mask)

func _clear_highlight() -> void:
	if is_instance_valid(highlight_mask):
		highlight_mask.hide()
		highlight_mask.queue_free()
	highlighted_enemy = null
	highlight_mask = null

func _draw() -> void:
	if not skill:
		return

	var skill_range := skill.data.max_range
	var has_range_limit := skill_range > 0.0
	var skill_color := skill.data.color
	var skill_radius := skill.data.radius
	var active_player := skill.player
	if not is_instance_valid(active_player):
		return

	# 🎯 绘制射程限制圆圈（以玩家为中心）
	if has_range_limit:
		var player_screen_pos = to_local(active_player.global_position)  # 玩家相对于准心的位置
		var range_color = Color(skill_color.r, skill_color.g, skill_color.b, 0.15)
		var range_border_color = Color(skill_color.r, skill_color.g, skill_color.b, 0.4)

		# 绘制射程圆圈
		draw_circle(player_screen_pos, skill_range, range_color)
		draw_arc(player_screen_pos, skill_range, 0, TAU, 96, Color("19334299"), 4.0, true)
		draw_arc(player_screen_pos, skill_range, 0, TAU, 96, range_border_color, 2.0, true)

	# 🎯 单体瞄准镜
	if skill.data.aim == SkillData.Aim.ENEMY and skill_radius <= 0:
		# 只绘制瞄准镜
		var scope_color = Color(skill_color.r, skill_color.g, skill_color.b, 1.0 if valid else 0.5)
		if is_instance_valid(highlighted_enemy):
			# 有目标时瞄准镜更亮
			scope_color = Color(skill_color.r + 0.3, skill_color.g + 0.3, skill_color.b + 0.3, 1.0)

		# 绘制瞄准镜
		var scope_radius = 12.0
		draw_arc(Vector2.ZERO, scope_radius, 0, TAU, 32, Color("193342cc"), 5, true)
		draw_arc(Vector2.ZERO, scope_radius, 0, TAU, 32, scope_color, 2.0)
		draw_line(Vector2(-scope_radius * 1.5, 0), Vector2(-scope_radius, 0), scope_color, 2.0)
		draw_line(Vector2(scope_radius, 0), Vector2(scope_radius * 1.5, 0), scope_color, 2.0)
		draw_line(Vector2(0, -scope_radius * 1.5), Vector2(0, -scope_radius), scope_color, 2.0)
		draw_line(Vector2(0, scope_radius), Vector2(0, scope_radius * 1.5), scope_color, 2.0)
		draw_circle(Vector2.ZERO, 2.0, scope_color)
		return

	# 🎆 其他技能的常规显示
	# 绘制技能作用范围圆圈（以准心为中心）
	if skill_radius > 0:
		# 显示技能作用范围
		var circle_color = Color(skill_color.r, skill_color.g, skill_color.b, 0.3)
		draw_circle(Vector2.ZERO, skill_radius, circle_color)

		# 绘制范围边框
		var border_color = Color(skill_color.r, skill_color.g, skill_color.b, 0.8)
		draw_arc(Vector2.ZERO, skill_radius, 0, TAU, 64, Color("193342cc"), 5.0, true)
		draw_arc(Vector2.ZERO, skill_radius, 0, TAU, 64, border_color, 3.0)

		# 在中心绘制爆炸图标
		var explosion_color = Color(skill_color.r, skill_color.g, skill_color.b, 0.9)
		draw_circle(Vector2.ZERO, 8.0, explosion_color)
		# 绘制爆炸辐射线
		for i in range(8):
			var angle = i * TAU / 8
			var start_pos = Vector2.from_angle(angle) * 10
			var end_pos = Vector2.from_angle(angle) * 20
			draw_line(start_pos, end_pos, explosion_color, 2.0)

	# 绘制目标指示器（准心）
	var target_color = Color(skill_color.r, skill_color.g, skill_color.b, 1.0 if valid else 0.5)
	var cross_size = 15.0
	draw_line(Vector2(-cross_size, 0), Vector2(cross_size, 0), Color("193342cc"), 6)
	draw_line(Vector2(0, -cross_size), Vector2(0, cross_size), Color("193342cc"), 6)
	draw_line(Vector2(-cross_size, 0), Vector2(cross_size, 0), target_color, 3.0)
	draw_line(Vector2(0, -cross_size), Vector2(0, cross_size), target_color, 3.0)
	draw_circle(Vector2.ZERO, 4.0, target_color)
