extends "res://tests/CombatArena.gd"

var manager: Node
var state: PlayerStateManager

func _run() -> void:
	await setup_arena(1.0)
	manager = player.get_node("SkillManager")
	state = player.get("state_manager")
	player.position = CENTER
	_catalog()
	await _empty_targets()
	await _aim()
	await _selection()
	await _casting_rules()
	await _flight()
	await _projectile_rules()
	var mixer := scene.get_node("CombatFeedback")
	var deadline := Time.get_ticks_msec() + 3000
	while mixer.get_child_count() > 0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await _step(1)
	print("SKILL_CONTRACT_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(4)
	quit(1 if failures else 0)

func _skill(id: String) -> SkillBase:
	return SkillRegistry.create_skill(id, player, manager)

func _dummy(distance: float) -> EnemyCharacter:
	var unit := EnemyFactory.create_enemy("melee_soldier")
	unit.position = CENTER + Vector2.RIGHT * distance
	unit.collision_layer = GameConstants.LAYER_ENEMY
	unit.collision_mask = GameConstants.MASK_WORLD_AND_PLAYERS
	scene.add_child(unit)
	unit.set_physics_process(false)
	unit.get_node("TargetScan").stop()
	return unit

func _catalog() -> void:
	var ids := SkillRegistry.get_skill_ids()
	check(ids.size() == 18 and ids.slice(0, 4) == ["fireball", "ice_spike", "heal", "meteor"], "F6 roster and starting order")
	check(_skill("unknown") == null, "unknown skills do not instantiate")
	var tiles: Array[int] = []
	var profiles: Array[ProjectileData] = []
	for id in ids:
		var skill := _skill(id)
		var data := skill.data
		check(data.resource_path == "res://resources/skills/%s.tres" % id and data.behavior == skill.get_script(), id + " definition")
		check(data.icon_index >= 0 and data.icon_index < ids.size() and data.icon_index not in tiles, id + " icon")
		tiles.append(data.icon_index)
		if data.aim in [SkillData.Aim.DIRECTION, SkillData.Aim.NEARBY]:
			check(data.projectile != null and data.projectile.visual_id == id, id + " projectile binding")
			profiles.append(data.projectile)
	check(profiles.size() == 7, "seven projectile skills")
	for id in ["melee_soldier", "ranged_soldier", "splitter", "mini_splitter", "boss"]:
		var enemy := EnemyFactory.create_enemy(id)
		if enemy.data.projectile:
			profiles.append(enemy.data.projectile)
		enemy.free()
	profiles.append(preload("res://resources/projectiles/basic.tres"))
	check(profiles.size() == 12, "basic attack, skills and enemy projectiles")
	for profile in profiles:
		check(profile.visual_id in ProjectileArt.STYLES and profile.speed > 0 and profile.lifetime > 0, str(profile.visual_id) + " art and travel")

func _selection() -> void:
	var near := _dummy(485)
	var far := _dummy(560)
	await _step(2)
	var snipe: SkillBase = manager.owned_skills["snipe"]
	var slot: int = manager.active_skills.find(snipe)
	var preview := state.skill_indicator
	player.mana = 100
	check(state.handle_skill_key_input(slot), "select snipe")
	preview.update_preview(far.position)
	check(not preview.valid and not preview.highlighted_enemy, "out-of-range cursor does not highlight another enemy")
	check(not state.handle_left_click(far.position) and player.mana == 100 and near.health == 100, "no redirected click at 560")
	state.handle_skill_key_input(slot)
	preview.update_preview(near.position)
	check(preview.valid and preview.highlighted_enemy == near, "preview selects the enemy inside range")
	near.begin_encounter_return()
	check(not state.handle_left_click(near.position) and snipe.can_cast() and player.mana == 100, "return between preview and click invalidates the cast")
	check(state.is_idle() and not preview.visible and not preview.highlight_mask, "invalid click clears the highlight")
	near.encounter_returning = false
	far.position.x = CENTER.x + 300
	state.handle_skill_key_input(slot)
	preview.update_preview(near.position)
	check(state.handle_right_click(near.position) and snipe.can_cast() and not preview.visible, "cancel does not spend")
	state.handle_skill_key_input(slot)
	preview.update_preview(near.position)
	check(state.handle_left_click(far.position) and near.health == 100 and far.health == 25, "latest click beats last frame's preview")
	await _step(2)
	check(state.is_idle() and not preview.visible and not far.has_node("HighlightMask"), "finish clears selection")
	manager.swap_skill(slot, null)
	manager.swap_skill(slot, snipe)
	check(not state.handle_skill_key_input(slot) and player.mana == 70, "slot changes keep cooldown")
	var other := _skill("snipe")
	check(other.data == snipe.data and other.can_cast(), "shared defaults and independent cooldowns")
	near.queue_free()
	far.queue_free()
	await _step(2)

func _casting_rules() -> void:
	var meteor := _skill("meteor")
	var at := CENTER + Vector2(700, 0)
	var preview := meteor.resolve_target(at)
	check(preview.valid and preview.point == CENTER + Vector2(400, 0), "ground preview stops at cast range")
	player.mana = 39
	check(not meteor.cast_skill(at) and player.mana == 39, "unaffordable cast")
	player.mana = 100
	player.set_silenced(true)
	check(not meteor.cast_skill(at) and player.mana == 100, "silence prevents spending")
	player.set_silenced(false)
	paused = true
	check(not meteor.cast_skill(at) and player.mana == 100, "pause prevents spending")
	paused = false
	var nested: Array[bool] = []
	player.mana_changed.connect(func(_old, _new): nested.append(meteor.cast_skill(at)), CONNECT_ONE_SHOT)
	check(meteor.cast_skill(at) and player.mana == 60 and nested == [false], "empty ground is valid and a synchronous listener cannot spend twice")
	var matches := effects.get_children().filter(func(fx): return fx is FieldArt and fx.kind == &"meteor")
	check(matches.size() == 1 and matches[0].global_position == preview.point, "meteor lands at the preview point")
	var heal := _skill("heal")
	manager.learn_skill(heal)
	manager.swap_skill(0, heal)
	check(state.handle_skill_key_input(0) and player.mana == 30 and player.buff_system.has_buff(BuffSystem.BuffType.REGENERATION), "self buff uses one automatic cast")
	check(not state.handle_skill_key_input(0) and player.mana == 30, "no second keypress during release")
	player.buff_system.clear_all_buffs()
	await _step(65)

func _empty_targets() -> void:
	for id in ["split_shot", "chain_lightning", "drain_life", "snipe"]:
		var skill := _skill(id)
		manager.learn_skill(skill)
		player.mana = 100
		var accepted := state.handle_skill_key_input(manager.active_skills.find(skill))
		if state.is_selecting_skill():
			accepted = state.handle_left_click(CENTER)
		check(not accepted and player.mana == 100 and skill.get_cooldown_remaining() == 0, id + " rejects empty casts without spending")
		await _step(2)
		check(state.is_idle() and not state.skill_indicator.visible, id + " clears selection")
		var direct := _skill(id)
		check(not direct.cast_skill(CENTER) and direct.get_cooldown_remaining() == 0, id + " direct API applies the same rule")

func _aim() -> void:
	player.mana = 100
	var near := _dummy(485)
	var far := _dummy(560)
	await _step(2)
	check(not _skill("snipe").cast_skill(far.position), "cursor past range does not redirect to an unrelated enemy")
	far.position.x = CENTER.x + 530
	check(not _skill("snipe").cast_skill(CENTER + Vector2(500, 0), far), "explicit out-of-range target is rejected")
	near.position.x = CENTER.x + 400
	check(not _skill("snipe").cast_skill(CENTER + Vector2(500, 0)), "selection tolerance cannot extend actual range")
	far.position.x = CENTER.x + 500
	player.mana = 100
	var skill := _skill("snipe")
	check(skill.cast_skill(far.position) and far.health == 25 and near.health == 100, "inclusive range hits just the chosen enemy")
	check(not skill.cast_skill(far.position) and player.mana == 70, "same-frame duplicate cast rejected")
	near.queue_free()
	far.queue_free()
	await _step(3)

func _flight() -> void:
	player.mana = 100
	var first := _dummy(135)
	var second := _dummy(225)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8, 160)
	shape.shape = box
	wall.add_child(shape)
	wall.position = CENTER + Vector2(70, 0)
	scene.add_child(wall)
	await _step(2)
	check(_skill("ice_spike").cast_skill(first.position), "directional cast works without a lock")
	await _step(15)
	check(first.health == 100 and not _projectile(&"ice_spike"), "wall blocks a regular shot")
	check(_skill("shockwave").cast_skill(first.position), "wave launches")
	await _step(5)
	var wave := _projectile(&"shockwave")
	var at := wave.position
	paused = true
	await _step(12)
	check(wave.position == at, "pause freezes flight")
	paused = false
	await _step(34)
	check(first.health == 50 and second.health == 50, "wave pierces cover and damages two targets once")
	first.queue_free()
	second.queue_free()
	wall.queue_free()
	await _step(95)
	check(not _projectile(&"shockwave"), "range retires the wave")

