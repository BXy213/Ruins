class_name ProjectileData
extends Resource

## Shared launch defaults. A projectile owns its position, damage and hit history.
@export var visual_id: StringName
@export_range(1, 5000, 1, "or_greater") var speed := 400.0
@export_range(0.01, 30, 0.01, "or_greater") var lifetime := 3.0
## Zero uses the attacker's current attack range times range_scale.
@export var distance := 0.0
@export var range_scale := 1.0

@export_group("Collision")
## Zero uses the scene's circular collider. X is along the flight direction.
@export var box_size := Vector2.ZERO
@export var pierce_units := false
@export var pierce_walls := false

@export_group("On hit")
## A duration of zero disables the status.
@export var status := BuffSystem.BuffType.SLOW
@export var status_duration := 0.0
@export var status_strength := 1.0
@export var knockback_distance := 0.0
