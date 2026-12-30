extends SceneTree

var failures := 0
var checks := 0
var game: Node
var world: Node
var player: PlayerCharacter
var skills: Node

func _initialize() -> void:
	RunSave.path = "user://adventure_test_%d.save" % OS.get_process_id()
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func frames(count := 6) -> void:
	for i in range(count):
		await process_frame

func bind_game() -> void:
	await frames()
	game = current_scene.get_node("GameManager")
	world = current_scene.get_node("WorldManager")
	player = current_scene.get_node("Player")
	skills = player.get_node("SkillManager")
	check(game.session != null and world.initialized, "adventure scene initialized")

func menu_resume() -> void:
	await frames()
	var resume: Button = current_scene.get_node("VBoxContainer/ResumeButton")
	check(resume.visible and not resume.disabled, "main menu offers resume")
	resume.pressed.emit()
	await bind_game()

func defeat_camp(id: String) -> void:
	var point: EncounterPoint = world.get_node("WorldMap/Encounters/" + id)
	point.activate()
	for enemy in point.enemies.values().duplicate():
		enemy.take_damage(100000, player)
	await frames()
	check(point.record.cleared, "cleared " + id)

func retreat(point: EncounterPoint) -> void:
	point.begin_return()
	for enemy in point.enemies.values():
		enemy.global_position = enemy.home_position
	point.update_encounter(player, 3.0)
	check(point.state == EncounterPoint.State.DORMANT, "camp settled after retreat")

func choose_all() -> void:
	for i in range(20):
		if not game.choices.is_visible_in_tree():
			break
		game.choices.get_child(0).pressed.emit()
	await frames()

func _run() -> void:
	RunSave.clear()
	change_scene_to_file("res://Scenes/MainScene.tscn")
	await frames()
	check(not current_scene.get_node("VBoxContainer/ResumeButton").visible, "no stale continue")
	current_scene.get_node("VBoxContainer/StartButton").pressed.emit()
	await bind_game()
	check(RunSave.read() != null, "first floor is checkpointed")
	if not RunSave.read():
		quit(1)
		return
	check(world.floor_title.contains("晴风草甸"), "first map name")
	var checkpoint := RunSave.read()
	var previous := FileAccess.get_file_as_bytes(RunSave.path)
	var temporary := RunSave.path + ".tmp"
	check(DirAccess.make_dir_absolute(temporary) == OK, "simulate an unavailable temporary file")
	check(RunSave.write(checkpoint) != OK and previous == FileAccess.get_file_as_bytes(RunSave.path), "write failure preserves the prior checkpoint")
	DirAccess.remove_absolute(temporary)
	checkpoint.player_data.slots[0] = "unknown_skill"
	check(RunSave.write(checkpoint) == ERR_INVALID_DATA and RunSave.read() != null, "invalid skill IDs cannot replace a valid checkpoint")
	game.pause_game()
	game.actions.get_node("Restart").pressed.emit()
	var restart: ConfirmationDialog = game.panel.get_child(-1) as ConfirmationDialog
	check(restart != null and paused, "restart asks before discarding an adventure")
	if restart:
		restart.hide()
	await frames()
	check(paused and game.panel.visible and RunSave.exists(), "cancelling restart returns to pause")
	game.continue_game()
	# Force a known loadout even when testing a changed Inspector default.
	for id in ["blink", "heal"]:
		if not skills.owned_skills.has(id):
			skills.learn_skill(SkillRegistry.create_skill(id, player, skills))
	for i in range(4):
		skills.swap_skill(i, null)
	skills.swap_skill(0, skills.owned_skills.blink)
	skills.swap_skill(2, skills.owned_skills.heal)
	var west: EncounterPoint = world.get_node("WorldMap/Encounters/west_ruins")
	west.activate()
	check(not game.session.checkpoint(), "active combat cannot replace the checkpoint")
	west.enemies["splitters/0"].take_damage(100000, player)
	check(not game.session.can_save(), "pending split cannot be saved")
	await frames()
	retreat(west)
	var elite: EncounterPoint = world.get_node("WorldMap/Encounters/elite_pass")
	elite.activate()
	elite.enemies["elite/0"].take_damage(100000, player)
	retreat(elite)
	await frames()
	await choose_all()
	await defeat_camp("south_camp")
	await choose_all()
	# A real save must also preserve deliberately empty slots.
	skills.swap_skill(1, null)
	skills.swap_skill(3, null)
	player.global_position = Vector2(820, 2580)
	world.world_state.discovered_chunks[Vector2i(2, 0)] = true
	player.health = 67
	player.mana = 43
	player.start_attack_cooldown()
	skills.owned_skills.blink.cooldown_timer = create_timer(5.0, false)
	var damage: int = game.total_damage_dealt
	var xp: int = player.experience
	var level := player.level
	var learned: Array = skills.owned_skills.keys()
	game.pause_game()
	check(game.actions.get_node("Menu").text == "保存并返回", "safe pause saves")
	game.actions.get_node("Menu").pressed.emit()
	await menu_resume()
	check(player.level == level and player.experience == xp and player.health == 67 and player.mana == 43, "character growth and current vitals")
	check(player.global_position == Vector2(820, 2580) and world.world_state.discovered_chunks.has(Vector2i(2, 0)), "position and minimap")
	check(game.total_damage_dealt == damage and world.enemies_killed == 5, "run totals")
	check(skills.owned_skills.keys() == learned and skills.active_skills == [skills.owned_skills.blink, null, skills.owned_skills.heal, null], "library, slot order and holes")
	check(skills.owned_skills.blink.get_cooldown_remaining() > 4 and not player.attack_ready, "skill and basic cooldowns survive")
	var camp: EncounterPoint = world.get_node("WorldMap/Encounters/south_camp")
	camp.activate()
	check(camp.state == EncounterPoint.State.CLEARED and camp.enemies.is_empty(), "cleared camp stays empty")
	west = world.get_node("WorldMap/Encounters/west_ruins")
	west.activate()
	check(not west.enemies.has("splitters/0") and west.enemies.size() == 6, "dead splitter stays dead and its three children return")
	check(west.enemies["splitters/0/split/0"].experience_reward == 0, "restored children remain worth zero XP")
	retreat(west)
	elite = world.get_node("WorldMap/Encounters/elite_pass")
	elite.activate()
	elite.enemies["elite/0"].take_damage(100000, player)
	check(player.level == level and player.experience == xp, "reset elite cannot pay twice after reload")
	retreat(elite)
	await defeat_camp("boss_court")
	await choose_all()
	check(paused and not game.victory and game.session.state.phase == RunState.Phase.FLOOR_CLEARED, "first boss is a floor clear")
	check(game.actions.get_node("Continue").text == "进入下一层", "floor panel offers next map")
	level = player.level
	xp = player.experience
	damage = game.total_damage_dealt
	var kills: int = world.enemies_killed
	game.return_to_main_menu()
	await menu_resume()
	check(paused and game.session.state.phase == RunState.Phase.FLOOR_CLEARED, "resume at cleared floor")
	game.actions.get_node("Continue").pressed.emit()
	await bind_game()
	check(not paused and game.session.state.floor_index == 1 and RunSave.read().floor_index == 1, "new floor and checkpoint")
	check(world.get_node("WorldMap/Encounters/boss_court").position == Vector2(1900, 420), "second map uses its own placement")
	check(player.global_position == WorldLayout.SPAWN and player.level == level and player.experience == xp, "fresh spawn with inherited growth")
	check(game.total_damage_dealt == damage and game.session.state.total_kills() == kills and world.enemies_killed == 0, "run totals cross floors")
	check(not world.world_state.discovered_chunks.has(Vector2i(2, 0)) and not world.encounters[0].record.cleared, "map state stays on the old floor")
	await defeat_camp("south_camp")
	await choose_all()
	check(player.level == level + 1, "same camp ID pays on a new floor")
	game.pause_game()
	game.return_to_main_menu()
	await menu_resume()
	check(game.session.state.floor_index == 1 and world.encounters[0].record.cleared, "second floor survives a menu round trip")
	await defeat_camp("boss_court")
	check(game.victory and paused and not RunSave.exists(), "final victory ends the run and clears save")
	game.restart_game()
	await bind_game()
	check(game.session.state.floor_index == 0 and player.level == 1 and world.enemies_killed == 0, "restart returns to floor one")
	await test_choices_and_death()
	await test_bad_data()
	RunSave.clear()
	print("RUN_RESULT checks=%d failures=%d" % [checks, failures])
	current_scene.queue_free()
	await frames()
	quit(1 if failures else 0)

