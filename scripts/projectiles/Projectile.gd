class_name Projectile
extends Area2D

var data: ProjectileData
var source: CharacterBase
var from_enemy := false
var primary_shot := true
var direction: Vector2
var damage: int
var max_distance: float
var traveled_distance := 0.0
var hit_targets: Array[CharacterBase] = []
var visual_id: StringName:
	get: return data.visual_id
var speed: float:
	get: return data.speed

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	# A scene opened on its own has no launch parameters.
	if not data:
		set_physics_process(false)
		monitoring = false
		return
	if data.box_size != Vector2.ZERO:
		var box := RectangleShape2D.new()
		box.size = data.box_size
		$CollisionShape2D.shape = box
	get_tree().create_timer(data.lifetime, false).timeout.connect(queue_free)
	ProjectileArt.attach(self)

func _physics_process(delta: float) -> void:
	var step := minf(speed * delta, max_distance - traveled_distance)
	global_position += direction * step
	traveled_distance += step
	if traveled_distance >= max_distance:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if body is StaticBody2D and body.collision_layer & GameConstants.LAYER_WORLD:
		if not data.pierce_walls:
			ProjectileArt.impact(self, body, true)
			queue_free()
		return
	var victim := body as CharacterBase
	if not victim or victim.is_dead or victim.is_queued_for_deletion() or victim in hit_targets:
		return
	if from_enemy:
		if not victim.is_in_group(GameConstants.GROUP_PLAYERS):
			return
	elif not victim is EnemyCharacter or not victim.is_targetable():
		return
	# Record before damage. A hit can kill the caster or victim synchronously.
	hit_targets.append(victim)
	victim.take_damage(damage, source if is_instance_valid(source) else null)
	if not victim.is_dead:
		_apply_hit_effects(victim)
	ProjectileArt.impact(self, body, false)
	if not data.pierce_units:
		queue_free()

func _apply_hit_effects(victim: CharacterBase) -> void:
	if data.status_duration > 0 and victim.buff_system:
		victim.buff_system.apply_buff(data.status, data.status_duration, data.status_strength,
				source if is_instance_valid(source) else null)
	if data.knockback_distance > 0:
		var destination := victim.global_position + direction * data.knockback_distance
		var tween := victim.create_tween()
		tween.tween_property(victim, "global_position", destination, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
