class_name PlayerMovement
extends RefCounted

const State := CharacterBase.CharacterState

## Movement stays responsive throughout a basic attack without ending the release pose.
func step(player: PlayerCharacter, direction: Vector2, delta: float) -> void:
	if player.is_dead or player.is_stunned:
		player.velocity = Vector2.ZERO
		return
	player.velocity = direction * player.current_speed
	if player.current_state in [State.IDLE, State.MOVING]:
		player.change_state(State.IDLE if player.velocity.is_zero_approx() else State.MOVING)
	player.visual.update_walk_animation(delta, direction)
	player.move_and_slide()
