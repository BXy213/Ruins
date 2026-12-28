class_name EnemyTargeting
extends RefCounted

const Constants = preload("res://scripts/core/GameConstants.gd")

static func player_for(enemy: EnemyCharacter) -> CharacterBase:
	var player := enemy.get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if not player or player.is_dead:
		return null
	var distance := enemy.get_distance_to(player)
	if distance <= enemy.data.detection_range:
		return player
	var limit := enemy.data.lose_distance
	if player == enemy.current_target and (limit <= 0 or distance <= limit):
		return player
	return null

static func wounded_ally(enemy: EnemyCharacter) -> EnemyCharacter:
	var lowest: EnemyCharacter
	for candidate in enemy.get_tree().get_nodes_in_group(Constants.GROUP_ENEMIES):
		var ally := candidate as EnemyCharacter
		if not ally or ally.is_dead or ally.is_queued_for_deletion() or not enemy.accepts_target(ally):
			continue
		if enemy.get_distance_to(ally) <= enemy.attack_range and (not lowest or ally.health < lowest.health):
			lowest = ally
	return lowest
