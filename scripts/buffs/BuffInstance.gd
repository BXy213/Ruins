class_name BuffInstance
extends RefCounted

var data: BuffData
var buff_id: String
var buff_type: BuffData.Type:
	get: return data.buff_type
var duration: float
var remaining_time: float
var strength: float
var source_id: int
var source: Node:
	get: return instance_from_id(source_id) as Node if is_instance_id_valid(source_id) else null

func _init(id: String, profile: BuffData, seconds: float, value: float, caster_id: int) -> void:
	buff_id = id
	data = profile
	duration = seconds
	remaining_time = seconds
	strength = value
	source_id = caster_id

func refresh(seconds: float, value: float, caster_id: int) -> void:
	match data.stacking:
		BuffData.Stacking.ADD:
			strength += value
			remaining_time = maxf(remaining_time, seconds)
		BuffData.Stacking.EXTEND:
			remaining_time += seconds
		BuffData.Stacking.STRONGEST:
			remaining_time = seconds
			if value >= strength:
				strength = value
				source_id = caster_id
		BuffData.Stacking.REPLACE:
			strength = value
			remaining_time = seconds
			source_id = caster_id
	duration = remaining_time

func get_progress() -> float:
	return clampf(1.0 - remaining_time / duration, 0.0, 1.0) if duration > 0 else 1.0

func get_display_name() -> String:
	return data.display_name
