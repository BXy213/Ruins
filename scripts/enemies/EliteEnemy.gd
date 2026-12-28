class_name EliteEnemy
extends EnemyCharacter

const POISON_RANGE := 40.0
const POISON_COOLDOWN := 8.0
var poison_attack_chance := 0.3
var poison_cooldown: Timer
var poisoned_blade := false

func _init() -> void:
	super._init(preload("res://resources/enemies/elite_melee.tres"))

func decide(distance: float, _delta: float) -> void:
	MeleeStrike.pursue(self, distance, 0.3, 1.1)

func configure_attack() -> void:
	poisoned_blade = not is_instance_valid(poison_cooldown) and global_position.distance_to(attack.point) <= POISON_RANGE and randf() < poison_attack_chance
	visual.blade_tint = Color("abef37") if poisoned_blade else Color("ffb525")

func release_attack() -> void:
	var hit := MeleeStrike.connects(self)
	visual.sword_contact(hit)
	if not hit:
		return
	var victim := attack.target
	victim.take_damage(current_attack_damage, self)
	if poisoned_blade and not victim.is_dead and get_distance_to(victim) <= POISON_RANGE:
		poison_cooldown = Timer.new()
		poison_cooldown.one_shot = true
		poison_cooldown.process_callback = Timer.TIMER_PROCESS_PHYSICS
		poison_cooldown.timeout.connect(poison_cooldown.queue_free)
		add_child(poison_cooldown)
		poison_cooldown.start(POISON_COOLDOWN)
		visual.burst(victim.global_position, &"poison_shot", attack.aim)
		victim.take_damage(int(current_attack_damage * 0.8), self)
		if not victim.is_dead and victim.buff_system:
			victim.buff_system.apply_buff(BuffSystem.BuffType.POISON, 2.0, 8.0, self)

func get_ai_description() -> String:
	return "精英战士AI - 预测追击、重斩、贴身毒刃"
