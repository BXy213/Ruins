class_name DamageResult
extends RefCounted

var info: DamageInfo
var target: CharacterBase
var after_defense := 0
var after_reduction := 0
var actual_damage := 0
var overkill: int:
	get: return after_reduction - actual_damage
var lethal := false

func _init(hit: DamageInfo, victim: CharacterBase) -> void:
	info = hit
	target = victim
