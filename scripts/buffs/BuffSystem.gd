class_name BuffSystem
extends Node

const BuffType := BuffData.Type
const BuffCategory := BuffData.Category
const TICK_SECONDS := 0.5

signal buff_applied(buff: BuffInstance)
signal buff_removed(buff: BuffInstance)
signal buff_updated(buff: BuffInstance)

var active_buffs: Dictionary[String, BuffInstance] = {}
var _next_id := 0
var _character: CharacterBase

func _init(character: CharacterBase) -> void:
	_character = character

func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = TICK_SECONDS
	timer.timeout.connect(_update_all_buffs)
	timer.autostart = true
	add_child(timer)

func apply_buff(type: BuffData.Type, duration: float, strength := 1.0, source: Node = null) -> String:
	var profile := BuffRegistry.get_data(type)
	if not profile or duration <= 0 or _character.is_dead:
		return ""
	var source_id := source.get_instance_id() if is_instance_valid(source) else 0
	for existing: BuffInstance in active_buffs.values():
		if existing.buff_type != type or (profile.separate_sources and existing.source_id != source_id):
			continue
		existing.refresh(duration, strength, source_id)
		buff_updated.emit(existing)
		return existing.buff_id

	var id := "buff_%d" % _next_id
	_next_id += 1
	var buff := BuffInstance.new(id, profile, duration, strength, source_id)
	active_buffs[id] = buff
	buff_applied.emit(buff)
	return id

func remove_buff(id: String) -> void:
	var buff: BuffInstance = active_buffs.get(id)
	if buff:
		active_buffs.erase(id)
		buff_removed.emit(buff)

func clear_all_buffs() -> void:
	for id in active_buffs.keys():
		remove_buff(id)

func clear_buffs_by_type(type: BuffData.Type) -> void:
	for buff: BuffInstance in active_buffs.values():
		if buff.buff_type == type:
			remove_buff(buff.buff_id)

func clear_buffs_by_category(category: BuffData.Category) -> void:
	for buff in get_buffs_by_category(category):
		remove_buff(buff.buff_id)

func has_buff(type: BuffData.Type) -> bool:
	return find_existing_buff(type) != null

func find_existing_buff(type: BuffData.Type) -> BuffInstance:
	for buff: BuffInstance in active_buffs.values():
		if buff.buff_type == type:
			return buff
	return null

func get_buff_strength(type: BuffData.Type) -> float:
	var total := 0.0
	for buff: BuffInstance in active_buffs.values():
		if buff.buff_type == type:
			total += buff.strength
	return total

func get_all_buffs() -> Array[BuffInstance]:
	return active_buffs.values()

func get_buffs_by_category(category: BuffData.Category) -> Array[BuffInstance]:
	var buffs: Array[BuffInstance] = []
	for buff: BuffInstance in active_buffs.values():
		if buff.data.category == category:
			buffs.append(buff)
	return buffs

func get_buff_category(type: BuffData.Type) -> BuffData.Category:
	return BuffRegistry.get_data(type).category

func _update_all_buffs() -> void:
	if active_buffs.is_empty():
		return
	# Snapshot the interval. A lethal tick can clear every other status synchronously.
	var expired: Array[BuffInstance] = []
	for buff: BuffInstance in active_buffs.values():
		if not active_buffs.has(buff.buff_id):
			continue
		buff.remaining_time -= TICK_SECONDS
		var amount := int(buff.strength * buff.data.tick_amount)
		match buff.buff_type:
			BuffType.POISON:
				_character.take_damage(amount, buff.source, true)
			BuffType.REGENERATION:
				_character.heal(amount)
			BuffType.MANA_REGEN:
				_character.restore_mana(amount)
		if buff.remaining_time <= 0:
			expired.append(buff)
	# All effects due this interval still benefit from expiring modifiers.
	for buff in expired:
		if buff.remaining_time <= 0:
			remove_buff(buff.buff_id)