func test_choices_and_death() -> void:
	# Simulate a progression-mode save in a project configured for all skills.
	var state := RunSave.read()
	state.player_data.learned.clear()
	state.player_data.slots.assign(["", "", "", ""])
	RunSession.launch(self, state)
	await bind_game()
	check(skills.owned_skills.is_empty(), "resume has priority over the all-skill flag")
	await defeat_camp("boss_court")
	var before: Array = game.session.state.offer.duplicate()
	check(paused and before.size() == 3 and game.pending_choices == 3, "intermediate boss keeps all earned choices")
	change_scene_to_file("res://Scenes/MainScene.tscn")
	await menu_resume()
	check(game.session.state.offer == before and game.pending_choices == 3, "loaded choices are not rerolled")
	await choose_all()
	check(paused and skills.owned_skills.size() == 3 and game.actions.visible, "choice queue returns to floor panel")
	game.continue_game()
	await bind_game()
	check(skills.owned_skills.size() == 3 and not paused, "new build arrives on next floor")
	player.take_damage(100000)
	game.continue_game()
	check(paused and player.is_dead and not game.victory and not game.actions.get_node("Continue").visible, "solo death cannot continue")
	check(game.session.state.phase == RunState.Phase.LOST and not RunSave.exists(), "defeat expires the save")
	var policy := RunState.new()
	check(policy.resolve_death(true, false) == RunState.DeathOutcome.REVIVE, "revive takes priority")
	check(policy.resolve_death(false, true) == RunState.DeathOutcome.DOWNED and policy.phase == RunState.Phase.PLAYING, "downed teammate need not end the run")

func test_bad_data() -> void:
	var file := FileAccess.open(RunSave.path, FileAccess.WRITE)
	file.store_32(999)
	file.close()
	check(RunSave.read() == null, "truncated slot rejected")
	file = FileAccess.open(RunSave.path, FileAccess.WRITE)
	file.store_var({"version": 999})
	file.close()
	check(RunSave.read() == null, "unknown save version rejected")
	game.return_to_main_menu()
	await frames()
	check(current_scene.get_node("VBoxContainer/ResumeButton").disabled, "invalid slot cannot be resumed")
	current_scene.get_node("VBoxContainer/StartButton").pressed.emit()
	var dialog: ConfirmationDialog
	for child in current_scene.get_children():
		if child is ConfirmationDialog:
			dialog = child
	check(dialog is ConfirmationDialog and RunSave.exists(), "new run requires confirmation before overwrite")
	if dialog is ConfirmationDialog:
		dialog.hide()
	await frames()
	check(RunSave.exists() and current_scene.name == "MainMenu", "cancelling retains the old slot")
