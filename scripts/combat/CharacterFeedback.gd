class_name CharacterFeedback
extends RefCounted

var _unit: CharacterBase
var _shake: Tween
var _flash: Tween
var _rest_position: Vector2
var _rest_color: Color

func _init(unit: CharacterBase) -> void:
	_unit = unit

func _ui() -> Node:
	var scene := _unit.get_tree().current_scene
	return scene.get_node_or_null("UI") if scene else null

func damage_label(amount: int) -> void:
	var ui := _ui()
	if ui:
		FloatingLabel.create_damage_label(amount, ui, _unit.global_position + Vector2.UP * 30)

func heal(amount: int) -> void:
	flash(Color(0.5, 1.0, 0.5), 0.15, 0.15)
	var ui := _ui()
	if ui:
		FloatingLabel.create_heal_label(amount, ui, _unit.global_position + Vector2.UP * 30)

func buff_label(buff: BuffInstance) -> void:
	var ui := _ui()
	if ui:
		var debuff := buff.data.category == BuffData.Category.DEBUFF
		FloatingLabel.create_buff_label(buff.get_display_name(), debuff, ui, _unit.global_position + Vector2.UP * 40)

func flash(color: Color, rise: float, fall: float) -> void:
	var sprite := _unit.sprite
	if not sprite:
		return
	if _flash and _flash.is_running():
		_flash.kill()
	else:
		_rest_color = sprite.modulate
	_flash = _unit.create_tween()
	_flash.tween_property(sprite, "modulate", color, rise)
	_flash.tween_property(sprite, "modulate", _rest_color, fall)

# Shake the sprite independently from the collider, camera and locked attacks.
func shake(steps := 3, amplitude := 2.0, interval := 0.05) -> void:
	var sprite := _unit.sprite
	if not sprite:
		return
	if _shake and _shake.is_running():
		_shake.kill()
	else:
		_rest_position = sprite.position
	_shake = _unit.create_tween()
	for i in range(steps):
		var jitter := Vector2(randf_range(-amplitude, amplitude), randf_range(-amplitude, amplitude))
		_shake.tween_property(sprite, "position", _rest_position + jitter, interval)
	_shake.tween_property(sprite, "position", _rest_position, interval)

func reset() -> void:
	if _shake and _shake.is_running():
		_shake.kill()
		_unit.sprite.position = _rest_position
	if _flash and _flash.is_running():
		_flash.kill()
		_unit.sprite.modulate = _rest_color

func fade_out() -> void:
	var sprite := _unit.sprite
	if sprite:
		var tween := _unit.create_tween().set_parallel()
		tween.tween_property(sprite, "modulate:a", 0.3, 0.5)
		tween.tween_property(sprite, "scale", sprite.scale * 0.8, 0.5)
