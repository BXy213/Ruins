class_name SkillData
extends Resource

## The registry shares these defaults. A learned SkillBase owns its cooldown.
enum Aim { SELF, DIRECTION, POINT, AREA, ENEMY, NEARBY }

@export var skill_id: String
@export var display_name: String
@export_multiline var description: String
@export var icon_index: int
@export var behavior: Script
@export_range(0, 120, 0.1, "or_greater") var cooldown := 0.0
@export_range(0, 1000, 1, "or_greater") var mana_cost := 0

@export_group("Targeting")
@export var aim := Aim.POINT
@export var color := Color.WHITE
## Range limits a point or the first enemy. Projectile travel has its own limit.
@export var max_range := 0.0
@export var radius := 0.0
## Cursor tolerance for single targets without a visible area.
@export var selection_radius := 0.0
@export_range(1, 100) var max_targets := 1

@export_group("Effect")
@export var projectile: ProjectileData
@export var damage_multiplier := 1.0
@export var delay := 0.0
@export var duration := 0.0
@export_range(0.01, 60, 0.01, "or_greater") var tick_interval := 0.5
@export var buff_strength := 1.0
@export var attack_boost := 0.0
@export var lifesteal := 0.0
@export var bounce_range := 0.0
@export var bounce_multiplier := 1.0

func is_auto_cast() -> bool:
	return aim == Aim.SELF or aim == Aim.NEARBY
