class_name ProjectileSpawner
extends RefCounted

const SCENE := preload("res://Scenes/projectiles/Projectile.tscn")

## Configure the shot completely before _ready or any overlap callback runs.
static func launch(caster: CharacterBase, profile: ProjectileData, direction: Vector2,
		damage: int, primary := true, forward_offset := 0.0) -> Projectile:
	var scene := caster.get_tree().current_scene
	var layer := scene.get_node_or_null(GameConstants.NODE_COMBAT_EFFECTS) as Node2D
	if not layer:
		layer = scene as Node2D
	var shot := SCENE.instantiate() as Projectile
	shot.source = caster
	shot.data = profile
	shot.direction = direction.normalized()
	shot.damage = damage
	shot.primary_shot = primary
	shot.max_distance = profile.distance if profile.distance > 0 else caster.attack_range * profile.range_scale
	shot.position = layer.to_local(caster.global_position + shot.direction * forward_offset)
	shot.rotation = shot.direction.angle() - layer.global_rotation
	shot.from_enemy = caster.character_type == CharacterBase.CharacterType.ENEMY
	shot.collision_layer = GameConstants.LAYER_ENEMY if shot.from_enemy else GameConstants.LAYER_PLAYER_PROJECTILE
	shot.collision_mask = GameConstants.LAYER_PLAYER if shot.from_enemy else GameConstants.LAYER_ENEMY
	if not profile.pierce_walls:
		shot.collision_mask |= GameConstants.LAYER_WORLD
	layer.add_child(shot)
	return shot
