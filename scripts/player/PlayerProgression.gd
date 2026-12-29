class_name PlayerProgression
extends RefCounted

const EXPERIENCE_PER_LEVEL := 150
const HEALTH_PER_LEVEL := 20
const MANA_PER_LEVEL := 15

signal leveled_up(new_level: int)

var level := 1
var experience := 0

func gain_experience(player: CharacterBase, amount: int) -> void:
	if amount <= 0:
		return
	experience += amount
	while experience >= EXPERIENCE_PER_LEVEL:
		experience -= EXPERIENCE_PER_LEVEL
		level += 1
		player.max_health += HEALTH_PER_LEVEL
		player.max_mana += MANA_PER_LEVEL
		var old_health := player.health
		var old_mana := player.mana
		player.health = player.max_health
		player.mana = player.max_mana
		player.health_changed.emit(old_health, player.health)
		player.mana_changed.emit(old_mana, player.mana)
		leveled_up.emit(level)
