class_name WorldState
extends RefCounted

## Floor-local ledger. A new floor can reuse every encounter and member ID.
var encounters: Dictionary = {}
var discovered_chunks: Dictionary = {}
var enemies_killed := 0

func encounter(id: StringName) -> Dictionary:
	if not encounters.has(id):
		encounters[id] = {
			"discovered": false, "cleared": false,
			"dead_members": {}, "rewarded_members": {},
			"reinforcements": {}, "remaining_health": {}
		}
	return encounters[id]

func to_data() -> Dictionary:
	return {"encounters": encounters, "chunks": discovered_chunks, "kills": enemies_killed}

static func from_data(data: Dictionary) -> WorldState:
	if not data.get("encounters") is Dictionary or not data.get("chunks") is Dictionary:
		return null
	if not data.get("kills") is int or data.kills < 0:
		return null
	var bounds := Rect2i(Vector2i.ZERO, Vector2i(WorldLayout.MAP_SIZE / WorldLayout.CHUNK_SIZE))
	for coord in data.chunks:
		if not coord is Vector2i or not bounds.has_point(coord):
			return null
	for id in data.encounters:
		var entry = data.encounters[id]
		if not id is StringName or not entry is Dictionary:
			return null
		if not entry.get("cleared") is bool or not entry.get("discovered") is bool:
			return null
		for key in ["dead_members", "rewarded_members", "reinforcements", "remaining_health"]:
			if not entry.get(key) is Dictionary:
				return null
		for member in entry.reinforcements:
			var spawn = entry.reinforcements[member]
			if not member is String or not spawn is Dictionary or not spawn.get("type") is String:
				return null
			if not EnemyFactory.TYPES.has(spawn.type) or not spawn.get("home") is Vector2 or not spawn.home.is_finite():
				return null
		for hp in entry.remaining_health.values():
			if not hp is int or hp <= 0:
				return null
	var floor_state := WorldState.new()
	floor_state.discovered_chunks = data.chunks
	floor_state.encounters = data.encounters
	floor_state.enemies_killed = data.kills
	return floor_state
