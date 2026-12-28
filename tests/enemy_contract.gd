extends "res://tests/CombatArena.gd"

# Exercise the shared entry point, including attacks with no windup or cooldown.
func _run() -> void:
	await setup_arena()
	player.position = CENTER
	await _roster()
	await _multipliers()
	await _target_loss()
	await _bomber()
	await _healing()
	await _instant_shot()
	# Fixed physics frames can run faster than the audio driver. Allow the
	# last shot and its voices to finish before destroying the scene.
	var mixer := scene.get_node("CombatFeedback")
	var deadline := Time.get_ticks_msec() + 3000
	while mixer.get_child_count() > 0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await _step(1)
	check(mixer.get_child_count() == 0, "finished voices leave the scene")
	print("ENEMY_CONTRACT_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(3)
	quit(1 if failures else 0)

func _spawn(id: String, offset: Vector2) -> EnemyCharacter:
	var unit := EnemyFactory.create_enemy(id)
	unit.position = CENTER + offset
	unit.collision_layer = 4
	unit.collision_mask = 3
	scene.add_child(unit)
	return unit

func _roster() -> void:
	for id in EnemyFactory.TYPES:
		var unit := _spawn(id, Vector2(220, 0))
		var data := unit.data
		check(data.resource_path == "res://resources/enemies/%s.tres" % id, id + " loads the matching profile")
		check(unit.sprite.texture == data.texture and unit.get_node("CollisionShape2D").shape.size.is_equal_approx(Vector2.ONE * data.body_size), id + " body")
		check(unit.has_node("HealthBar/HealthFill") and unit.has_node("FootRing") and unit.has_node("TargetScan"), id + " shared nodes")
		check(unit.health == data.max_health and unit.current_attack_damage == data.damage and unit.current_speed == data.speed, id + " initial stats")
		if id == "mini_splitter":
			check(unit.current_speed == 110 and unit.max_health == 30 and unit.experience_reward == 10, "mini factory stats preserved")
		unit.queue_free()
	await _step(3)

func _multipliers() -> void:
	var camp := scene.get_node("WorldManager/WorldMap/Encounters/east_watch") as EncounterPoint
	camp.activate()
	await _step(3)
	var guard: EnemyCharacter = camp.enemies["guards/0"]
	var other := _spawn("melee_soldier", Vector2(200, 0))
	check(guard.max_health == 130 and guard.current_attack_damage == 13, "camp multipliers applied before ready")
	check(other.max_health == 100 and other.current_attack_damage == 12, "another camp keeps default stats")
	check(guard.data == other.data and guard.attack != other.attack and guard.movement != other.movement, "shared profile, independent action and path")
	other.queue_free()
	camp.begin_return()
	await _step(3)

func _target_loss() -> void:
	var unit := _spawn("ranged_soldier", Vector2(160, 0))
	var victim := CharacterBase.new()
	victim.position = CENTER
	scene.add_child(victim)
	await _step(2)
	var releases: Array[int] = []
	unit.attack.released.connect(func(): releases.append(1))
	check(unit.perform_attack(victim.position, victim), "archer accepts live target")
	await _step(22)
	victim.die()
	check(not unit.attack.active and not unit.visual.warning.visible and unit.foot_ring._charge == 0, "target death cancels immediately")
	await _step(15)
	check(releases.is_empty() and not _projectile(&"arrow"), "no release after target death")
	unit.attack_ready = true
	check(not unit.perform_attack(victim.position, victim) and unit.attack_ready, "dead target does not consume cooldown")
	unit.begin_encounter_return()
	check(not unit.perform_attack(player.position, player), "return blocks manual attacks")
	unit.queue_free()
	victim.queue_free()
	await _step(2)

func _bomber() -> void:
	var bomber := _spawn("bomber", Vector2(66, 0))
	await _step(2)
	var hp := player.health
	var deaths: Array[int] = []
	var releases: Array[int] = []
	bomber.character_died.connect(func(_who): deaths.append(1))
	bomber.attack.released.connect(func(): releases.append(1))
	check(bomber.perform_attack(player.position, player), "bomber starts through the same interface")
	check(not bomber.perform_attack(player.position, player), "active fuse rejects duplicate input even with zero cooldown")
	await _step(9)
	bomber.set_stunned(true)
	check(not bomber.attack.active and bomber.visual.field == null and bomber.foot_ring._charge == 0, "stun clears fuse and ring")
	bomber.set_stunned(false)
	check(bomber.perform_attack(player.position, player), "cancelled fuse can be restarted immediately")
	await _step(41)
	check(hp == player.health and deaths.is_empty(), "no early explosion")
	bomber.take_damage(1000, player)
	bomber.die()
	await _step(5)
	check(releases.is_empty() and deaths.size() == 1 and hp - player.health == 30, "last-tick kill explodes exactly once")
	bomber = _spawn("bomber", Vector2(66, 0))
	bomber.character_died.connect(func(_who): deaths.append(1))
	bomber.attack.released.connect(func(): releases.append(1))
	bomber.perform_attack(player.position, player)
	await _step(45)
	check(releases.size() == 1 and deaths.size() == 2 and hp - player.health == 60, "completed fuse releases once and dies once")

func _healing() -> void:
	var healer := _spawn("healer", Vector2(200, 0))
	var ally := _spawn("splitter", Vector2(260, 0))
	var returning := _spawn("melee_soldier", Vector2(205, 80))
	ally.health = 35
	returning.health = 1
	returning.begin_encounter_return()
	ally.set_physics_process(false)
	var releases: Array[int] = []
	healer.attack.released.connect(func(): releases.append(1))
	check(not healer.perform_attack(player.position, player) and healer.attack_ready, "healing rejects player")
	check(not healer.perform_attack(returning.position, returning), "healing rejects returning allies")
	await _step(34)
	check(ally.health == 65 and returning.health == 1 and releases.size() == 1, "healing resolves on first scan")
	check(healer.current_target == player and not healer.attack.active and not healer.attack_ready, "healing keeps threat target and starts cooldown")
	check(not healer.perform_attack(ally.position, ally), "cannot bypass healing cooldown")
	healer.queue_free()
	ally.queue_free()
	returning.queue_free()
	await _step(3)

func _instant_shot() -> void:
	var blob := _spawn("splitter", Vector2(120, 0))
	var events: Array[String] = []
	blob.attack.released.connect(func(): events.append("release"))
	blob.attack.finished.connect(func(): events.append("finish"))
	check(blob.perform_attack(player.position, player), "zero windup accepts a target")
	check(events == ["release", "finish"] and not blob.attack.active and _projectile(&"slime") != null, "instant shot finishes synchronously")
	blob.attack.advance(1.0, blob.position)
	check(events.size() == 2 and not blob.attack_ready, "idle ticks do not release twice or clear cooldown")
	blob.queue_free()
	await _step(30)
