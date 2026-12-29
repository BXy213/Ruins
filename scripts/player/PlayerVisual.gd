class_name PlayerVisual
extends RefCounted

const FRAME_COUNT := 4
const FRAME_TIME := 1.0 / 8.0
enum Facing { DOWN, LEFT, UP, RIGHT }

var player: CharacterBase
var sprite: Sprite2D
var facing := Facing.DOWN
var _frame := 0
var _elapsed := 0.0
var _rest_scale: Vector2
var _recoil: Tween
var _level_up: Tween

func setup(unit: CharacterBase) -> void:
	player = unit
	sprite = player.sprite
	_rest_scale = sprite.scale
	sprite.hframes = FRAME_COUNT
	sprite.vframes = Facing.size()
	update_walk_animation(0, Vector2.ZERO)
	player.buff_system.buff_applied.connect(_show_buff_art)

func draw_ring() -> void:
	player.draw_set_transform(Vector2(0, 21), 0, Vector2(1, .38))
	player.draw_circle(Vector2.ZERO, 25, Color("25405280"))
	player.draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("284a5d"), 4, true)
	player.draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("83f4eb"), 2, true)

func update_walk_animation(delta: float, direction: Vector2) -> void:
	if direction.is_zero_approx():
		_elapsed = 0
		_frame = 0
	else:
		update_facing_direction(direction)
		_elapsed += delta
		while _elapsed >= FRAME_TIME:
			_elapsed -= FRAME_TIME
			_frame = (_frame + 1) % FRAME_COUNT
	sprite.frame_coords = Vector2i(_frame, facing)
	sprite.flip_h = _frame == 3 and facing in [Facing.UP, Facing.DOWN]

func update_facing_direction(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		facing = Facing.LEFT if direction.x < 0 else Facing.RIGHT
	else:
		facing = Facing.UP if direction.y < 0 else Facing.DOWN

func attack_pose(direction: Vector2, progress: float) -> void:
	sprite.rotation = -direction.x * progress * 0.13
	if progress > 0:
		update_facing_direction(direction)
		update_walk_animation(0.0, Vector2.ZERO)

func show_release(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	if player.velocity.is_zero_approx():
		update_facing_direction(direction)
		update_walk_animation(0, Vector2.ZERO)
	if _recoil:
		_recoil.kill()
	_recoil = player.create_tween()
	_recoil.tween_property(sprite, "offset", -direction * 15.0, 0.045)
	_recoil.tween_property(sprite, "offset", Vector2.ZERO, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _show_buff_art(buff: BuffInstance) -> void:
	if buff.buff_type == BuffData.Type.DAMAGE_BOOST:
		CombatFX.show_embers(player)
	else:
		BuffArt.attach(player, buff)

func show_level_up() -> void:
	if _level_up:
		_level_up.kill()
	_level_up = player.create_tween()
	_level_up.tween_property(sprite, "self_modulate", Color.GOLD, 0.3)
	_level_up.parallel().tween_property(sprite, "scale", _rest_scale * 1.2, 0.3)
	_level_up.tween_property(sprite, "self_modulate", Color.WHITE, 0.3)
	_level_up.parallel().tween_property(sprite, "scale", _rest_scale, 0.3)

func show_death() -> void:
	# Death pauses the scene. No delayed tween should affect the respawned traveler.
	if _recoil:
		_recoil.kill()
	if _level_up:
		_level_up.kill()
	sprite.scale = _rest_scale
	sprite.rotation = 0.0
	sprite.offset = Vector2.ZERO
	sprite.self_modulate = Color.WHITE
	update_walk_animation(0, Vector2.ZERO)
	player.modulate = Color("c5c6d0")
