extends Node2D

## F6 only. Report after decisions, without putting a completion target on the HUD.
var visited: Dictionary[StringName, bool] = {}
var clear_route := PackedStringArray()
var optional_count := 0
var first_boss_report := ""
var elapsed := 0.0

func _ready() -> void:
	$Player.character_died.connect(_on_player_died)
	for point: EncounterPoint in $WorldManager.encounters:
		if not point.config.is_final_objective:
			optional_count += 1
		point.activated.connect(_on_activated)
		point.completed.connect(_on_completed)

func _process(delta: float) -> void:
	elapsed += delta

func _on_activated(point: EncounterPoint) -> void:
	if not point.config.is_final_objective:
		visited[point.encounter_id] = true
	elif first_boss_report.is_empty():
		first_boss_report = report("首次进入%s范围" % point.config.display_name)
		print(first_boss_report)

func _on_completed(point: EncounterPoint) -> void:
	if point.config.is_final_objective:
		print(report("通关"))
	else:
		clear_route.append(point.config.display_name)

func _on_player_died(_player: CharacterBase) -> void:
	print(report("倒下"))

func _coverage(count: int) -> String:
	if optional_count == 0:
		return "无可选营地"
	return "%d/%d（%d%%）" % [count, optional_count, roundi(100.0 * count / optional_count)]

func report(stage: String) -> String:
	var route := "无" if clear_route.is_empty() else " → ".join(clear_route)
	var slots := PackedStringArray()
	for skill: SkillBase in $Player/SkillManager.active_skills:
		slots.append(skill.skill_name if skill else "空")
	return "[自由探索] %s  %.0f 秒  等级 %d  本级经验 %d  生命 %d  法力 %d  到访 %s  清理 %s  清理顺序 %s  技能 %s" % [
		stage, elapsed, $Player.level, $Player.experience, $Player.health, $Player.mana,
		_coverage(visited.size()), _coverage(clear_route.size()), route, " / ".join(slots),
	]
