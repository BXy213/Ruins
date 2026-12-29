extends "res://tests/CombatArena.gd"

const Buff := BuffSystem.BuffType
var game: Node
var hud: Control
var manager: Node
var state: PlayerStateManager

func _run() -> void:
	await setup_arena(1.0)
	game = scene.get_node("GameManager")
	hud = scene.get_node("UI/UIManager")
	manager = player.get_node("SkillManager")
	state = player.get("state_manager")
	player.position = CENTER
	player.mana_regen_rate = 0
	_profiles()
	await _stacking()
	await _damage()
	await _periodic_damage()
	await _input_routing()
	await _action_priority()
	await _progression()
	var mixer := scene.get_node("CombatFeedback")
	var deadline := Time.get_ticks_msec() + 3000
	while mixer.get_child_count() > 0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await _step(1)
	print("CHARACTER_CONTRACT_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(4)
	quit(1 if failures else 0)

func _spell(id: String) -> SkillBase:
	return SkillRegistry.create_skill(id, player, manager)

func _dummy() -> EnemyCharacter:
	var enemy := EnemyFactory.create_enemy("melee_soldier")
	enemy.position = CENTER + Vector2.RIGHT * 110
	enemy.collision_layer = GameConstants.LAYER_ENEMY
	enemy.collision_mask = GameConstants.MASK_WORLD_AND_PLAYERS
	scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.get_node("TargetScan").stop()
	return enemy

func _profiles() -> void:
	check(BuffRegistry.CATALOG.size() == Buff.size(), "catalog covers all serialized statuses")
	for type in Buff.values():
		var data := BuffRegistry.get_data(type)
		check(data and data.buff_type == type and not data.display_name.is_empty(), "profile " + Buff.keys()[type])
	var buffs := player.buff_system
	buffs.apply_buff(Buff.SILENCE, 1.0)
	buffs.apply_buff(Buff.SILENCE, 1.5)
	var silence := buffs.find_existing_buff(Buff.SILENCE)
	check(player.is_silenced and silence.remaining_time == 2.5 and silence.get_progress() == 0, "refresh extends control")
	player.set_silenced(true)
	buffs.clear_buffs_by_category(BuffData.Category.DEBUFF)
	check(player.is_silenced and buffs.get_all_buffs().is_empty(), "dispel preserves manual silence")
	player.set_silenced(false)
	check(player.can_cast_skill(), "manual silence clears")
	player.health = 75
	player.mana = 10
	buffs.apply_buff(Buff.REGENERATION, 1.0, 1.0)
	buffs.apply_buff(Buff.REGENERATION, 0.5, 0.5)
	buffs.apply_buff(Buff.MANA_REGEN, 0.5, 1.0)
	buffs._update_all_buffs()
	check(player.health == 90 and player.mana == 18, "additive recovery and last mana tick")
	buffs._update_all_buffs()
	check(player.health == 105 and buffs.get_all_buffs().is_empty(), "recovery keeps longer duration")
	player.health = player.max_health
	player.mana = player.max_mana

func _stacking() -> void:
	var buffs := player.buff_system
	buffs.apply_buff(Buff.SLOW, 1.0, 0.3)
	paused = true
	await _step(65)
	check(buffs.has_buff(Buff.SLOW) and buffs.find_existing_buff(Buff.SLOW).remaining_time == 1.0, "pause freezes buff clock")
	paused = false
	buffs.clear_all_buffs()
	_spell("swift_strike").cast_skill()
	check(player.current_attack_damage == 32 and player.current_speed == 300, "swift strike alone")
	_spell("fireball").cast_skill(CENTER + Vector2.RIGHT * 180)
	check(player.current_attack_damage == 45, "distinct damage boosts add against the base")
	await _step(195)
	check(buffs.has_buff(Buff.STRENGTHEN) and not buffs.has_buff(Buff.DAMAGE_BOOST), "fire expires first")
	check(player.current_attack_damage == 32 and player.current_speed == 300, "remaining boost survives fire expiry")
	await _step(125)
	check(player.current_attack_damage == 25 and player.current_speed == 200, "all boosts expired")
	buffs.apply_buff(Buff.DAMAGE_BOOST, 3, 0.5, player)
	buffs.apply_buff(Buff.STRENGTHEN, 5, 0.3, player)
	check(player.current_attack_damage == 45, "attack modifiers are order independent")
	player.base_attack_damage = 50
	check(player.current_attack_damage == 90, "base changes are reflected during buffs")
	player.base_attack_damage = 25
	buffs.clear_buffs_by_type(Buff.STRENGTHEN)
	check(player.current_attack_damage == 37, "removal keeps the other modifier")
	var id: String = buffs.apply_buff(Buff.SLOW, 2, 0.6, player)
	var again: String = buffs.apply_buff(Buff.SLOW, 3, 0.7, player)
	check(id == again and is_equal_approx(player.current_speed, 60), "refresh recomputes stronger slow and preserves ID")
	buffs.apply_buff(Buff.SLOW, 4, 0.1, player)
	check(is_equal_approx(player.current_speed, 60), "weaker slow does not win")
	buffs.apply_buff(Buff.SPEED_BOOST, 5, 0.5, player)
	check(is_equal_approx(player.current_speed, 90), "speed boost and slow both apply")
	buffs.remove_buff(id)
	check(player.current_speed == 300, "remove slow only")
	buffs.clear_all_buffs()
	check(player.current_speed == 200 and player.current_attack_damage == 25, "clear restores base stats")

func _damage() -> void:
	player.mana = 100
	var enemy := _dummy()
	await _step(3)
	var score: int = game.total_damage_dealt
	_spell("poison_shot").cast_skill(enemy.position)
	await _step(47)
	check(enemy.health < 80 and game.total_damage_dealt - score == 100 - enemy.health, "poison ticks credit their caster")
	enemy.buff_system.clear_all_buffs()
	score = game.total_damage_dealt
	enemy.base_defense = 5
	var hp := enemy.health
	check(enemy.take_damage(0, player).actual_damage == 0 and enemy.health == hp, "zero input is not a minimum damage hit")
	enemy.take_damage(25, player)
	check(hp - enemy.health == 20 and game.total_damage_dealt - score == 20, "defense reduces credited damage")
	enemy.buff_system.apply_buff(Buff.DAMAGE_REDUCTION, 4, 0.5, enemy)
	var combined := enemy.take_damage(25, player)
	check(combined.info.amount == 25 and combined.after_defense == 20 and combined.after_reduction == 10, "defense precedes reduction")
	enemy.base_defense = 0
	hp = enemy.health
	enemy.take_damage(20, player)
	check(hp - enemy.health == 10, "enemies use the common mitigation rules")
	enemy.buff_system.clear_all_buffs()
	enemy.health = 5
	score = game.total_damage_dealt
	var hit := enemy.take_damage(25, player)
	var ignored := enemy.take_damage(25, player)
	check(hit.lethal and hit.actual_damage == 5 and hit.overkill == 20, "result separates HP loss from overkill")
	check(not ignored.lethal and ignored.actual_damage == 0 and ignored.overkill == 0, "dead target ignores further hits")
	check(enemy.is_dead and game.total_damage_dealt - score == 5, "no overkill or duplicate credit")
	var attacker := _dummy()
	await _step(2)
	player.buff_system.apply_buff(Buff.FROST_ARMOR, 5, 0.5, player)
	player.buff_system.apply_buff(Buff.DAMAGE_REDUCTION, 5, 0.2, player)
	hp = player.health
	player.take_damage(20, attacker)
	check(hp - player.health == 10 and attacker.buff_system.has_buff(Buff.SLOW), "strongest mitigation and frost counter")
	attacker.buff_system.clear_all_buffs()
	player.buff_system.apply_buff(Buff.POISON, 0.5, 2, attacker)
	hp = player.health
	player.buff_system._update_all_buffs()
	check(hp - player.health == 5 and not attacker.buff_system.has_buff(Buff.SLOW), "armor mitigates poison without contact retaliation")
	player.buff_system.clear_all_buffs()
	attacker.begin_encounter_return()
	score = game.total_damage_dealt
	attacker.take_damage(30, player)
	check(attacker.health == 100 and game.total_damage_dealt == score, "returning enemies ignore damage and statistics")
	attacker.queue_free()
	await _step(4)

func _periodic_damage() -> void:
	var victim := _dummy()
	var other := _dummy()
	var buffs := victim.buff_system
	var first := buffs.apply_buff(Buff.POISON, 3, 1, player)
	var second := buffs.apply_buff(Buff.POISON, 3, 2, other)
	check(first != second and victim.foot_ring.marks == [Buff.POISON], "one mark for two casters")
	other.queue_free()
	await _step(2)
	check(buffs.active_buffs[second].source == null, "freed caster is safe to query")
	var score: int = game.total_damage_dealt
	var events: Array[DamageResult] = []
	player.damage_dealt.connect(func(result): events.append(result), CONNECT_ONE_SHOT)
	buffs._update_all_buffs()
	check(victim.health == 85 and game.total_damage_dealt - score == 5, "expired caster's poison persists without stealing credit")
	check(events.size() == 1 and events[0].info.periodic and events[0].target == victim, "periodic event keeps its target")
	victim.health = 3
	buffs.apply_buff(Buff.REGENERATION, 2, 10)
	buffs.apply_buff(Buff.STUN, 2)
	buffs._update_all_buffs()
	check(victim.is_dead and victim.health == 0 and buffs.active_buffs.is_empty(), "lethal tick cancels remaining effects safely")
	check(game.total_damage_dealt - score == 8, "lethal poison credits remaining HP")
	var drained := _dummy()
	drained.health = 6
	player.health = 80
	player.mana = 100
	check(_spell("drain_life").cast_skill(drained.position, drained), "drain reaches low HP target")
	check(drained.is_dead and player.health == 83, "drain heals from HP lost")
	await _step(5)

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func _press(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.position = at
		click.pressed = down
		root.push_input(click, true)

func _click(button: Button) -> void:
	_press(button.get_global_rect().get_center())

func _input_routing() -> void:
	scene.get_node("UI").show()
	# This suite keeps the original controls as a regression baseline.
	player.controls.set_mode(PlayerInput.Mode.WASD)
	player.input_enabled = true
	player.mana = 100
	var meteor := _spell("meteor")
	manager.learn_skill(meteor)
	manager.learn_skill(_spell("ice_spike"))
	await _step(8)
	_click(hud.skill_buttons[0])
	await _step(2)
	check(state.is_selecting_skill(), "HUD starts targeting")
	_press(Vector2(90, 96))
	_press(Vector2(hud.size.x - 260, 40))
	check(state.is_selecting_skill() and player.mana == 100, "minimap and encounter label consume clicks")
	_key(KEY_ESCAPE)
	check(state.is_idle() and not paused, "escape cancels before pause")
	_key(KEY_1)
	check(state.get_selected_skill_slot() == 0, "keyboard and HUD select the same skill")
	player.buff_system.apply_buff(Buff.SILENCE, 1.0)
	check(state.is_idle() and not state.skill_indicator.visible, "silence clears an active preview")
	player.buff_system.clear_buffs_by_type(Buff.SILENCE)
	_key(KEY_1)
	manager.swap_skill(0, null)
	check(state.is_idle() and player.mana == 100, "unequipped spell cannot stay selected")
	manager.swap_skill(0, meteor)
	_key(KEY_1)
	_key(KEY_B)
	_key(KEY_1)
	_press(root.get_visible_rect().get_center() + Vector2.RIGHT * 350, MOUSE_BUTTON_RIGHT)
	check(hud.skill_swap_panel.visible and state.is_idle() and player.attack_ready, "library cancels targeting and blocks attacks")
	_key(KEY_ESCAPE)
	check(not hud.skill_swap_panel.visible and not paused, "escape closes library first")
	_key(KEY_1)
	_click(hud.get_node("PauseButton"))
	check(paused and game.panel.visible, "pause button receives click")
	check(player.mana == 100 and meteor.get_cooldown_remaining() == 0, "pause does not cast through the HUD")
	game.continue_game()
	state.cancel_skill_selection()
	await _step(4)
	state.handle_skill_key_input(1)
	_click(hud.skill_buttons[0])
	await _step(2)
	check(state.get_selected_skill_slot() == 0 and player.mana == 100, "clicking another skill switches without spending")
	var ground := root.get_visible_rect().get_center() + Vector2(100, 0)
	_press(ground, MOUSE_BUTTON_RIGHT)
	check(state.is_idle() and player.attack_ready, "right click cancels without a basic attack")
	state.handle_skill_key_input(0)
	_press(ground)
	await _step(2)
	check(player.mana == 60 and meteor.get_cooldown_remaining() > 0, "ground click casts once")
	await _step(65)

func _action_priority() -> void:
	player.set_physics_process(true)
	var at := root.get_visible_rect().get_center() + Vector2(100, 0)
	_press(at, MOUSE_BUTTON_RIGHT)
	check(not player.attack_ready and _projectile(&"basic") != null, "idle ground right click launches attack")
	var start := player.position
	Input.action_press("move_right")
	await _step(3)
	check(player.current_state == CharacterBase.CharacterState.ATTACKING, "movement loop respects release state")
	Input.action_release("move_right")
	check(player.position.x > start.x, "movement continues during release")
	state.handle_skill_key_input(1)
	player.buff_system.apply_buff(Buff.STUN, 2, 1, player)
	check(state.is_idle() and not state.skill_indicator.visible, "stun cancels aiming")
	await _step(22)
	check(player.is_stunned and player.current_state == CharacterBase.CharacterState.STUNNED, "late attack reset cannot erase stun")
	player.die()
	check(player.is_dead and player.current_state == CharacterBase.CharacterState.DEAD, "clearing stun cannot erase death")
	game.continue_game()
	await _step(4)
	check(not player.is_stunned and not player.is_dead and player.attack_ready, "clean respawn")
	check(player.position == WorldLayout.SPAWN, "world handles respawn placement")
	player.perform_attack(player.position + Vector2.RIGHT * 100)
	await _step(24)
	check(not player.attack_ready and player.current_state == CharacterBase.CharacterState.IDLE, "pre-death timer cannot reopen cooldown")
	await _step(30)
	check(player.attack_ready, "new cooldown ends normally")

func _progression() -> void:
	var body_size := player.scale
	var levels: Array[int] = []
	player.player_leveled_up.connect(func(level): levels.append(level))
	player.gain_experience(315)
	await _step(2)
	check(levels == [2, 3] and player.experience == 15, "overflow levels notify once each")
	check(player.health == 190 and player.mana == 130, "each level raises caps and refills")
	for level in levels:
		check(paused and game.choices.visible, "level %d offers a choice" % level)
		game.choices.get_child(0).pressed.emit()
	await _step(12)
	check(not paused and player.scale == body_size and player.sprite.scale.x > 0.19, "level pulse only scales the sprite")
	await _step(30)
	check(player.sprite.scale.is_equal_approx(Vector2(0.19, 0.19)), "level pulse restores scale")
