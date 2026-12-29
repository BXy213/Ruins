class_name SkillRegistry
extends RefCounted

## Full-library starts equip the first four entries in this order.
const CATALOG: Array[SkillData] = [
	preload("res://resources/skills/fireball.tres"),
	preload("res://resources/skills/ice_spike.tres"),
	preload("res://resources/skills/heal.tres"),
	preload("res://resources/skills/meteor.tres"),
	preload("res://resources/skills/snipe.tres"),
	preload("res://resources/skills/mana_restore.tres"),
	preload("res://resources/skills/poison_shot.tres"),
	preload("res://resources/skills/swift_strike.tres"),
	preload("res://resources/skills/tornado.tres"),
	preload("res://resources/skills/sonic_wave.tres"),
	preload("res://resources/skills/blink.tres"),
	preload("res://resources/skills/drain_life.tres"),
	preload("res://resources/skills/chain_lightning.tres"),
	preload("res://resources/skills/flame_storm.tres"),
	preload("res://resources/skills/frost_armor.tres"),
	preload("res://resources/skills/split_shot.tres"),
	preload("res://resources/skills/shockwave.tres"),
	preload("res://resources/skills/void_prison.tres"),
]

static var _profiles: Dictionary[String, SkillData] = _index()

static func _index() -> Dictionary[String, SkillData]:
	var profiles: Dictionary[String, SkillData] = {}
	for data in CATALOG:
		assert(not data.skill_id.is_empty() and not profiles.has(data.skill_id))
		profiles[data.skill_id] = data
	return profiles

static func has_skill(id: String) -> bool:
	return _profiles.has(id)

static func get_data(id: String) -> SkillData:
	return _profiles.get(id)

static func create_skill(id: String, player: CharacterBase, manager: Node) -> SkillBase:
	var data := get_data(id)
	if not data:
		return null
	return data.behavior.new(player, manager, data) as SkillBase

static func get_skill_ids() -> Array[String]:
	return _profiles.keys()
