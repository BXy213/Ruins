class_name EnemyAttackController
extends RefCounted

## One per enemy. Signals run synchronously, including on instant attacks.
## The attack owner decides what a release does. Visuals observe the same clock.
signal sampled
signal released
signal finished

var target: CharacterBase
var aim := Vector2.LEFT
var point := Vector2.ZERO
var elapsed := 0.0
var lock_time := 0.0
var release_time := 0.0
var recovery_time := 0.0
var active := false
var did_release := false

# Area attacks can anchor to the caster or to a point sampled at cast time.
var radius := 0.0
var follows_caster := false

func prepare(data: EnemyData, victim: CharacterBase, origin: Vector2, at: Vector2) -> void:
	target = victim
	point = at
	aim = origin.direction_to(at)
	if aim.is_zero_approx():
		aim = Vector2.LEFT
	elapsed = 0.0
	did_release = false
	lock_time = data.lock_time
	release_time = data.release_time
	recovery_time = data.recovery_time
	radius = 0.0
	follows_caster = false

func center(origin: Vector2) -> Vector2:
	return origin if follows_caster else point

func begin(origin: Vector2) -> void:
	active = true
	target.character_died.connect(cancel.unbind(1))
	advance(0.0, origin)

func advance(delta: float, origin: Vector2) -> void:
	if not active:
		return
	if not is_instance_valid(target) or not target.is_inside_tree() or target.is_dead or target.is_queued_for_deletion():
		cancel()
		return
	var previous := elapsed
	elapsed += delta
	if is_equal_approx(elapsed, lock_time):
		elapsed = lock_time
	if is_equal_approx(elapsed, release_time):
		elapsed = release_time
	if previous < lock_time and not did_release:
		var direction := origin.direction_to(target.global_position)
		if not direction.is_zero_approx():
			aim = direction
	if not did_release and elapsed >= release_time:
		# Damage can kill the target or the caster and synchronously end this action.
		did_release = true
		released.emit()
		if not active:
			return
	if elapsed >= release_time + recovery_time:
		_finish()
	else:
		sampled.emit()

func cancel() -> void:
	if active:
		_finish()

func _finish() -> void:
	active = false
	if is_instance_valid(target) and target.character_died.is_connected(cancel.unbind(1)):
		target.character_died.disconnect(cancel.unbind(1))
	target = null
	finished.emit()
