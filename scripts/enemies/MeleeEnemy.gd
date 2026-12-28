class_name MeleeEnemy
extends EnemyCharacter

func _init() -> void:
	super._init(preload("res://resources/enemies/melee_soldier.tres"))

func decide(distance: float, _delta: float) -> void:
	MeleeStrike.pursue(self, distance)

func release_attack() -> void:
	var hit := MeleeStrike.connects(self)
	visual.sword_contact(hit)
	if hit:
		attack.target.take_damage(current_attack_damage, self)

func get_ai_description() -> String:
	return "近战小兵AI - 追击、锁定方向、近身横斩"
