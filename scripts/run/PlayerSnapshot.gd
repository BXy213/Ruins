class_name PlayerSnapshot
extends RefCounted

## Only persistent character data crosses scene boundaries. No actors, timers or resources.
static func capture(player: PlayerCharacter) -> Dictionary:
	var skills := player.get_node("SkillManager")
	var learned := {}
	var slots: Array[String] = []
	for skill: SkillBase in skills.owned_skills.values():
		learned[skill.skill_id] = skill.get_cooldown_remaining()
	for skill: SkillBase in skills.active_skills:
		slots.append(skill.skill_id if skill else "")
	return {
		"position": player.global_position, "level": player.level, "xp": player.experience,
		"health": player.health, "max_health": player.max_health,
		"mana": player.mana, "max_mana": player.max_mana,
		"learned": learned, "slots": slots, "attack_time": player.attack_cooldown_left(),
	}

static func valid(data: Dictionary) -> bool:
	if not data.get("position") is Vector2 or not data.position.is_finite():
		return false
	for key in ["level", "xp", "health", "max_health", "mana", "max_mana"]:
		if not data.get(key) is int or data[key] < 0:
			return false
	if data.level < 1 or data.xp >= PlayerProgression.EXPERIENCE_PER_LEVEL:
		return false
	if data.health < 1 or data.health > data.max_health or data.mana > data.max_mana:
		return false
	if not _valid_timer(data.get("attack_time")) or not data.get("learned") is Dictionary:
		return false
	for id in data.learned:
		if not id is String or not SkillRegistry.has_skill(id) or not _valid_timer(data.learned[id]):
			return false
	if not data.get("slots") is Array or data.slots.size() != 4:
		return false
	for id in data.slots:
		if not id is String or (id != "" and (not data.learned.has(id) or data.slots.count(id) != 1)):
			return false
	return true

static func _valid_timer(seconds: Variant) -> bool:
	return seconds is float and is_finite(seconds) and seconds >= 0.0

## Supply the learned IDs before SkillManager._ready builds its instances.
static func prepare(player: PlayerCharacter, data: Dictionary) -> void:
	player.level = data.level
	player.experience = data.xp
	player.max_health = data.max_health
	player.health = data.health
	player.max_mana = data.max_mana
	player.mana = data.mana
	player.get_node("SkillManager").initial_skills.assign(data.learned.keys())

static func restore_loadout(player: PlayerCharacter, data: Dictionary) -> void:
	var skills := player.get_node("SkillManager")
	for i in range(data.slots.size()):
		skills.active_skills[i] = skills.owned_skills.get(data.slots[i])
	for id in data.learned:
		if data.learned[id] > 0.0:
			skills.owned_skills[id].cooldown_timer = player.get_tree().create_timer(data.learned[id], false)
	if data.attack_time > 0.0:
		player.start_attack_cooldown(data.attack_time)
	skills.skills_changed.emit()
