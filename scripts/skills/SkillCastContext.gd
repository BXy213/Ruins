class_name SkillCastContext
extends RefCounted

## One preview or cast. Effects consume the confirmed point and target list.
var point: Vector2
var targets: Array[EnemyCharacter] = []
var valid := true
var target: EnemyCharacter:
	get: return targets.front() if not targets.is_empty() else null

func _init(position: Vector2) -> void:
	point = position
