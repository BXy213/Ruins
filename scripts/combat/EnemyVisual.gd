class_name EnemyVisual
extends RefCounted

# Samples the actor's clock. No timer here can release an attack or deal damage.
var enemy: EnemyCharacter
var pose: SoldierPose
var warning: AttackWarning
var field: FieldArt
var field_style: StringName
var blade_tint := Color("ff752a")
var hop_time := 0.0
var health_fill: ColorRect

func setup(unit: EnemyCharacter) -> void:
	enemy = unit
	_setup_health_bar()
	unit.health_changed.connect(refresh_health.unbind(2))
	refresh_health()
	if unit.data.pose != EnemyData.Pose.NONE:
		warning = AttackWarning.new()
		unit.add_child(warning)
		pose = SoldierPose.new()
		unit.add_child(pose)
	unit.attack.sampled.connect(_sample)
	unit.attack.finished.connect(_clear)

func face_target() -> void:
	if pose:
		enemy.sprite.flip_h = enemy.current_target.global_position.x > enemy.global_position.x

func update_motion(delta: float) -> void:
	if enemy.data.hop_height > 0:
		hop_time += delta * 10
		var height := enemy.data.hop_height if not enemy.velocity.is_zero_approx() else 0.0
		enemy.sprite.offset.y = -absf(sin(hop_time)) * height

func _sample() -> void:
	var action := enemy.attack
	var progress := 0.0 if action.did_release else action.elapsed / action.release_time
	enemy.foot_ring.set_charge(progress)
	if pose:
		enemy.sprite.flip_h = action.aim.x > 0
		pose.sample()
		warning.sample(enemy)
	if action.did_release:
		_clear_field()
	elif not field_style.is_empty():
		var center := action.center(enemy.global_position)
		if not is_instance_valid(field):
			field = FieldArt.play(enemy, center, field_style, action.radius, action.release_time)
		field.global_position = center
		field.sample_warning(action.elapsed)
		if field_style == &"fuse":
			var intensity := absf(sin(progress * PI * (2 + progress * 3)))
			enemy.sprite.self_modulate = Color.WHITE.lerp(Color("ff4938"), intensity)

func _clear() -> void:
	enemy.foot_ring.set_charge(0.0)
	if pose:
		pose.hide()
		warning.hide()
		enemy.sprite.show()
	_clear_field()

func _clear_field() -> void:
	field_style = &""
	if is_instance_valid(field):
		field.queue_free()
		field = null
		enemy.sprite.self_modulate = Color.WHITE

func pulse() -> void:
	var sprite := enemy.sprite
	var tween := enemy.create_tween()
	tween.parallel().tween_property(sprite, "scale", sprite.scale * 1.1, 0.1)
	tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.1)
	tween.tween_property(sprite, "scale", sprite.scale, 0.2)
	tween.tween_property(sprite, "modulate", sprite.modulate, 0.1)

func damage_flash(continuous: bool) -> void:
	var sprite := enemy.sprite
	if not sprite:
		return
	var flash := enemy.create_tween()
	if continuous:
		flash.tween_property(sprite, "modulate", Color(1.0, 0.8, 0.8), 0.1)
		flash.tween_property(sprite, "modulate", sprite.modulate, 0.2)
	else:
		for i in range(2):
			flash.tween_property(sprite, "modulate", Color.WHITE, 0.05)
			flash.tween_property(sprite, "modulate", sprite.modulate, 0.05)
		enemy.create_shake_effect(2, 1.5, 0.03)

func sword_contact(connected: bool) -> void:
	CombatFeedback.emit_at(enemy.get_tree().current_scene, enemy.global_position, &"slash", true)
	if connected:
		var at := enemy.attack.target.global_position
		if enemy.data.pose == EnemyData.Pose.HEAVY_SWORD:
			FieldArt.play(enemy, at, &"impact", 44, 0.29)
		CombatFX.burst(enemy, at - enemy.attack.aim * 12, &"slash", enemy.attack.aim)

func field_effect(style: StringName, radius: float, duration: float, at: Vector2 = enemy.global_position) -> void:
	FieldArt.play(enemy, at, style, radius, duration)

func mend(ally: EnemyCharacter) -> void:
	SpellLink.play(enemy, ally, &"mend")

func burst(at: Vector2, style: StringName, facing: Vector2) -> void:
	CombatFX.burst(enemy, at, style, facing)

func _setup_health_bar() -> void:
	var bar := enemy.get_node_or_null("HealthBar") as Control
	if bar:
		health_fill = bar.get_node_or_null("HealthFill") as ColorRect
		return
	bar = Control.new()
	bar.name = "HealthBar"
	var height := enemy._sprite_height()
	bar.size = Vector2(clampf(height, 44, 80), 8)
	bar.position = Vector2(-bar.size.x / 2, -height * 0.5 - 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy.add_child(bar)
	var background := ColorRect.new()
	background.name = "HealthBG"
	background.size = bar.size
	background.color = Color("462e36")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(background)
	health_fill = ColorRect.new()
	health_fill.name = "HealthFill"
	health_fill.position = Vector2(2, 2)
	health_fill.size = bar.size - Vector2(4, 4)
	health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(health_fill)

func refresh_health() -> void:
	if health_fill:
		var fraction := enemy.get_health_percentage()
		health_fill.scale.x = fraction
		health_fill.color = Color("ff8572") if fraction > 0.3 else Color("ff393d")
