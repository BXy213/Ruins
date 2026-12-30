class_name RunSession
extends RefCounted

## Exists only for an adventure launched from MainMenu. Each scene owns its own
## session. Pass data to the next scene before its children start registering.
var state: RunState
var player: PlayerCharacter
var world: Node
var dirty := true
var save_error := OK

static func launch(tree: SceneTree, saved: RunState = null) -> Error:
	var session := RunSession.new()
	session.state = saved if saved else RunState.new()
	var scene := load("res://Scenes/GameScene.tscn").instantiate() as Node
	var world := scene.get_node("WorldManager")
	var map_scene: String = RunState.FLOORS[session.state.floor_index].scene
	var old_map := world.get_node("WorldMap")
	if old_map.scene_file_path != map_scene:
		var map := load(map_scene) as PackedScene
		if not map:
			scene.free()
			return ERR_CANT_OPEN
		old_map.free()
		world.add_child(map.instantiate())
	world.world_state = session.state.floor_state
	world.floor_title = session.state.floor_title()
	scene.get_node("GameManager").session = session
	if saved:
		world.entry_position = saved.player_data.position
		PlayerSnapshot.prepare(scene.get_node("Player"), saved.player_data)
	var error := tree.change_scene_to_node(scene)
	if error == OK:
		tree.paused = false
	else:
		scene.free()
	return error

func attach(actor: PlayerCharacter, map_manager: Node) -> void:
	player = actor
	world = map_manager
	if not state.player_data.is_empty():
		PlayerSnapshot.restore_loadout(player, state.player_data)
	player.get_node("SkillManager").skills_changed.connect(mark_dirty)
	for point: EncounterPoint in world.encounters:
		point.activated.connect(mark_dirty.unbind(1))
		point.completed.connect(mark_dirty.unbind(1))
		point.enemy_killed.connect(mark_dirty.unbind(1))

func mark_dirty() -> void:
	dirty = true

func can_save() -> bool:
	if not world.initialized or player.is_dead:
		return false
	if state.phase == RunState.Phase.FLOOR_CLEARED:
		return true
	if state.phase != RunState.Phase.PLAYING or not world.is_settled():
		return false
	if not player.buff_system.active_buffs.is_empty():
		return false
	for effect in world.get_node("../CombatEffects").get_children():
		if effect is Projectile and effect.from_enemy:
			return false
	return true

func checkpoint() -> bool:
	if not can_save() or (state.pending_choices > 0 and state.offer.is_empty()):
		return false
	state.player_data = PlayerSnapshot.capture(player)
	save_error = RunSave.write(state)
	# Don't hammer a full disk. Pause and the next milestone both allow retries.
	dirty = false
	if save_error != OK:
		push_warning("Adventure checkpoint failed: " + error_string(save_error))
	return save_error == OK

func enter_next_floor() -> Error:
	if state.phase != RunState.Phase.FLOOR_CLEARED or state.pending_choices > 0:
		return ERR_UNAVAILABLE
	if not checkpoint():
		return save_error if save_error != OK else ERR_BUSY
	var next := RunState.from_data(state.to_data().duplicate(true))
	if not next or not next.advance():
		return ERR_INVALID_DATA
	return launch(world.get_tree(), next)

func finish() -> void:
	dirty = false
	save_error = RunSave.clear()
	if save_error != OK:
		push_warning("Cannot clear adventure checkpoint: " + error_string(save_error))
