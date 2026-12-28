class_name ChainLightningSkill
extends SkillBase

func execute_skill_effect(cast: SkillCastContext) -> void:
	var previous: CharacterBase = player
	var victim := cast.target
	var damage := attack_damage()
	var hit: Array[EnemyCharacter] = []
	while victim and hit.size() < data.max_targets:
		hit.append(victim)
		victim.take_damage(damage, player)
		SpellLink.play(previous, victim, &"chain_lightning")
		if hit.size() == data.max_targets:
			break
		previous = victim
		victim = SkillTargeting.closest(player, previous.global_position, data.bounce_range, hit)
		damage = int(damage * data.bounce_multiplier)
