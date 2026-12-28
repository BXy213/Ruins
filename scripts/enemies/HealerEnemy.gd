class_name HealerEnemy
extends EnemyCharacter

var heal_amount := 30
var flee_range := 200.0
var reposition := false

func _init() -> void:
	super._init(preload("res://resources/enemies/healer.tres"))

func on_scan() -> void:
	# Heal in the same camp even if no player is close enough to flee from.
	_try_heal_allies()
	reposition = true

func accepts_target(target: CharacterBase) -> bool:
	var ally := target as EnemyCharacter
	return ally != null and ally != self and not ally.encounter_returning \
			and ally.encounter_owner == encounter_owner and ally.health < ally.max_health

func _try_heal_allies() -> void:
	if not can_attack():
		return
	var ally := EnemyTargeting.wounded_ally(self)
	if ally:
		perform_attack(ally.global_position, ally)

func decide(distance: float, _delta: float) -> void:
	if not reposition:
		return
	reposition = false
	var desired := (flee_range + data.detection_range) * 0.5
	var away := current_target.global_position.direction_to(global_position)
	if distance < desired:
		move_towards(global_position + away * 50, 1.0 if distance < flee_range else 0.5)
	elif distance > desired + 50:
		move_towards(current_target.global_position, 0.5)

func release_attack() -> void:
	var ally := attack.target as EnemyCharacter
	if accepts_target(ally):
		ally.heal(heal_amount)
		visual.mend(ally)

func get_ai_description() -> String:
	return "治疗者AI - 辅助治疗，远离玩家"
