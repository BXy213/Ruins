class_name BuffRegistry
extends RefCounted

const CATALOG: Array[BuffData] = [
	preload("res://resources/buffs/slow.tres"),
	preload("res://resources/buffs/stun.tres"),
	preload("res://resources/buffs/poison.tres"),
	preload("res://resources/buffs/silence.tres"),
	preload("res://resources/buffs/strengthen.tres"),
	preload("res://resources/buffs/shield.tres"),
	preload("res://resources/buffs/regeneration.tres"),
	preload("res://resources/buffs/mana_regen.tres"),
	preload("res://resources/buffs/speed_boost.tres"),
	preload("res://resources/buffs/damage_boost.tres"),
	preload("res://resources/buffs/damage_reduction.tres"),
	preload("res://resources/buffs/frost_armor.tres"),
]

static var _profiles: Dictionary[BuffData.Type, BuffData] = _index()

static func _index() -> Dictionary[BuffData.Type, BuffData]:
	var profiles: Dictionary[BuffData.Type, BuffData] = {}
	for data in CATALOG:
		assert(not data.display_name.is_empty() and not profiles.has(data.buff_type))
		profiles[data.buff_type] = data
	return profiles

static func get_data(type: BuffData.Type) -> BuffData:
	return _profiles.get(type)
