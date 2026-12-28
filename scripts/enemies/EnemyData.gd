class_name EnemyData
extends Resource

## Shared, read-only defaults. Encounter multipliers and buffs affect the actor.
enum Pose { NONE, SWORD, BOW, HEAVY_SWORD }

@export var display_name := "敌人"
@export var texture: Texture2D
@export_range(1, 256) var body_size := 16.0
@export var pose := Pose.NONE
@export var hop_height := 0.0

@export_group("Stats")
@export var max_health := 100
@export var speed := 80.0
@export var damage := 15
@export var experience := 10

@export_group("Targeting")
@export_range(0.05, 10, 0.05) var scan_interval := 0.5
@export var detection_range := 400.0
## Zero keeps the current target until death or encounter return.
@export var lose_distance := 400.0

@export_group("Attack")
@export var attack_range := 100.0
## Zero is used for one-shot attacks that can be interrupted and retried.
@export_range(0, 60, 0.01) var cooldown := 2.0
@export_range(0, 10, 0.01) var lock_time := 0.0
@export_range(0, 10, 0.01) var release_time := 0.0
@export_range(0, 10, 0.01) var recovery_time := 0.0
@export_range(1, 180, 0.1) var sector_degrees := 100.8
@export var projectile_style: StringName
@export var projectile_speed := 300.0
