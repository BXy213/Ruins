class_name FlameStormSkill
extends SkillBase

var storm_timer: Timer

func execute_skill_effect(cast: SkillCastContext) -> void:
	var field := FieldArt.play(player, cast.point, &"flame_storm", data.radius, data.duration)
	field.interval = data.tick_interval
	var timer := Timer.new()
	storm_timer = timer
	timer.wait_time = data.tick_interval
	timer.timeout.connect(_tick.bind(cast.point, timer, field))
	player.add_child(timer)
	timer.start()
	await player.get_tree().create_timer(data.duration, false).timeout
	_cleanup(timer, field)

func _tick(point: Vector2, timer: Timer, field: FieldArt) -> void:
	if not is_instance_valid(player) or player.is_dead:
		_cleanup(timer, field)
		return
	var damage := attack_damage()
	for enemy in SkillTargeting.in_area(player, point, data.radius):
		enemy.take_damage(damage, player)

func _cleanup(timer: Timer, field: FieldArt) -> void:
	if is_instance_valid(field):
		field.queue_free()
	if is_instance_valid(timer):
		timer.stop()
		timer.queue_free()
		if storm_timer == timer:
			storm_timer = null