func _projectile_rules() -> void:
	# Make an ordinary-looking shot pierce units but keep walls solid.
	var profile := preload("res://resources/projectiles/basic.tres").duplicate() as ProjectileData
	profile.pierce_units = true
	profile.distance = 800
	profile.lifetime = 0.3
	var victim := _dummy(95)
	var shot := ProjectileSpawner.launch(player, profile, Vector2.RIGHT, 17)
	check(shot.collision_mask == GameConstants.MASK_WORLD_AND_ENEMIES and shot.max_distance == 800, "unit piercing keeps world collisions")
	await _step(11)
	check(victim.health == 83 and shot.hit_targets.size() == 1, "visual style does not decide piercing")
	shot._on_body_entered(victim)
	check(victim.health == 83, "repeated contact cannot damage the same unit twice")
	paused = true
	await _step(25)
	check(is_instance_valid(shot), "lifetime freezes on pause")
	paused = false
	await _step(15)
	check(not is_instance_valid(shot), "lifetime ends a shot before its distance limit")
	victim.queue_free()
	player.create_basic_attack_projectile(CENTER + Vector2.DOWN * 60)
	var basic := _projectile(&"basic") as Projectile
	check(not basic.data.pierce_units and basic.max_distance == player.attack_range, "custom shot leaves ordinary attacks unchanged")
	basic.queue_free()
	await _step(3)
