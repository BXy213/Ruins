class_name DamageInfo
extends RefCounted

## One incoming hit. Periodic hits retain credit but cannot trigger contact counters.
var amount: int
var source: Node
var periodic: bool

func _init(value: int, attacker: Node = null, is_periodic := false) -> void:
	amount = value
	source = attacker if is_instance_valid(attacker) else null
	periodic = is_periodic
