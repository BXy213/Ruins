class_name EnemyCharacter
extends CharacterBase

const Constants = preload("res://scripts/core/GameConstants.gd")

# Apply once before EncounterPoint sets team membership, multipliers and XP.
@export var data: EnemyData:
	set(value):
		data = value if value else EnemyData.new()
		character_name = data.display_name
		max_health = data.max_health
		health = max_health
		base_speed = data.speed
		current_speed = base_speed
		base_attack_damage = data.damage
		current_attack_damage = base_attack_damage
		attack_range = data.attack_range
		attack_cooldown = data.cooldown
		experience_reward = data.experience

@export var experience_reward := 10
var current_target: CharacterBase
var attack := EnemyAttackController.new()
var movement := EnemyMovement.new()
var visual := EnemyVisual.new()
var foot_ring: EnemyFootRing

var encounter_owner: Node
var encounter_member_id := ""
var home_position: Vector2
var encounter_returning := false:
	set(value):
		encounter_returning = value
		if foot_ring:
			foot_ring.refresh()

func _init(defaults: EnemyData = null) -> void:
	character_type = CharacterType.ENEMY
	max_mana = 50
	mana = max_mana
	health_regen_rate = 0.0
	data = defaults

func _ready() -> void:
	super._ready()
	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not collision:
		collision = CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		add_child(collision)
	if not collision.shape:
		var box := RectangleShape2D.new()
		box.size = Vector2.ONE * data.body_size
		collision.shape = box
	setup_visuals()
	visual.setup(self)
	foot_ring = get_node_or_null("FootRing") as EnemyFootRing
	if not foot_ring:
		foot_ring = EnemyFootRing.new()
		add_child(foot_ring)
	attack.released.connect(release_attack)
	attack.finished.connect(_finish_attack)
	var scan := Timer.new()
	scan.name = "TargetScan"
	scan.wait_time = data.scan_interval
	scan.timeout.connect(_scan)
	add_child(scan)
	scan.start()

func post_ready_setup() -> void:
	super.post_ready_setup()
	add_to_group(Constants.GROUP_ENEMIES)

func setup_visuals() -> void:
	if not sprite:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)
	if data.texture and not sprite.texture:
		sprite.texture = data.texture

func is_targetable() -> bool:
	return not is_dead and not encounter_returning and can_process() and is_visible_in_tree()

func can_process_enemy_ai() -> bool:
	return not is_dead and not is_stunned and not encounter_returning and can_process()

func _scan() -> void:
	if not can_process_enemy_ai() or attack.active:
		return
	current_target = EnemyTargeting.player_for(self)
	on_scan()

func on_scan() -> void:
	pass

func _process(delta: float) -> void:
	if can_process_enemy_ai():
		update_passive(delta)

func update_passive(_delta: float) -> void:
	pass

func _physics_process(delta: float) -> void:
	visual.update_motion(delta)
	movement.refresh -= delta
	if encounter_returning and buff_system and not buff_system.active_buffs.is_empty():
		buff_system.clear_all_buffs()
	if is_dead or is_stunned:
		velocity = Vector2.ZERO
		return
	if is_instance_valid(encounter_owner):
		if not encounter_returning and get_distance_to(encounter_owner) > encounter_owner.config.leash_radius:
			begin_encounter_return()
		if encounter_returning:
			_return_home()
			return
	if not can_process_enemy_ai():
		return
	velocity = Vector2.ZERO
	if attack.active:
		attack.advance(delta, global_position)
		return
	if not is_instance_valid(current_target) or current_target.is_dead or current_target.is_queued_for_deletion():
		current_target = null
		return
	visual.face_target()
	decide(get_distance_to(current_target), delta)
	if not velocity.is_zero_approx() and not attack.active and not is_dead:
		move_and_slide()

# Subclasses choose intent. This base moves the body once per physics tick.
func decide(distance: float, _delta: float) -> void:
	if distance > attack_range:
		move_towards(current_target.global_position)
	elif can_attack():
		perform_attack(current_target.global_position, current_target)

func move_towards(target_position: Vector2, speed_multiplier := 1.0) -> void:
	if not is_stunned and not is_dead:
		velocity = movement.direction(self, target_position) * current_speed * speed_multiplier

func begin_encounter_return() -> void:
	encounter_returning = true
	attack.cancel()
	current_target = null
	movement.reset()
	if buff_system:
		buff_system.clear_all_buffs()
	modulate = Color(0.65, 0.8, 0.8, 0.8)

