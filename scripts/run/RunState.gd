class_name RunState
extends RefCounted

enum Phase { PLAYING, FLOOR_CLEARED, WON, LOST }
enum DeathOutcome { REVIVE, DOWNED, DEFEAT }

# Only this catalog chooses scenes. Save files carry an ID, never a resource path.
const FLOORS := [
	{"id": "meadow", "name": "晴风草甸", "scene": "res://Scenes/world/WorldMap.tscn"},
	{"id": "depths", "name": "遗迹腹地", "scene": "res://Scenes/world/MeadowDepths.tscn"},
]

var phase := Phase.PLAYING
var floor_index := 0
var floor_state := WorldState.new()
var player_data := {}
var damage := 0
var previous_kills := 0
var pending_choices := 0
var offer: Array[String] = []

func floor_title() -> String:
	return "第 %d 层 · %s" % [floor_index + 1, FLOORS[floor_index].name]

func total_kills() -> int:
	return previous_kills + floor_state.enemies_killed

func complete_floor() -> void:
	if phase == Phase.PLAYING:
		phase = Phase.FLOOR_CLEARED if floor_index + 1 < FLOORS.size() else Phase.WON

func advance() -> bool:
	if phase != Phase.FLOOR_CLEARED or pending_choices > 0 or player_data.is_empty():
		return false
	previous_kills = total_kills()
	floor_index += 1
	floor_state = WorldState.new()
	player_data.position = WorldLayout.SPAWN
	phase = Phase.PLAYING
	return true

# The caller owns item consumption and party membership.
func resolve_death(can_revive: bool, has_living_ally: bool) -> DeathOutcome:
	if can_revive:
		return DeathOutcome.REVIVE
	if has_living_ally:
		return DeathOutcome.DOWNED
	phase = Phase.LOST
	return DeathOutcome.DEFEAT

func to_data() -> Dictionary:
	return {
		"floor_id": FLOORS[floor_index].id, "phase": phase, "floor": floor_state.to_data(),
		"player": player_data, "damage": damage, "previous_kills": previous_kills,
		"pending": pending_choices, "offer": offer,
	}

static func from_data(data: Dictionary) -> RunState:
	if not data.get("floor_id") is String or not data.get("phase") is int or data.phase not in [Phase.PLAYING, Phase.FLOOR_CLEARED]:
		return null
	var index := FLOORS.find_custom(func(item): return item.id == data.get("floor_id"))
	if index < 0 or (data.phase == Phase.FLOOR_CLEARED and index + 1 >= FLOORS.size()):
		return null
	if not data.get("floor") is Dictionary or not data.get("player") is Dictionary or not PlayerSnapshot.valid(data.player):
		return null
	var restored := WorldState.from_data(data.floor)
	if not restored:
		return null
	for key in ["pending", "damage", "previous_kills"]:
		if not data.get(key) is int or data[key] < 0:
			return null
	if not data.get("offer") is Array or data.offer.size() > 3 or (data.pending > 0) != (data.offer.size() > 0):
		return null
	for id in data.offer:
		if not id is String or not SkillRegistry.has_skill(id) or data.player.learned.has(id) or data.offer.count(id) != 1:
			return null
	var state := RunState.new()
	state.floor_index = index
	state.floor_state = restored
	state.phase = data.phase
	state.player_data = data.player
	state.damage = data.damage
	state.previous_kills = data.previous_kills
	state.pending_choices = data.pending
	state.offer.assign(data.offer)
	return state
