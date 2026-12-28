class_name SplitterEnemy
extends EnemyCharacter

const NORMAL = preload("res://resources/enemies/splitter.tres")
const MINI = preload("res://resources/enemies/mini_splitter.tres")
@export var split_count := 3
@export var is_mini_split := false:
	set(value):
		is_mini_split = value
		data = MINI if value else NORMAL

func _init() -> void:
	super._init(NORMAL)

func on_death() -> void:
	visual.field_effect(&"split", 32 if is_mini_split else 70, 0.4)
	if is_mini_split or not is_instance_valid(encounter_owner):
		return
	# Reserve children before the parent is removed from its encounter.
	var types: Array[String] = []
	for index in range(split_count):
		types.append("mini_splitter")
	encounter_owner.request_reinforcements(self, types, "split")

func get_ai_description() -> String:
	return "小分裂体AI - 快速追击" if is_mini_split else "分裂体AI - 死亡时分裂成小型体"