func _return_home() -> void:
	if global_position.distance_to(home_position) > 12:
		move_towards(home_position)
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		if encounter_owner.state == encounter_owner.State.ACTIVE:
			encounter_returning = false
			modulate = Color.WHITE

func set_stunned(stunned: bool) -> void:
	if stunned:
		attack.cancel()
	super.set_stunned(stunned)

func can_attack() -> bool:
	return super.can_attack() and can_process_enemy_ai() and not attack.active

func accepts_target(target: CharacterBase) -> bool:
	return target.character_type == CharacterType.PLAYER

func perform_attack(target_position: Vector2, target: Node = null) -> bool:
	if target == null:
		target = get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS)
	if not is_instance_valid(target) or not target is CharacterBase:
		return false
	if not target.is_inside_tree() or target.is_dead or target.is_queued_for_deletion():
		return false
	return accepts_target(target) and super.perform_attack(target_position, target)

func start_attack_cooldown() -> void:
	if attack_cooldown > 0:
		super.start_attack_cooldown()

# CharacterBase handles range, cooldown and state. The controller owns the
# action until release/recovery or interruption, independently of AI targeting.
func execute_attack(target_position: Vector2, target: Node = null) -> void:
	velocity = Vector2.ZERO
	attack.prepare(data, target, global_position, target_position)
	configure_attack()
	attack.begin(global_position)

func configure_attack() -> void:
	pass

func release_attack() -> void:
	create_attack_projectile()
	visual.pulse()

func _finish_attack() -> void:
	if current_state == CharacterState.ATTACKING:
		change_state(CharacterState.IDLE)

func create_attack_projectile(forward_offset := 0.0) -> void:
	var scene := load(Constants.SCENE_SKILL_EFFECT) as PackedScene
	var projectile = scene.instantiate()
	projectile.skill_type = "enemy_projectile"
	projectile.damage = current_attack_damage
	projectile.speed = data.projectile_speed
	projectile.visual_id = data.projectile_style
	projectile.max_distance = attack_range * 2
	projectile.life_time = 3.0
	projectile.collision_layer = Constants.LAYER_ENEMY
	projectile.collision_mask = Constants.MASK_WORLD_AND_PLAYERS
	projectile.source = self
	projectile.direction = attack.aim
	projectile.position = global_position + attack.aim * forward_offset
	var effects := get_tree().current_scene.get_node_or_null(Constants.NODE_SKILL_EFFECTS)
	(effects if effects else get_tree().current_scene).add_child(projectile)
	projectile.initialize()

func take_damage(amount: int, source: Node = null) -> void:
	if is_dead or encounter_returning:
		return
	if is_instance_valid(source) and source.is_in_group(Constants.GROUP_PLAYERS):
		var game := get_tree().current_scene.get_node_or_null(Constants.NODE_GAME_MANAGER)
		if game and game.has_method("record_damage"):
			game.record_damage(amount)
	var actual_damage := maxi(1, amount - current_defense)
	var old_health := health
	health = maxi(0, health - actual_damage)
	health_changed.emit(old_health, health)
	damage_taken.emit(actual_damage, source)
	visual.damage_flash(is_instance_valid(source) and source is BuffSystem)
	show_floating_damage(actual_damage)
	if health <= 0:
		die()

func _sprite_height() -> float:
	if sprite is Sprite2D and sprite.texture:
		return sprite.get_rect().size.y * absf(sprite.scale.y)
	return 64.0

func update_health_bar() -> void:
	visual.refresh_health()

func die() -> void:
	if is_dead:
		return
	attack.cancel()
	super.die()
	if is_queued_for_deletion():
		return
	await get_tree().create_timer(1.0, false).timeout
	queue_free()

func get_debug_info() -> Dictionary:
	"""获取敌人调试信息"""
	var debug_info = super.get_debug_info()
	debug_info.merge({
		"encounter_id": str(encounter_owner.encounter_id) if is_instance_valid(encounter_owner) else "",
		"experience_reward": experience_reward,
		"ai_state": CharacterState.keys()[current_state],
		"ai_description": get_ai_description(),
		"health": str(health) + "/" + str(max_health),
	})
	return debug_info

func get_ai_description() -> String:
	"""获取AI描述（子类可重写）"""
	return "基础敌人AI"
